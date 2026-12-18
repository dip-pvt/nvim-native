-- Netrw configured to behave like neo-tree
-- (toggle with <leader>e, git status, diagnostics, neo-tree style keys)

local uv = vim.uv or vim.loop

------------------------------------------------------------------------
-- Settings
------------------------------------------------------------------------
vim.g.netrw_liststyle = 3 -- tree view
vim.g.netrw_banner = 0 -- hide the top banner
vim.g.netrw_winsize = 30 -- explorer width (wider so the status icons fit)
vim.g.netrw_browse_split = 0 -- Lexplore opens files in the previous window
vim.g.netrw_altfile = 1 -- keep the alternate file correct
vim.g.netrw_localcopydircmd = "cp -r" -- allow copying directories

local explorer_side = "right" -- "left" or "right"
local diag_icon = "●" -- shown next to files/folders with diagnostics

------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------
local function clean(p)
    p = vim.fs.normalize(p)
    if #p > 1 then
        p = (p:gsub("/+$", ""))
    end
    return p
end

-- Run a normal-mode key with mappings, e.g. press("CR"), press("C-l")
local function press(key)
    vim.cmd('execute "normal \\<' .. key .. '>"')
end

local function netrw_bufs()
    local bufs = {}
    for _, b in ipairs(vim.api.nvim_list_bufs()) do
        if vim.api.nvim_buf_is_loaded(b) and vim.bo[b].filetype == "netrw" then
            bufs[#bufs + 1] = b
        end
    end
    return bufs
end

------------------------------------------------------------------------
-- Parse the netrw tree buffer: line number -> { path, isdir, depth, ... }
------------------------------------------------------------------------
local function parse(buf)
    local rows = {}
    local root = vim.b[buf].netrw_curdir
    root = (root and root ~= "") and clean(root) or nil

    local dirs = { [0] = root }
    local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)

    for lnum, line in ipairs(lines) do
        local depth, rest = 0, line
        while rest:sub(1, 2) == "| " do
            depth = depth + 1
            rest = rest:sub(3)
        end
        local name = (rest:gsub("%s+$", ""))

        if depth == 0 and (name:match("^/") or name:match("^%a:[/\\]")) then
            -- root line of the tree
            root = clean(name)
            dirs[0] = root
        elseif name ~= "" and name ~= "../" and name ~= "./" then
            local parent = (depth == 0) and root or dirs[depth - 1]
            if parent then
                local path = clean(parent .. "/" .. name)
                if not uv.fs_lstat(path) then
                    -- strip symlink / marker suffixes
                    local stripped = (name:gsub("%s%->.*$", ""):gsub("[@*|=]$", ""))
                    path = clean(parent .. "/" .. stripped)
                end
                if uv.fs_lstat(path) then
                    local isdir = name:sub(-1) == "/"
                    if isdir then
                        dirs[depth] = path
                    end
                    rows[lnum] = {
                        path = path,
                        isdir = isdir,
                        depth = depth,
                        col = #line - #rest,
                        len = #line,
                    }
                end
            end
        end
    end

    return rows
end

local function entry_at_cursor()
    local buf = vim.api.nvim_get_current_buf()
    local row = vim.api.nvim_win_get_cursor(0)[1]
    local rows = parse(buf)
    return rows[row], rows, row
end

------------------------------------------------------------------------
-- Highlights
------------------------------------------------------------------------
local function setup_highlights()
    local links = {
        NetrwGitModified = "DiagnosticWarn",
        NetrwGitAdded = "DiagnosticOk",
        NetrwGitStaged = "DiagnosticOk",
        NetrwGitDeleted = "DiagnosticError",
        NetrwGitConflict = "DiagnosticError",
        NetrwGitRenamed = "DiagnosticInfo",
        NetrwGitUntracked = "DiagnosticHint",
    }
    for name, target in pairs(links) do
        vim.api.nvim_set_hl(0, name, { link = target, default = true })
    end
end
setup_highlights()

local DIAG_HL = { "DiagnosticError", "DiagnosticWarn", "DiagnosticInfo", "DiagnosticHint" }

------------------------------------------------------------------------
-- Diagnostics: path -> worst severity (propagated to parent folders)
------------------------------------------------------------------------
local function collect_diagnostics()
    local map = {}
    for _, d in ipairs(vim.diagnostic.get()) do
        local name = vim.api.nvim_buf_get_name(d.bufnr)
        if name ~= "" then
            local path = clean(name)
            while true do
                if map[path] and map[path] <= d.severity then
                    break
                end
                map[path] = d.severity
                local parent = vim.fs.dirname(path)
                if parent == path or parent == "" then
                    break
                end
                path = parent
            end
        end
    end
    return map
