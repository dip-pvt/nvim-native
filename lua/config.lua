-- ============================================================================
-- GENERAL SETTINGS
-- ============================================================================

-- UI & Layout
vim.opt.splitright = true -- New vertical splits open on the right
vim.opt.splitbelow = true -- New horizontal splits open at the bottom
-- vim.cmd.colorscheme("onedark") -- Set the colorscheme
vim.cmd.colorscheme("catppuccin") -- Set the colorscheme

-- Line Numbering
vim.opt.number = true -- Always show the absolute number of the current line

-- Cursor & Viewing
vim.opt.cursorline = true -- Highlight current line
vim.opt.wrap = false -- Disable line wrapping
vim.opt.scrolloff = 10 -- Keep 10 lines of context above/below cursor
vim.opt.sidescrolloff = 8 -- Keep 8 columns of context left/right

-- Indentation
vim.opt.tabstop = 4 -- Number of spaces for a tab
vim.opt.shiftwidth = 4 -- Number of spaces for auto-indent
vim.opt.softtabstop = 4 -- Number of spaces a tab counts for
vim.opt.expandtab = true -- Convert tabs to spaces
vim.opt.smartindent = true -- Enable smart auto-indenting
vim.opt.autoindent = true -- Copy indent from current line

-- Search
vim.opt.ignorecase = true -- Case insensitive search
vim.opt.smartcase = true -- Case sensitive if capital letters used
vim.opt.incsearch = true -- Show matches as you type

-- Visual & Performance
vim.opt.termguicolors = true -- Enable 24-bit RGB colors
vim.opt.signcolumn = "yes" -- Always show the sign column
-- vim.opt.showmatch = true -- Highlight matching brackets
-- vim.opt.matchtime = 2 -- Time to show matching bracket
vim.opt.cmdheight = 0 -- Command line height
vim.opt.completeopt = "menuone,noinsert,noselect" -- Completion options
vim.opt.showmode = false -- Hide the mode
vim.opt.pumheight = 10 -- Popup menu height
vim.opt.pumblend = 10 -- Popup menu transparency
vim.opt.winblend = 0 -- Floating window transparency
vim.opt.synmaxcol = 300 -- Limit syntax highlighting for performance

-- File & History
vim.opt.swapfile = false -- Disable swap files
vim.opt.undofile = true -- Enable persistent undo
vim.opt.undodir = vim.fn.expand("~/.vim/undodir") -- Undo directory
vim.opt.updatetime = 300 -- Faster completion and UI response
vim.opt.timeoutlen = 500 -- Key sequence timeout
vim.opt.ttimeoutlen = 50 -- Key code timeout (fixed from 0 for stability)
vim.opt.autoread = true -- Auto-reload files changed outside Neovim

-- Behavior
vim.opt.hidden = true -- Allow hidden buffers
vim.opt.errorbells = false -- Disable error bells
vim.opt.backspace = "indent,eol,start" -- Better backspace behavior
vim.opt.autochdir = false -- Don't auto change directory
vim.opt.iskeyword:append("-") -- Treat dash as part of word
vim.opt.selection = "exclusive" -- Selection behavior
vim.opt.mouse = "a" -- Enable mouse support
vim.opt.clipboard:append("unnamedplus") -- Sync with system clipboard
vim.opt.modifiable = true -- Allow buffer modifications

-- Code Folding
-- Tell Neovim to use Treesitter code-parsing for folding
vim.opt.foldmethod = "expr"
vim.opt.foldexpr = "v:lua.vim.treesitter.foldexpr()"

-- Prevent Neovim from folding everything automatically when opening a file
vim.opt.foldlevel = 99
vim.opt.foldlevelstart = 99
vim.opt.foldenable = true
