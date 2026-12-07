-- Prose settings. after/ so these win over nvim's bundled markdown ftplugin,
-- which sets shiftwidth=4 ("markdown_recommended_style").
local opt = vim.opt_local

opt.wrap = true -- soft-wrap long lines at the window edge...
opt.linebreak = true -- ...between words, not mid-word
opt.breakindent = true -- wrapped lines keep the list item's indent
opt.spell = true
opt.spelllang = "en_us" -- added words land in config/nvim/spell/en.utf-8.add (zg)
opt.shiftwidth = 2
opt.tabstop = 2
opt.textwidth = 0
-- no comment leader on new lines: list continuation (markdown.lua) types the
-- marker itself and expects the new line to hold only the indent
opt.formatoptions:remove({ "r", "o" })

-- move by screen line over wrapped text; a count (5j) still moves real lines
-- so relative line numbers stay usable
vim.keymap.set({ "n", "x" }, "j", "v:count ? 'j' : 'gj'", { buffer = true, expr = true })
vim.keymap.set({ "n", "x" }, "k", "v:count ? 'k' : 'gk'", { buffer = true, expr = true })

require("badal.core.markdown").setup_buffer(0)
