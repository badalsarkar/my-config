-- Side-by-side git diff for the file in the current buffer, using nvim's
-- built-in diff mode (no plugin, no gitsigns).
--
-- <leader>gd opens a vertical split to the LEFT holding the committed version
-- of the current file (`git show <rev>:<path>`) and turns diff mode on for both
-- windows, so nvim paints the usual DiffAdd/DiffChange/DiffText/DiffDelete
-- markers, binds the two windows' scrolling, and folds away unchanged regions.
-- ]c / [c jump between hunks. The same key closes it again.
--
-- The right-hand side is the live *buffer*, not the file on disk, so unsaved
-- edits show up in the diff too.
local M = {}

-- the one open diff, so <leader>gd can toggle and clean up both windows
local state = nil

-- Resolve the buffer's file through symlinks before asking git about it: the
-- configs in this repo are used via symlinks (~/.config/nvim -> repo), and
-- `rev-parse --show-toplevel` answers with the real path, so an unresolved
-- buffer name would never sit under the root we compare it to.
local function repo_path(file)
  local resolved = vim.fn.resolve(vim.fn.fnamemodify(file, ":p"))
  local dir = vim.fn.fnamemodify(resolved, ":h")

  local root = vim.fn.systemlist({ "git", "-C", dir, "rev-parse", "--show-toplevel" })[1]
  if vim.v.shell_error ~= 0 or root == nil or root == "" then
    return nil, nil
  end
  root = vim.fn.resolve(root)

  if resolved:sub(1, #root + 1) ~= root .. "/" then
    return nil, nil
  end
  return root, resolved:sub(#root + 2)
end

local function is_open()
  return state ~= nil
    and vim.api.nvim_buf_is_valid(state.buf)
    and vim.api.nvim_win_is_valid(state.win)
end

function M.close()
  if state == nil then
    return
  end

  -- diffoff on the file's own window; the scratch window goes away entirely,
  -- and bufhidden=wipe takes its buffer with it
  if vim.api.nvim_win_is_valid(state.target_win) then
    vim.api.nvim_win_call(state.target_win, function()
      vim.cmd("diffoff")
    end)
  end
  if vim.api.nvim_win_is_valid(state.win) then
    vim.api.nvim_win_close(state.win, true)
  end

  state = nil
end

-- rev defaults to HEAD; any git revision works (`:GitDiff main`, `:GitDiff HEAD~3`)
function M.open(rev)
  rev = (rev ~= nil and rev ~= "") and rev or "HEAD"

  local file = vim.api.nvim_buf_get_name(0)
  if file == "" then
    vim.notify("No file in the current buffer", vim.log.levels.WARN)
    return
  end
  if vim.bo.buftype ~= "" then
    vim.notify("Current buffer is not a file", vim.log.levels.WARN)
    return
  end

  local root, relpath = repo_path(file)
  if root == nil then
    vim.notify("Not inside a git repository", vim.log.levels.WARN)
    return
  end

  local lines = vim.fn.systemlist({ "git", "-C", root, "show", rev .. ":" .. relpath })
  if vim.v.shell_error ~= 0 then
    -- untracked at this rev: diff against nothing, so the whole file reads as added
    vim.notify(relpath .. " is not in " .. rev .. " (showing it as a new file)", vim.log.levels.INFO)
    lines = {}
  end

  M.close()

  local target_win = vim.api.nvim_get_current_win()
  local filetype = vim.bo.filetype

  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  -- name is cosmetic (it is what the statusline shows); a stale buffer of the
  -- same name would make this throw, and the diff works fine unnamed
  pcall(vim.api.nvim_buf_set_name, buf, rev .. ":" .. relpath)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modified = false
  vim.bo[buf].modifiable = false
  vim.bo[buf].filetype = filetype

  -- old version on the left, working copy on the right, matching `git diff`
  vim.cmd("leftabove vsplit")
  local win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_buf(win, buf)
  vim.cmd("diffthis")

  vim.keymap.set("n", "q", function()
    M.close()
  end, { buffer = buf, desc = "Close git diff" })

  vim.api.nvim_set_current_win(target_win)
  vim.cmd("diffthis")

  state = { buf = buf, win = win, target_win = target_win, rev = rev }
end

function M.toggle(rev)
  -- an explicit, different rev re-opens against that one rather than closing
  local switching = is_open() and rev ~= nil and rev ~= "" and rev ~= state.rev
  if is_open() and not switching then
    M.close()
    return
  end
  -- a half-torn-down diff (one window closed by hand) leaves stale state
  if not is_open() then
    state = nil
  end
  M.open(rev)
end

vim.api.nvim_create_user_command("GitDiff", function(opts)
  M.toggle(opts.args)
end, { nargs = "?", desc = "Toggle side-by-side git diff of the current file" })

return M
