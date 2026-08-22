-- Interactive project-wide string search using ripgrep (no plugins required).
-- See window_utils.lua for the shared picker layout and navigation.
--
-- ripgrep dumps every line of every file under nvim's cwd once, up front;
-- from then on each keystroke fuzzy-filters and ranks that cached corpus
-- entirely in Lua (see fuzzy.lua), so results update fuzzily as you type
-- instead of needing an exact substring. Space-separated words are ANDed:
-- each word must fuzzy-match somewhere in the line for it to show, and their
-- scores add up so tighter, more-term matches sort first.

local wu = require("badal.core.window_utils")
local fuzzy = require("badal.core.fuzzy")

local M = {}

-- Cap on how many lines the corpus collection keeps, so a huge repo can't
-- stall the picker or blow up memory. Filtering afterwards is all local, so
-- this only costs time once, at picker open.
local CORPUS_CAP = 20000
-- Cap on how many ranked results are ever displayed at once.
local DISPLAY_LIMIT = 500

-- Parse ripgrep --vimgrep output ("path:lnum:col:text") into entries. `text`
-- is kept separately from `display` so fuzzy scoring only ever looks at the
-- actual line content, never the file path or line number — otherwise a
-- query like "todo" can fuzzy-subsequence-match a path like ".tmux.conf"
-- (t...o...d...o) and bury lines that are genuinely about TODOs.
local function parse_matches(lines)
  local matches = {}
  for _, line in ipairs(lines) do
    local file, lnum, col, text = line:match("^(.-):(%d+):(%d+):(.*)$")
    if file then
      text = text:gsub("^%s+", "")
      table.insert(matches, {
        file = file,
        lnum = tonumber(lnum),
        col = tonumber(col),
        text = text,
        display = string.format("%s:%s: %s", file, lnum, text),
      })
    end
  end
  return matches
end

-- Collect every line of every text file under cwd, once, via ripgrep: `^`
-- matches (zero-width) at the start of every line exactly once, so this
-- dumps the whole corpus without ripgrep needing a real pattern. The
-- trailing "." matters: without an explicit path ripgrep reads stdin, and
-- jobstart() hands it a pipe that never closes, so it would hang.
local function collect_corpus(on_done)
  local cmd = "rg --vimgrep --hidden --glob '!.git' -- '^' . | head -n " .. CORPUS_CAP
  local lines = {}
  return vim.fn.jobstart({ "sh", "-c", cmd }, {
    stdout_buffered = true,
    on_stdout = function(_, data)
      if data then lines = data end
    end,
    on_exit = function()
      on_done(parse_matches(lines))
    end,
  })
end

-- Split a query into search terms on whitespace.
local function split_terms(query)
  local terms = {}
  for word in query:gmatch("%S+") do
    table.insert(terms, word)
  end
  return terms
end

-- A match's combined score against every term (all must fuzzy-match
-- somewhere in the line's text, not its path or line number), or nil if any
-- term doesn't match at all.
local function score_match(m, terms)
  local total = 0
  for _, term in ipairs(terms) do
    local s = fuzzy.score(m.text, term)
    if not s then return nil end
    total = total + s
  end
  return total
end

-- initial_query pre-fills the prompt (used by the word-under-cursor mapping).
function M.grep_files(initial_query)
  if vim.fn.executable("rg") ~= 1 then
    vim.notify("ripgrep (rg) is required for <leader>fs", vim.log.levels.ERROR)
    return
  end

  -- current_matches: the entries currently listed in the results window
  local current_matches = {}
  local corpus = nil
  local closed = false
  -- If a query comes in before the corpus is ready, remember it and rerun
  -- once collect_corpus finishes.
  local pending_query, pending_picker = nil, nil
  local corpus_job = nil

  -- Highlight the first term inside the results so matches are easy to spot.
  -- Fuzzy matches aren't always a contiguous substring, so this only lights
  -- up the lines where the first term happens to appear literally too.
  local function highlight_term(picker, term)
    if not vim.api.nvim_win_is_valid(picker.rwin) then return end
    vim.api.nvim_win_call(picker.rwin, function()
      vim.fn.clearmatches()
      if term and term ~= "" then
        -- \V = very nomagic, so the term is treated literally
        vim.fn.matchadd("IncSearch", "\\c\\V" .. vim.fn.escape(term, "\\"))
      end
    end)
  end

  local function render(picker, matches, term)
    current_matches = matches
    if #matches == 0 then
      picker.set_lines({ "  (no matches)" })
    else
      local display = {}
      for _, m in ipairs(matches) do
        table.insert(display, m.display)
      end
      picker.set_lines(display)
    end
    highlight_term(picker, term)
  end

  local function run_query(query, picker)
    local terms = split_terms(query)
    if #terms == 0 then
      current_matches = {}
      picker.set_lines({ "  Type to search all files under " .. vim.fn.getcwd() })
      highlight_term(picker, nil)
      return
    end

    if not corpus then
      picker.set_lines({ "  Loading..." })
      pending_query, pending_picker = query, picker
      return
    end

    local scored = {}
    for _, m in ipairs(corpus) do
      local s = score_match(m, terms)
      if s then table.insert(scored, { m = m, s = s }) end
    end
    table.sort(scored, function(a, b) return a.s > b.s end)

    local matches = {}
    for i, entry in ipairs(scored) do
      if i > DISPLAY_LIMIT then break end
      table.insert(matches, entry.m)
    end
    render(picker, matches, terms[1])
  end

  wu.open_picker({
    title = " Search in Files ",
    results_title = " Matches ",
    width_frac = 0.8,
    list_height = math.max(5, math.floor(vim.o.lines * 0.4)),
    wrap = false,
    initial_query = initial_query,
    on_query = run_query,
    on_select = function(idx, picker)
      local m = current_matches[idx]
      if m then wu.open_file(picker, m.file, m.lnum, m.col) end
    end,
    on_close = function()
      closed = true
      pending_query, pending_picker = nil, nil
      if corpus_job then
        vim.fn.jobstop(corpus_job)
        corpus_job = nil
      end
    end,
  })

  corpus_job = collect_corpus(function(parsed)
    corpus_job = nil
    if closed then return end
    corpus = parsed
    if pending_query then
      local query, picker = pending_query, pending_picker
      pending_query, pending_picker = nil, nil
      run_query(query, picker)
    end
  end)
end

return M
