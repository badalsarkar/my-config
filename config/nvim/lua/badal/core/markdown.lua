-- Markdown editing helpers, wired up per buffer from after/ftplugin/markdown.lua:
--
--   <CR> (insert, at end of line) / o (normal)
--       continue the list or blockquote the cursor is in: "- ", "* ", "+ ",
--       "1. " (incremented), "- [ ] " (always a fresh unchecked box), "> ".
--       <CR> on an item with no text yet ends the list instead.
--   <leader>mx   toggle the checkbox on the line (or every line of a visual
--                selection); a bullet gains a box, plain text becomes "- [ ] "
--   <leader>mh   heading outline picker: fuzzy-find a heading and jump to it
--
-- Lines inside fenced code blocks are left alone by all three.
local wu = require("badal.core.window_utils")
local fuzzy = require("badal.core.fuzzy")

local M = {}

-- Is 0-based row inside a ``` / ~~~ fence? Counts fence lines above it, which
-- is all a markdown fence is, and avoids depending on the parse tree.
local function in_fence(buf, row)
  local inside = false
  for _, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, row, false)) do
    if line:match("^%s*```") or line:match("^%s*~~~") then
      inside = not inside
    end
  end
  return inside
end

-- Split a list/quote line into (marker-for-the-next-line, text-after-marker),
-- or nil when the line is not a list item or quote. The marker carries no
-- leading whitespace: 'autoindent' has already copied the indent onto the new
-- line by the time it is typed.
local function continuation(line)
  local bullet, rest = line:match("^%s*([-*+])%s+%[[ xX]%]%s?(.*)$")
  if bullet then return bullet .. " [ ] ", rest end
  bullet, rest = line:match("^%s*([-*+])%s+(.*)$")
  if bullet then return bullet .. " ", rest end
  local num, delim
  num, delim, rest = line:match("^%s*(%d+)([.)])%s+(.*)$")
  if num then return (tonumber(num) + 1) .. delim .. " ", rest end
  local quote
  quote, rest = line:match("^%s*(>+)%s?(.*)$")
  if quote then return quote .. " ", rest end
  return nil
end

-- Both list helpers return keys rather than editing the buffer, so the edit is
-- ordinary typing: dot-repeatable and recorded into macros. That relies on the
-- new line holding only the autoindent, which is why after/ftplugin/markdown.lua
-- drops "r" and "o" from 'formatoptions' (no auto-inserted comment leader).
-- Don't reach for <C-u> to clear the new line instead: at column 0 with
-- 'backspace' including "eol" it deletes the line break and joins the lines.
--
-- <CR> must not be an <expr> mapping. When keys are already queued (a macro,
-- fast typing), insert mode reads ahead to batch ordinary characters, and that
-- read-ahead evaluates the next <expr> mapping before the previous one's
-- marker has reached the buffer: "<CR><CR>" on a list item would see an empty
-- line. A plain Lua mapping runs only when it is reached, and it pushes its
-- keys onto the *front* of typeahead ("i" flag), ahead of anything still
-- queued behind it.
function M.enter()
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  local line = vim.api.nvim_get_current_line()
  if vim.fn.pumvisible() == 1 or col < #line or in_fence(0, row - 1) then
    return "<CR>"
  end
  local marker, rest = continuation(line)
  if not marker then
    return "<CR>"
  end
  if vim.trim(rest) == "" then
    -- an empty item ends the list: clear the line (the cursor is past the
    -- marker, so <C-u> stops at the start of the line)
    return "<C-u>"
  end
  return "<CR>" .. marker
end

function M.open_line()
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local marker = vim.v.count <= 1 and not in_fence(0, row - 1)
    and continuation(vim.api.nvim_get_current_line())
  return "o" .. (marker or "")
end

local function toggle_line(line)
  local ind, bullet, mark, rest = line:match("^(%s*)([-*+]%s+)%[([ xX])%](.*)$")
  if ind then
    return ind .. bullet .. "[" .. (mark == " " and "x" or " ") .. "]" .. rest
  end
  ind, bullet, rest = line:match("^(%s*)([-*+]%s+)(.*)$")
  if ind then return ind .. bullet .. "[ ] " .. rest end
  ind, rest = line:match("^(%s*)(.*)$")
  if rest == "" then return line end
  return ind .. "- [ ] " .. rest
end

function M.toggle_checkbox()
  local buf = vim.api.nvim_get_current_buf()
  local first, last = vim.fn.line("v"), vim.fn.line(".")
  if first > last then first, last = last, first end
  local lines = vim.api.nvim_buf_get_lines(buf, first - 1, last, false)
  for i, line in ipairs(lines) do
    lines[i] = toggle_line(line)
  end
  vim.api.nvim_buf_set_lines(buf, first - 1, last, false, lines)
  if vim.fn.mode():match("[vV\22]") then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", false)
  end
end

-- ATX headings ("# ..." to "###### ...") outside fences, in document order.
local function headings(buf)
  local found, inside = {}, false
  for lnum, line in ipairs(vim.api.nvim_buf_get_lines(buf, 0, -1, false)) do
    if line:match("^%s*```") or line:match("^%s*~~~") then
      inside = not inside
    elseif not inside then
      local hashes, title = line:match("^(#+)%s+(.-)%s*$")
      if hashes and #hashes <= 6 then
        -- an optional closing "###" run only counts after whitespace ("C#" stays)
        title = title:gsub("%s+#+$", "")
        table.insert(found, {
          lnum = lnum,
          title = title,
          display = string.rep("  ", #hashes - 1) .. hashes .. " " .. title,
        })
      end
    end
  end
  return found
end

function M.outline()
  local buf = vim.api.nvim_get_current_buf()
  local all = headings(buf)
  if #all == 0 then
    vim.notify("No headings in this file", vim.log.levels.WARN)
    return
  end

  local shown = {}
  wu.open_picker({
    title = " Headings ",
    list_height = math.min(20, #all, math.floor(vim.o.lines * 0.5)),
    on_query = function(query, picker)
      if query == "" then
        shown = all -- document order, not ranked
      else
        -- rank on the title alone, so "#" and the indent never match
        local scored = {}
        for _, h in ipairs(all) do
          local s = fuzzy.score(h.title, query)
          if s then table.insert(scored, { h = h, s = s }) end
        end
        table.sort(scored, function(a, b) return a.s > b.s end)
        shown = vim.tbl_map(function(e) return e.h end, scored)
      end
      picker.set_lines(vim.tbl_map(function(h) return h.display end, shown))
    end,
    on_select = function(idx, picker)
      local h = shown[idx]
      if not h then return end
      picker.close()
      vim.schedule(function()
        if vim.api.nvim_win_is_valid(picker.caller_win) then
          vim.api.nvim_set_current_win(picker.caller_win)
        end
        vim.api.nvim_win_set_cursor(0, { h.lnum, 0 })
        vim.cmd("normal! zvzt")
        vim.cmd("stopinsert")
      end)
    end,
  })
end

function M.setup_buffer(buf)
  local function map(mode, lhs, rhs, desc, expr)
    vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = desc, expr = expr })
  end
  map("i", "<CR>", function()
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(M.enter(), true, false, true), "in", false)
  end, "Newline, continuing the list")
  map("n", "o", M.open_line, "Open line, continuing the list", true)
  map({ "n", "v" }, "<leader>mx", M.toggle_checkbox, "Toggle markdown checkbox")
  map("n", "<leader>mh", M.outline, "Jump to a markdown heading")
end

return M
