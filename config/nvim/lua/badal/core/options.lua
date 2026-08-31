local opt = vim.opt

opt.relativenumber = true
opt.number = true

-- tabs & indentation
opt.tabstop = 2 -- 2 spaces for tabs (prettier default)
opt.shiftwidth = 2 -- 2 spaces for indent width
opt.expandtab = true -- expand tab to spaces
opt.autoindent = true -- copy indent from current line when starting new one

-- search settings
opt.ignorecase = true -- ignore case when searching
opt.smartcase = true -- if you include mixed case in your search, assumes you want case-sensitive

opt.cursorline = true

-- turn on termguicolors for tokyonight colorscheme to work
opt.termguicolors = true
opt.background = "dark" -- colorscheme that can be light or dark will be made dark
opt.signcolumn = "yes" -- show sign column so that text doesn't shift

-- backspace
opt.backspace = "indent,eol,start" -- allow backspace on indent, end of line or insert mode start position

-- clipboard
opt.clipboard:append("unnamedplus")

-- diff mode (used by git_diff.lua)
-- linematch (nvim 0.9+) re-aligns lines inside a changed hunk so DiffText marks
-- the words that actually differ instead of painting the whole block
opt.diffopt = "internal,filler,closeoff,algorithm:histogram,linematch:60"
opt.fillchars:append("diff:╱") -- hatch the filler lines instead of a row of dashes

-- split
opt.splitright = true -- split vertical window to the right
opt.splitbelow = true -- split horizontal window to the bottom
