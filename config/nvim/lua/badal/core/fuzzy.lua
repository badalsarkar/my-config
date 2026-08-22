-- Lightweight fzf-style fuzzy matcher (no plugins required): case-insensitive
-- subsequence matching with a score that rewards consecutive runs and
-- word-boundary matches (start of string, after /_-. or whitespace, or a
-- lower->upper transition), so "fzz" for "file_search.lua" outscores a
-- scattered subsequence match. This is a greedy single-pass matcher, not a
-- full DP optimum like real fzf, but that's plenty for filtering file lists
-- and grep lines interactively.

local M = {}

local function is_boundary(str, idx)
  if idx == 1 then return true end
  local prev = str:sub(idx - 1, idx - 1)
  local cur = str:sub(idx, idx)
  if prev:match("[/_%-%.%s]") then return true end
  if prev:match("%l") and cur:match("%u") then return true end
  return false
end

-- Returns a score (higher = better) if `query` is a case-insensitive
-- subsequence of `item`, or nil if it isn't a match at all.
function M.score(item, query)
  if query == "" then return 0 end
  local hay, needle = item:lower(), query:lower()
  local hlen, nlen = #hay, #needle
  local hi, ni = 1, 1
  local score, consecutive, first_match = 0, 0, nil
  while hi <= hlen and ni <= nlen do
    if hay:sub(hi, hi) == needle:sub(ni, ni) then
      first_match = first_match or hi
      consecutive = consecutive + 1
      score = score + 1 + consecutive * 2
      if is_boundary(item, hi) then score = score + 8 end
      ni = ni + 1
    else
      consecutive = 0
    end
    hi = hi + 1
  end
  if ni <= nlen then return nil end -- ran out of haystack before matching every char

  -- Earlier, tighter matches sort first.
  score = score - (first_match or 1)
  score = score - (hlen - nlen) * 0.05

  -- A real (contiguous) substring match always outranks a scattered one,
  -- no matter how many word-boundary bonuses the scattered match racked up
  -- along the way — without this, a long line with several boundary-aligned
  -- words can outscore a short line where the query appears verbatim.
  local substr_pos = hay:find(needle, 1, true)
  if substr_pos then
    score = score + 1000 - substr_pos
  end

  return score
end

-- Filters and ranks `items` (a list of strings) by fuzzy match against
-- `query`, best match first. An empty query returns all items, unranked.
function M.filter(items, query)
  if query == "" then return vim.list_slice(items) end
  local scored = {}
  for _, item in ipairs(items) do
    local s = M.score(item, query)
    if s then table.insert(scored, { item = item, score = s }) end
  end
  table.sort(scored, function(a, b) return a.score > b.score end)
  local result = {}
  for _, entry in ipairs(scored) do
    table.insert(result, entry.item)
  end
  return result
end

return M
