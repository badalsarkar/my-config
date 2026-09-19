-- Copy a "path:L50" / "path:L1-L10" reference to the current line or visual
-- selection, for pasting into a Claude Code prompt.
--
-- The path is relative to nvim's cwd, which is Claude's cwd too when both are
-- started from the project root. Goes to the + register (system clipboard).
local M = {}

function M.copy()
  local path = vim.fn.expand("%:.")
  if path == "" or vim.bo.buftype ~= "" then
    vim.notify("No file in current buffer", vim.log.levels.WARN)
    return
  end

  local first, last = vim.fn.line("."), vim.fn.line(".")
  local mode = vim.fn.mode()
  if mode == "v" or mode == "V" or mode == "\22" then
    first = math.min(vim.fn.line("v"), last)
    last = math.max(vim.fn.line("v"), last)
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", false)
  end

  local ref = first == last and ("%s:L%d"):format(path, first)
    or ("%s:L%d-L%d"):format(path, first, last)
  vim.fn.setreg("+", ref)
  vim.notify("Copied " .. ref)
end

return M
