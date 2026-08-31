-- What has changed since the last commit, in two places and without plugins:
--
--   * <leader>gs opens a picker over `git status` - every changed file, with
--     its status letter, fuzzy-filterable like the other pickers. <CR> opens
--     the file; <C-g> opens it and drops straight into the side-by-side diff.
--   * the netrw tree colours changed entries in place and tags them at the end
--     of the line: a file with its status letter (M, A, D, ?), a directory
--     with how many changed files sit below it, however deep.
--
-- The netrw decorations are extmarks, not text, so they work on netrw's
-- nomodifiable buffer and vanish cleanly when netrw redraws.

local git = require("badal.core.git")
local wu = require("badal.core.window_utils")
local fuzzy = require("badal.core.fuzzy")

local M = {}

local ns = vim.api.nvim_create_namespace("badal_git_status")
-- cleared on load, so re-sourcing this file replaces its autocmds rather than
-- stacking a second set of them
local group = vim.api.nvim_create_augroup("BadalGitStatus", { clear = true })

-- Don't rewalk a netrw buffer more often than this (ms) unless its contents
-- actually changed. Every walk re-reads `git status`, and netrw fires the
-- events that trigger one (CursorMoved above all) constantly.
local REDRAW_TTL = 1000

-- Status letter -> highlight group. Anything not listed here (T typechange,
-- R renames if they ever appear, C copies) reads as a modification.
local HL = {
  ["M"] = "BadalGitModified",
  ["A"] = "BadalGitAdded",
  ["D"] = "BadalGitDeleted",
  ["?"] = "BadalGitUntracked",
  ["U"] = "BadalGitConflict",
}

-- Added/Changed/Removed are the standard diff-ish groups every colorscheme
-- sets; `default` so an explicit override in a colorscheme or a later
-- :highlight wins over these.
local function define_highlights()
  local links = {
    BadalGitModified  = "Changed",
    BadalGitAdded     = "Added",
    BadalGitDeleted   = "Removed",
    BadalGitUntracked = "Added",
    BadalGitConflict  = "DiagnosticError",
    BadalGitDirty     = "Changed",
  }
  for group, target in pairs(links) do
    vim.api.nvim_set_hl(0, group, { link = target, default = true })
  end
end

define_highlights()
-- A colorscheme clears every highlight group, including these.
vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = define_highlights })

-- ── netrw decorations ─────────────────────────────────────────────────────

