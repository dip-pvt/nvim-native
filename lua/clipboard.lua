-- ============================================================================
-- CLIPBOARD CONFIGURATION 
-- ============================================================================
vim.g.clipboard = {
	name = "xclip",
	copy = {
		["+"] = "xclip -selection clipboard -in",
		["*"] = "xclip -selection primary -in",
	},
	paste = {
		["+"] = "xclip -selection clipboard -out -silent",
		["*"] = "xclip -selection primary -out -silent",
	},
	cache_enabled = true,
}
