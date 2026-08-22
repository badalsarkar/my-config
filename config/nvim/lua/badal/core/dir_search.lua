-- Interactive directory finder using floating windows (no plugins required).
-- See window_utils.lua for the shared picker layout and navigation.
--
-- Same picker as file_search.lua, but the source list is directories
-- (including nested ones), and selecting an entry reveals that directory in
-- netrw instead of opening a buffer.

local wu = require("badal.core.window_utils")
local fuzzy = require("badal.core.fuzzy")

local M = {}

-- Collect directories using fd (respects .gitignore) or fall back to find.
local function collect_dirs()
  if vim.fn.executable("fd") == 1 then
    return vim.fn.systemlist("fd --type d --hidden --follow --exclude .git")
  else
    return vim.fn.systemlist(
      "find . -mindepth 1 -type d -not -path '*/.git/*' -not -path '*/node_modules/*'"
    )
  end
end

function M.find_dirs()
  local all_dirs = collect_dirs()
  if #all_dirs == 0 then
    vim.notify("No directories found", vim.log.levels.WARN)
    return
  end

  local list_height = math.min(15, #all_dirs, math.floor(vim.o.lines * 0.5))
  local current_dirs = {}

  wu.open_picker({
    title = " Find Directory ",
    list_height = list_height,
    on_query = function(query, picker)
      current_dirs = fuzzy.filter(all_dirs, query)
      picker.set_lines(current_dirs)
    end,
    on_select = function(idx, picker)
      local d = current_dirs[idx]
      if not d then return end
      picker.close()
      -- Schedule so the floats finish closing before netrw takes over the window
      vim.schedule(function()
        require("badal.core.file_explorer").reveal_dir(d)
      end)
    end,
  })
end

return M