-- One netrw tree line, split up. Lines look like
--
--   "| | name"                 an entry, one indent string per nesting level
--   "| | name/"                a directory
--   "| | name@\t --> target"   a symlink (netrw appends ls -F style type chars:
--                              / dir, @ symlink, * executable, = socket)
--
-- Depth 0 is netrw's banner ('"' comments), the "../" entry and the tree root
-- itself, none of which name a file inside the tree, so they are skipped.
--
-- Returns nil for a line with nothing to decorate, else depth, name, is_dir
-- and the byte range covering the name.
local function parse_line(line, indent)
  if line:sub(1, 1) == '"' then
    return nil
  end

  local rest, depth = line, 0
  while rest:sub(1, #indent) == indent do
    depth = depth + 1
    rest = rest:sub(#indent + 1)
  end
  if depth == 0 then
    return nil
  end

  local entry = (rest:gsub("\t.*$", "")) -- drop a symlink's " --> target"
  local name = (entry:gsub("[/@*=|]$", ""))
  if name == "" or name == "." or name == ".." then
    return nil
  end

  local scol = depth * #indent
  return depth, name, entry:sub(-1) == "/", scol, scol + #entry
end

-- Where this netrw window is rooted. w:netrw_treetop is the tree listing's
-- root; b:netrw_curdir is what plain (non-tree) listings set.
local function tree_top(win)
  local top = vim.api.nvim_win_call(win, function()
    return vim.w.netrw_treetop or vim.b.netrw_curdir
  end)
  if top == nil or top == "" then
    return nil
  end
  return (vim.fn.resolve(vim.fn.fnamemodify(top, ":p")):gsub("/$", ""))
end

local drawn = {} -- buf -> { tick = changedtick, at = ms }

-- Paint git status onto the netrw tree in `win`. Cheap to call often: it
-- returns early unless the listing changed or the throttle expired.
function M.decorate(win, force)
  win = win or vim.api.nvim_get_current_win()
  if not vim.api.nvim_win_is_valid(win) then
    return
  end

  local buf = vim.api.nvim_win_get_buf(win)
  if vim.bo[buf].filetype ~= "netrw" then
    return
  end

  local tick = vim.api.nvim_buf_get_changedtick(buf)
  local last = drawn[buf]
  if not force and last and last.tick == tick and (vim.loop.now() - last.at) < REDRAW_TTL then
    return
  end
  drawn[buf] = { tick = tick, at = vim.loop.now() }

  vim.api.nvim_buf_clear_namespace(buf, ns, 0, -1)

  local top = tree_top(win)
  if top == nil then
    return
  end
  local root = git.root(top)
  -- Outside a repository, or looking at a tree rooted above one: nothing to
  -- draw. (A tree rooted above the repo would need a status read per subtree.)
  if root == nil or (top ~= root and top:sub(1, #root + 1) ~= root .. "/") then
    return
  end

  local st = git.status(root, force)
  local prefix = top == root and "" or (top:sub(#root + 2) .. "/")

  -- Rebuild each entry's path from the indented lines above it: stack[d] is
  -- the name of the directory the current line's depth-d ancestor sits in.
  local indent = require("badal.core.file_explorer").DEPTH
  local stack = {}

  for lnum, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
    local depth, name, is_dir, scol, ecol = parse_line(line, indent)
    if depth then
      stack[depth] = name
      for i = depth + 1, #stack do
        stack[i] = nil
      end

      local rel = prefix .. table.concat(stack, "/", 1, depth)
      local hl, tag
      if is_dir then
        local n = st.dirs[rel]
        if n then
          hl, tag = "BadalGitDirty", " ●" .. n
        end
      else
        local code = st.files[rel]
        if code then
          hl, tag = HL[code] or "BadalGitModified", " " .. code
        end
      end

      if hl then
        vim.api.nvim_buf_set_extmark(buf, ns, lnum - 1, scol, {
          end_col = ecol,
          hl_group = hl,
          hl_mode = "combine",
          virt_text = { { tag, hl } },
          virt_text_pos = "eol",
        })
      end
    end
  end
end

-- Decorate every netrw window on screen.
function M.refresh(force)
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    M.decorate(win, force)
  end
end

-- netrw fills the buffer after setting its filetype, so the first draw has to
-- wait for the listing to exist.
vim.api.nvim_create_autocmd("FileType", {
  group = group,
  pattern = "netrw",
  callback = function()
    vim.schedule(function()
      M.refresh(true)
    end)
  end,
})

-- Entering the tree, or expanding a directory in it, should show current
-- state; CursorMoved is what catches an expansion, since netrw redraws the
-- buffer in place with no event of its own. The throttle and the changedtick
-- check in decorate() are what keep that affordable.
vim.api.nvim_create_autocmd({ "BufEnter", "WinEnter", "CursorMoved", "TextChanged" }, {
  group = group,
  callback = function()
    M.decorate(vim.api.nvim_get_current_win(), false)
  end,
})

-- A write, or a git operation run outside nvim while it was in the
-- background, invalidates the counts outright.
vim.api.nvim_create_autocmd({ "BufWritePost", "FocusGained" }, {
  group = group,
  callback = function()
    M.refresh(true)
  end,
})

vim.api.nvim_create_autocmd("BufWipeout", {
  group = group,
  callback = function(args)
    drawn[args.buf] = nil
  end,
})

-- ── changed-files picker ──────────────────────────────────────────────────

local function collect_changed(root)
  local st = git.status(root, true)

  local entries = {}
  for path, code in pairs(st.files) do
    table.insert(entries, { path = path, code = code })
  end
  table.sort(entries, function(a, b) return a.path < b.path end)

  for _, e in ipairs(entries) do
    e.display = string.format("%s  %s", e.code, e.path)
  end
  return entries
end

-- Open `entry` in a real window, optionally dropping straight into the
-- side-by-side diff of it.
local function open_entry(entry, picker, with_diff)
  if entry.code == "D" then
    vim.notify(entry.path .. " was deleted", vim.log.levels.WARN)
    return
  end

  wu.open_file(picker, entry.abs)
  if with_diff then
    -- open_file schedules the :edit, so this lands right after it, in the
    -- window the file just opened in
    vim.schedule(function()
      require("badal.core.git_diff").toggle()
    end)
  end
end

function M.changed_files()
  local root = git.root(vim.fn.getcwd())
  if root == nil then
    vim.notify("Not inside a git repository", vim.log.levels.WARN)
    return
  end

  local all = collect_changed(root)
  if #all == 0 then
    vim.notify("No changes - working tree is clean", vim.log.levels.INFO)
    return
  end
  for _, e in ipairs(all) do
    e.abs = root .. "/" .. e.path
  end

  -- Fuzzy-match the path only: the status letter and the long label are there
  -- to read, not to match against (every "modified" file would answer to "m").
  local by_path = {}
  for _, e in ipairs(all) do
    by_path[e.path] = e
  end
  local paths = vim.tbl_map(function(e) return e.path end, all)

  local shown = {}

  local picker = wu.open_picker({
    title = string.format(" Changed Files (%d) ", #all),
    results_title = " <CR> open   <C-g> open + diff ",
    list_height = math.min(15, #all, math.floor(vim.o.lines * 0.5)),
    wrap = false,
    on_query = function(query, p)
      shown = {}
      local lines = {}
      for _, path in ipairs(fuzzy.filter(paths, query)) do
        local e = by_path[path]
        table.insert(shown, e)
        table.insert(lines, e.display)
      end
      p.set_lines(lines)
    end,
    on_select = function(idx, p)
      local e = shown[idx]
      if e then open_entry(e, p, false) end
    end,
  })

  for _, buf in ipairs({ picker.ibuf, picker.rbuf }) do
    vim.keymap.set({ "i", "n" }, "<C-g>", function()
      local e = shown[picker.selection()]
      if e then open_entry(e, picker, true) end
    end, { buffer = buf, noremap = true, desc = "Open with side-by-side diff" })
  end
end

vim.api.nvim_create_user_command("GitChanged", function()
  M.changed_files()
end, { desc = "Pick from the files changed since HEAD" })

return M
