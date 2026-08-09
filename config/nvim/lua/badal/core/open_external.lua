-- Open the current file in whatever the OS considers its default application
-- (browser for .html, document viewer for .pdf, image viewer for .png, ...).
--
-- Deliberately not a per-extension table: xdg-open already resolves that via
-- the desktop's mimeapps.list, so this stays correct as new file types show up.
local M = {}

function M.open(target)
  target = target or vim.fn.expand("%:p")
  if target == "" then
    vim.notify("No file in current buffer", vim.log.levels.WARN)
    return
  end
  vim.fn.jobstart({ "xdg-open", target }, { detach = true })
  vim.notify("Opening " .. vim.fn.fnamemodify(target, ":~") .. " externally")
end

return M
