-- -- lsp
-- vim.lsp.enable({ "gopls", "lua_ls" })
-- vim.diagnostic.config({ virtual_text = true })
--
-- -- keymaps
-- vim.keymap.set("n", "gl", function()
-- 	vim.diagnostic.open_float()
-- end, { desc = "Open Diagnostics in Float" })
--
-- -- auto popup suggetions
-- vim.api.nvim_create_autocmd("LspAttach", {
-- 	callback = function(ev)
-- 		local client = vim.lsp.get_client_by_id(ev.data.client_id)
-- 		if client ~= nil and client:supports_method("textDocument/completion") then
-- 			vim.lsp.completion.enable(true, client.id, ev.buf, { autotrigger = true })
-- 		end
-- 	end,
-- })
--
-- -- not auto select 1st suggetion
-- vim.cmd("set completeopt+=noselect")




-- LSP
vim.lsp.enable({ "gopls", "lua_ls" })

vim.diagnostic.config({
    virtual_text = true,
})

-- Keymaps
vim.keymap.set("n", "gl", function()
    vim.diagnostic.open_float()
end, { desc = "Open Diagnostics in Float" })

-- Completion settings
vim.opt.completeopt = { "menu", "menuone", "noselect" }

-- Enable LSP completion when attaching
vim.api.nvim_create_autocmd("LspAttach", {
    callback = function(ev)
        local client = vim.lsp.get_client_by_id(ev.data.client_id)

        if client and client:supports_method("textDocument/completion") then
            vim.lsp.completion.enable(true, client.id, ev.buf, {
                autotrigger = true,
            })
        end
    end,
})

-- Navigate completion suggestions with Tab / Shift-Tab
vim.keymap.set("i", "<Tab>", function()
    if vim.fn.pumvisible() == 1 then
        return "<C-n>"
    end
    return "<Tab>"
end, { expr = true, silent = true })

vim.keymap.set("i", "<S-Tab>", function()
    if vim.fn.pumvisible() == 1 then
        return "<C-p>"
    end
    return "<C-h>"
end, { expr = true, silent = true })

-- Confirm the selected suggestion with Enter
vim.keymap.set("i", "<CR>", function()
    if vim.fn.pumvisible() == 1 then
        return "<C-y>"
    end
    return "<CR>"
end, { expr = true, silent = true })