end

------------------------------------------------------------------------
-- Git status: toplevel -> { path -> { letter, hl, prio } }
------------------------------------------------------------------------
local git_by_root = {}

local function classify(xy)
    local x, y = xy:sub(1, 1), xy:sub(2, 2)

    if xy == "??" then
        return { letter = "?", hl = "NetrwGitUntracked", prio = 6 }
    end
    if x == "U" or y == "U" or xy == "AA" or xy == "DD" then
        return { letter = "!", hl = "NetrwGitConflict", prio = 1 }
    end

    local letter, prio
    if x == "D" or y == "D" then
        letter, prio = "D", 2
    elseif x == "R" or x == "C" then
        letter, prio = "R", 4
    elseif x == "A" then
        letter, prio = "A", 5
    else
        letter, prio = "M", 3
    end

    local hl
    if y == " " then
        hl = "NetrwGitStaged" -- fully staged
    else
        hl = ({
            D = "NetrwGitDeleted",
            R = "NetrwGitRenamed",
            A = "NetrwGitAdded",
            M = "NetrwGitModified",
        })[letter]
    end

    return { letter = letter, hl = hl, prio = prio }
end

local function git_bump(map, path, info, top)
    while true do
        local cur = map[path]
        if cur and cur.prio <= info.prio then
            break
        end
        map[path] = info
        if path == top then
            break
        end
        local parent = vim.fs.dirname(path)
        if parent == path or parent == "" then
            break
        end
        path = parent
    end
end

local function git_info(path)
    local best
    for _, map in pairs(git_by_root) do
        local info = map[path]
        if info and (not best or info.prio < best.prio) then
            best = info
        end
    end
    return best
end

local ns = vim.api.nvim_create_namespace("netrw_decorations")

