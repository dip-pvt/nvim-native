-- ============================================================================
-- AUTOCOMMANDS
-- ============================================================================

-- Group to prevent duplicate autocommands
-- FIXED: Moved this to the top of the autocommand block
local user_cmds = vim.api.nvim_create_augroup("UserCmds", { clear = true })

-- Improved Auto-save
-- Automatically saves when leaving insert mode or when Neovim loses focus or change in normal mode
vim.api.nvim_create_autocmd({ "InsertLeave", "FocusLost", "BufLeave", "TextChanged" }, {
	group = user_cmds,
	pattern = "*",
	callback = function(ev)
		-- Skip TextChanged if currently in insert mode
		if ev.event == "TextChanged" and vim.api.nvim_get_mode().mode:sub(1, 1) == "i" then
			return
		end

		if vim.bo.buftype == "" and vim.bo.modifiable and vim.bo.modified and vim.fn.expand("%") ~= "" then
			vim.cmd("silent! noautocmd write")
		end
	end,
	desc = "Auto-save on normal mode changes, focus loss, and exiting insert mode",
})

-- Return to last edit position
vim.api.nvim_create_autocmd("BufReadPost", {
	group = user_cmds,
	callback = function()
		local mark = vim.api.nvim_buf_get_mark(0, '"')
		local lcount = vim.api.nvim_buf_line_count(0)
		if mark[1] > 0 and mark[1] <= lcount then
			pcall(vim.api.nvim_win_set_cursor, 0, mark)
		end
	end,
	desc = "Restore cursor position",
})

-- Highlight yanked text
vim.api.nvim_create_autocmd("TextYankPost", {
	group = user_cmds,
	callback = function()
		vim.highlight.on_yank({ timeout = 200 })
	end,
	desc = "Highlight copied text",
})
