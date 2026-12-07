vim.g.mapleader = " "

local keymap = vim.keymap

keymap.set("i", "jj", "<ESC>", {desc = "Exit insert mode"})

keymap.set("n", "<Esc>", ":nohl<CR>", { desc = "Clear search highlights"})

-- window management
keymap.set("n", "<leader>sv", "<C-w>v", { desc = "Split window vertically" })
keymap.set("n", "<leader>sh", "<C-w>s", { desc = "Split window horizontally" })
keymap.set("n", "<leader>se", "<C-w>=", { desc = "Make splits equal size" })
keymap.set("n", "<leader>sx", "<cmd>close<CR>", { desc = "Close current split" })

-- Ctrl+hjkl between splits, continuing into the surrounding tmux panes at the edge
for _, dir in ipairs({ "h", "j", "k", "l" }) do
  keymap.set("n", "<C-" .. dir .. ">", function()
    require("badal.core.tmux_navigate").navigate(dir)
  end, { desc = "Move to split/tmux pane " .. dir })
end

-- tab management
keymap.set("n", "<leader>to", "<cmd>tabnew<CR>", { desc = "Open new tab" })
keymap.set("n", "<leader>tx", "<cmd>tabclose<CR>", { desc = "Close current tab" })
keymap.set("n", "<leader>tn", "<cmd>tabn<CR>", { desc = "Go to next tab" })
keymap.set("n", "<leader>tp", "<cmd>tabp<CR>", { desc = "Go to previous tab" })
keymap.set("n", "<leader>tf", "<cmd>tabnew %<CR>", { desc = "Open current buffer in new tab" })

-- reveal the file in the current buffer in the netrw tree
keymap.set("n", "<leader>e", function()
  require("badal.core.file_explorer").reveal_current_file()
end, { desc = "Reveal current file in netrw" })

-- file search
keymap.set("n", "<leader>ff", function()
  require("badal.core.file_search").find_files()
end, { desc = "Find files" })

-- jump between recently opened files
keymap.set("n", "<leader>fr", function()
  require("badal.core.recent_files").find_recent()
end, { desc = "Find recent files" })

-- find a directory (including nested ones) and reveal it in netrw
keymap.set("n", "<leader>fd", function()
  require("badal.core.dir_search").find_dirs()
end, { desc = "Find directory and reveal in netrw" })

-- string search across all files under the current working directory
keymap.set("n", "<leader>fs", function()
  require("badal.core.grep_search").grep_files()
end, { desc = "Find string in files" })

-- same search, pre-filled with the word under the cursor
keymap.set("n", "<leader>fw", function()
  require("badal.core.grep_search").grep_files(vim.fn.expand("<cword>"))
end, { desc = "Find word under cursor in files" })

-- same search, pre-filled with the visual selection
keymap.set("v", "<leader>fs", function()
  vim.cmd('noautocmd normal! "vy')
  require("badal.core.grep_search").grep_files((vim.fn.getreg("v"):gsub("\n.*", "")))
end, { desc = "Find selection in files" })

-- markdown preview with glow, in a zoomed 4th tmux pane
keymap.set("n", "<leader>mp", function()
  require("badal.core.md_preview").open()
end, { desc = "Preview markdown in tmux pane" })

-- close the markdown preview pane opened above
keymap.set("n", "<leader>mc", function()
  require("badal.core.md_preview").close()
end, { desc = "Close markdown preview pane" })

-- format the buffer with its filetype's formatter (format.lua); also runs on save
keymap.set("n", "<leader>cf", function()
  require("badal.core.format").format()
end, { desc = "Format buffer" })

-- open current file in pycharm LightEdit (renders markdown preview)
keymap.set("n", "<leader>mo", function()
  vim.fn.jobstart({ "pycharm", "-e", vim.fn.expand("%:p") }, { detach = true })
end, { desc = "Open current file in pycharm" })

-- side-by-side diff of the current file against HEAD, in nvim's diff mode
keymap.set("n", "<leader>gd", function()
  require("badal.core.git_diff").toggle()
end, { desc = "Toggle side-by-side git diff of current file" })

-- pick from the files changed since HEAD (netrw marks them in the tree too)
keymap.set("n", "<leader>gs", function()
  require("badal.core.git_status").changed_files()
end, { desc = "Find a file changed since HEAD" })

-- jump between hunks while the diff is open
keymap.set("n", "<leader>gn", "]c", { desc = "Next diff hunk" })
keymap.set("n", "<leader>gp", "[c", { desc = "Previous diff hunk" })

-- open current working directory as a project in an IDE (picks from installed ones)
keymap.set("n", "<leader>po", function()
  require("badal.core.ide_open").open()
end, { desc = "Open current project in IDE" })

-- open current file in its OS-default app (html, pdf, images, etc.)
keymap.set("n", "<leader>oo", function()
  require("badal.core.open_external").open()
end, { desc = "Open current file in default app" })

-- copy "path:L50" (or "path:L1-L10" from a visual selection) to the clipboard
keymap.set({ "n", "v" }, "<leader>yr", function()
  require("badal.core.copy_ref").copy()
end, { desc = "Copy file:line reference" })

vim.api.nvim_create_autocmd("TermOpen", {
  pattern = "*",
  callback = function()
    vim.keymap.set("n", "q", "<cmd>bd!<cr>", { buffer = true })
  end,
})