local function decorate(buf)
    if not vim.api.nvim_buf_is_valid(buf) then
        return
    end

    vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    local diags = collect_diagnostics()

    for lnum, e in pairs(parse(buf)) do
        local chunks = {}
        local g = git_info(e.path)
        local sev = diags[e.path]

        if sev then
            chunks[#chunks + 1] = { diag_icon, DIAG_HL[sev] }
        end
        if g then
            if #chunks > 0 then
                chunks[#chunks + 1] = { " " }
            end
            chunks[#chunks + 1] = { g.letter, g.hl }
            -- color the file name too
            pcall(vim.api.nvim_buf_set_extmark, buf, ns, lnum - 1, e.col, {
                end_col = e.len,
                hl_group = g.hl,
            })
        end
        if #chunks > 0 then
            pcall(vim.api.nvim_buf_set_extmark, buf, ns, lnum - 1, 0, {
                virt_text = chunks,
                virt_text_pos = "right_align",
                hl_mode = "combine",
            })
        end
    end
end

local function decorate_all()
    for _, b in ipairs(netrw_bufs()) do
        decorate(b)
    end
end

local pending = {}
local function schedule_decorate(buf)
    if pending[buf] then
        return
    end
    pending[buf] = true
    vim.defer_fn(function()
        pending[buf] = nil
        decorate(buf)
    end, 30)
end

local function refresh_git(dir)
    local ok = pcall(vim.system, { "git", "-C", dir, "rev-parse", "--show-toplevel" },
        { text = true },
        vim.schedule_wrap(function(r)
            if r.code ~= 0 then
                return
            end
            local top = clean(vim.trim(r.stdout))

            pcall(vim.system, { "git", "-C", top, "status", "--porcelain=v1", "-z", "-uall" },
                { text = true },
                vim.schedule_wrap(function(s)
                    if s.code ~= 0 then
                        return
                    end

                    local map = {}
                    local items = vim.split(s.stdout, "\0", { plain = true })
                    local i = 1
                    while i <= #items do
                        local item = items[i]
                        if #item > 3 then
                            local xy = item:sub(1, 2)
                            local rel = (item:sub(4):gsub("/$", ""))
                            git_bump(map, clean(top .. "/" .. rel), classify(xy), top)
                            if xy:find("[RC]") then
                                i = i + 1 -- skip the "original path" entry
                            end
                        end
                        i = i + 1
                    end

                    git_by_root[top] = map
                    decorate_all()
                end))
        end))
    return ok
end

local git_timer = uv.new_timer()
local function request_git_refresh()
    git_timer:stop()
    git_timer:start(400, 0, vim.schedule_wrap(function()
        local seen = {}
        for _, b in ipairs(netrw_bufs()) do
            local dir = vim.b[b].netrw_curdir
            if dir and dir ~= "" and not seen[dir] then
                seen[dir] = true
                refresh_git(dir)
            end
        end
    end))
end

------------------------------------------------------------------------
-- Open / close
------------------------------------------------------------------------
local function netrw_win()
    for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
        if vim.bo[vim.api.nvim_win_get_buf(w)].filetype == "netrw" then
            return w
        end
    end
end

local function open_explorer(dir)
    local cmd = explorer_side == "right" and "Lexplore! " or "Lexplore "
    vim.cmd(cmd .. vim.fn.fnameescape(dir))
end

local function close_explorer()
    local w = netrw_win()
    if w and not pcall(vim.api.nvim_win_close, w, true) then
        vim.cmd("Lexplore")
    end
end

local function current_dir()
    local dir = vim.fn.expand("%:p:h")
    if vim.bo.filetype == "netrw" or dir == "" or vim.fn.isdirectory(dir) ~= 1 then
        return vim.fn.getcwd()
    end
    return dir
end

-- <leader>e: open at cwd, press again to close
vim.keymap.set("n", "<leader>e", function()
    if netrw_win() then
        close_explorer()
    else
        open_explorer(vim.fn.getcwd())
    end
end, { silent = true, desc = "Toggle explorer" })

-- "-": open the explorer at the current file's directory (or focus it)
vim.keymap.set("n", "-", function()
    local w = netrw_win()
    if w then
        vim.api.nvim_set_current_win(w)
    else
        open_explorer(current_dir())
    end
end, { silent = true, desc = "Reveal file in explorer" })

------------------------------------------------------------------------
-- Create file / directory (inside the folder under the cursor)
------------------------------------------------------------------------
local function create_entry()
    local e = entry_at_cursor()
    local dir
    if e then
        dir = e.isdir and e.path or vim.fs.dirname(e.path)
    else
        dir = vim.b.netrw_curdir or vim.fn.getcwd()
    end

    local fname = vim.trim(vim.fn.input("New (end with / for a folder): "))
    if fname == "" then
        return
    end

    -- Only allow relative paths
    if fname:match("^/") or fname:match("^%a:[/\\]") or fname:match("^\\\\") then
        vim.notify("Use a relative path", vim.log.levels.WARN)
        return
    end

    local path = vim.fs.normalize(dir .. "/" .. fname)

    -- Prevent overwriting
    if uv.fs_stat(path) then
        vim.notify("Already exists: " .. fname, vim.log.levels.WARN)
        return
    end

    -- Directory: folder/
    if fname:match("/$") then
        vim.fn.mkdir(path, "p")
        if vim.fn.isdirectory(path) ~= 1 then
            vim.notify("Failed to create directory", vim.log.levels.ERROR)
            return
        end
        press("C-l") -- refresh listing
        return
    end

    -- Create parent directories for nested files
    local parent = vim.fs.dirname(path)
    if vim.fn.isdirectory(parent) ~= 1 then
        vim.fn.mkdir(parent, "p")
    end

    local fd, err = vim.uv.fs_open(path, "wx", 420)
    if not fd then
        vim.notify("Failed to create file: " .. (err or path), vim.log.levels.ERROR)
        return
    end
    vim.uv.fs_close(fd)

    press("C-l") -- refresh listing before leaving the explorer

    -- Open the new file in the previous window
    local current = vim.api.nvim_get_current_win()
    local previous = vim.fn.win_getid(vim.fn.winnr("#"))
    if previous ~= 0 and previous ~= current and vim.api.nvim_win_is_valid(previous) then
        vim.api.nvim_set_current_win(previous)
    end

    vim.cmd("edit " .. vim.fn.fnameescape(path))
end

------------------------------------------------------------------------
-- Netrw buffer setup
------------------------------------------------------------------------
local clip_mode = nil -- "copy" | "move"

local group = vim.api.nvim_create_augroup("NetrwNeoTree", { clear = true })

vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = "netrw",
    callback = function(ev)
        -- Netrw sets its own buffer maps after FileType, so schedule ours after
        vim.schedule(function()
            if not vim.api.nvim_buf_is_valid(ev.buf) then
                return
            end

            -- Window look
            for _, w in ipairs(vim.fn.win_findbuf(ev.buf)) do
                vim.wo[w].number = false
                vim.wo[w].relativenumber = false
                vim.wo[w].signcolumn = "no"
                vim.wo[w].wrap = false
                vim.wo[w].cursorline = true
            end

            -- Re-decorate whenever netrw redraws the listing
            if not vim.b[ev.buf].netrw_decor_attached then
                vim.b[ev.buf].netrw_decor_attached = true
                vim.api.nvim_buf_attach(ev.buf, false, {
                    on_lines = function(_, b)
                        schedule_decorate(b)
                        request_git_refresh()
                    end,
                })
            end
            schedule_decorate(ev.buf)
            request_git_refresh()

            local function map(lhs, rhs, desc, remap)
                vim.keymap.set("n", lhs, rhs, {
                    buffer = ev.buf,
                    silent = true,
                    nowait = true,
                    remap = remap or false,
                    desc = desc,
                })
            end

            -- Close / navigate
            map("q", close_explorer, "Close explorer")
            map("-", close_explorer, "Close explorer")
            map("<BS>", "<Plug>NetrwBrowseUpDir", "Go to parent directory", true)
            map(".", "gn", "Set folder as tree root", true)
            map("?", "<F1>", "Help", true)

            -- l: open file / expand folder / step into expanded folder
            map("l", function()
                local e, rows, row = entry_at_cursor()
                if e and e.isdir and rows[row + 1] and rows[row + 1].depth > e.depth then
                    vim.api.nvim_win_set_cursor(0, { row + 1, 0 })
                else
                    press("CR")
                end
            end, "Open / expand")

            -- h: collapse folder, or jump to the parent folder
            map("h", function()
                local e, rows, row = entry_at_cursor()
                if not e then
                    return
                end
                if e.isdir and rows[row + 1] and rows[row + 1].depth > e.depth then
                    press("CR") -- collapse
                    return
                end
                for r = row - 1, 1, -1 do
                    local p = rows[r]
                    if p and p.isdir and p.depth < e.depth then
                        vim.api.nvim_win_set_cursor(0, { r, 0 })
                        return
                    end
                end
            end, "Collapse / go to parent")

            -- Splits (neo-tree: S = split, s = vsplit)
            map("S", "o", "Open in horizontal split", true)
            map("s", "v", "Open in vertical split", true)

            -- File operations
            map("a", create_entry, "Create file or folder")
            map("d", "D", "Delete", true)
            map("r", "R", "Rename", true)
            map("H", "gh", "Toggle hidden files", true)

            -- Copy absolute path
            map("gy", function()
                local e = entry_at_cursor()
                if e then
                    vim.fn.setreg("+", e.path)
                    vim.fn.setreg('"', e.path)
                    vim.notify("Copied: " .. e.path)
                end
            end, "Copy absolute path")

            -- Clipboard (neo-tree: y = copy, x = cut, p = paste)
            map("y", function()
                clip_mode = "copy"
                vim.cmd("normal mf")
            end, "Copy (mark)")

            map("x", function()
                clip_mode = "move"
                vim.cmd("normal mf")
            end, "Cut (mark)")

            map("p", function()
                if not clip_mode then
                    vim.notify("Nothing to paste (use y or x first)", vim.log.levels.WARN)
                    return
                end
                vim.cmd("normal mt") -- target = folder under cursor / current dir
                vim.cmd(clip_mode == "copy" and "normal mc" or "normal mm")
                clip_mode = nil
            end, "Paste")

            map("<Esc>", "mu", "Clear marks", true)
        end)
    end,
})

------------------------------------------------------------------------
-- Keep git status / diagnostics fresh
------------------------------------------------------------------------
vim.api.nvim_create_autocmd({ "BufWritePost", "FocusGained", "ShellCmdPost", "BufEnter" }, {
    group = group,
    callback = function()
        if #netrw_bufs() > 0 then
            request_git_refresh()
        end
    end,
})

vim.api.nvim_create_autocmd("DiagnosticChanged", {
    group = group,
    callback = function()
        for _, b in ipairs(netrw_bufs()) do
            schedule_decorate(b)
        end
    end,
})

vim.api.nvim_create_autocmd("ColorScheme", {
    group = group,
    callback = setup_highlights,
})
