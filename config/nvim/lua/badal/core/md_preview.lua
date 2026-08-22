-- Preview the current markdown file with glow (already installed) in a
-- dedicated tmux pane, zoomed to fill the window.
--
-- Deliberately shells out to `tmux` rather than using a vim :split/:terminal:
-- the goal is a real 4th tmux pane that the Ctrl+1..4 pane-jump bindings
-- (.tmux.conf) can reach and that can be zoomed independently of nvim's own
-- window layout.
local M = {}

-- tracks the pane id of an open preview so a second <leader>mp re-focuses it
-- instead of spawning a duplicate, and <leader>mc knows what to kill
local preview_pane = nil

local function in_tmux()
  return vim.env.TMUX ~= nil and vim.env.TMUX ~= ""
end

local function pane_alive(pane_id)
  if pane_id == nil then
    return false
  end
  local panes = vim.fn.system({ "tmux", "list-panes", "-a", "-F", "#{pane_id}" })
  for line in panes:gmatch("[^\n]+") do
    if line == pane_id then
      return true
    end
  end
  return false
end

function M.open()
  if not in_tmux() then
    vim.notify("Not running inside tmux", vim.log.levels.WARN)
    return
  end

  local file = vim.fn.expand("%:p")
  if vim.fn.expand("%:e") ~= "md" then
    vim.notify("Current buffer is not a markdown file", vim.log.levels.WARN)
    return
  end

  if pane_alive(preview_pane) then
    vim.fn.system({ "tmux", "select-pane", "-t", preview_pane })
    vim.fn.system({ "tmux", "resize-pane", "-Z" })
    return
  end

  local dir = vim.fn.fnamemodify(file, ":h")
  local cmd = "glow -p " .. vim.fn.shellescape(file)
  local result = vim.fn.system({
    "tmux", "split-window", "-P", "-F", "#{pane_id}",
    "-c", dir,
    cmd,
  })
  if vim.v.shell_error ~= 0 then
    vim.notify("Failed to open markdown preview pane", vim.log.levels.ERROR)
    return
  end

  preview_pane = vim.trim(result)
  vim.fn.system({ "tmux", "select-pane", "-t", preview_pane, "-T", "preview" })
  vim.fn.system({ "tmux", "resize-pane", "-Z" })
end

function M.close()
  if not pane_alive(preview_pane) then
    vim.notify("No markdown preview pane open", vim.log.levels.WARN)
    preview_pane = nil
    return
  end
  vim.fn.system({ "tmux", "kill-pane", "-t", preview_pane })
  preview_pane = nil
end

return M
