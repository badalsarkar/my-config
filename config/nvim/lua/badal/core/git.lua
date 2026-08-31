-- Shared git plumbing: locating the repository a path belongs to, and reading
-- `git status` for it.
--
-- Split out of git_diff.lua so everything that talks to git agrees on how a
-- buffer maps onto a repository - in particular on resolving symlinks, which
-- these configs are always used through.

local M = {}

-- How long (ms) a `git status` / `git rev-parse` result is reused before it is
-- read again. The netrw decorations ask for status far more often than it can
-- realistically change, and every ask is a subprocess.
local TTL = 1000

local status_cache = {} -- root -> { data = ..., ts = ms }
local root_cache = {}   -- dir  -> { root = ... or false, ts = ms }

-- Resolve `dir` through symlinks and return the work tree it sits in, or nil
-- when it is not inside a git repository.
--
-- The resolve matters: these configs are used via symlinks (~/.config/nvim ->
-- this repo) and `rev-parse --show-toplevel` answers with the real path, so an
-- unresolved path would never sit under the root it is compared against.
function M.root(dir)
  dir = vim.fn.resolve(vim.fn.fnamemodify(dir, ":p"))

  local cached = root_cache[dir]
  if cached and (vim.loop.now() - cached.ts) < TTL then
    return cached.root or nil
  end

  local out = vim.fn.systemlist({ "git", "-C", dir, "rev-parse", "--show-toplevel" })[1]
  local root = nil
  if vim.v.shell_error == 0 and out ~= nil and out ~= "" then
    root = (vim.fn.resolve(out):gsub("/$", ""))
  end

  root_cache[dir] = { root = root or false, ts = vim.loop.now() }
  return root
end

-- Split a file path into the work tree holding it and its path relative to
-- that root, or nil, nil when it is outside a repository.
function M.repo_path(file)
  local resolved = vim.fn.resolve(vim.fn.fnamemodify(file, ":p"))

  local root = M.root(vim.fn.fnamemodify(resolved, ":h"))
  if root == nil then
    return nil, nil
  end
  if resolved:sub(1, #root + 1) ~= root .. "/" then
    return nil, nil
  end
  return root, resolved:sub(#root + 2)
end

-- Turn porcelain output into
--   files: relative path -> single status letter ("M", "A", "D", "?", ...)
--   dirs:  relative dir  -> how many changed files live anywhere below it
local function parse(lines)
  local files, dirs = {}, {}

  for _, line in ipairs(lines) do
    -- "XY path": X is the staged status, Y the working-tree one. Show
    -- whichever side actually changed, preferring the unstaged one, since
    -- that is the edit still in front of you.
    local path = line:sub(4)
    if #line > 3 and path ~= "" then
      local x, y = line:sub(1, 1), line:sub(2, 2)
      files[path] = (y ~= " " and y ~= "" ) and y or x

      local dir = path:match("^(.*)/[^/]+$")
      while dir do
        dirs[dir] = (dirs[dir] or 0) + 1
        dir = dir:match("^(.*)/[^/]+$")
      end
    end
  end

  return { files = files, dirs = dirs }
end

-- `git status` for `root`, as { files = ..., dirs = ... } (see parse above),
-- plus the timestamp of the git call it came from - callers use that to tell
-- a cache hit from fresh data without re-reading it themselves.
--
-- -z is what makes the paths usable verbatim: without it git quotes and
-- escapes any path with unusual characters in it. systemlist() hands NUL back
-- as a newline *inside* each list item rather than splitting on it, so the
-- whole -z stream arrives as one item that has to be split again. (The one
-- path this cannot represent is a filename with a literal newline in it, which
-- comes back looking like two entries.)
--
-- --no-renames keeps every entry to a single path (a rename is reported as a
-- delete plus an add), and -uall lists untracked files individually so the
-- per-directory counts include them.
function M.status(root, force)
  local cached = status_cache[root]
  if not force and cached and (vim.loop.now() - cached.ts) < TTL then
    return cached.data, cached.ts
  end

  local out = vim.fn.systemlist({
    "git", "-C", root, "status", "--porcelain", "-z", "-uall", "--no-renames",
  })
  local lines = {}
  for _, chunk in ipairs(out) do
    vim.list_extend(lines, vim.split(chunk, "\n", { trimempty = true }))
  end
  local data = vim.v.shell_error == 0 and parse(lines) or { files = {}, dirs = {} }

  status_cache[root] = { data = data, ts = vim.loop.now() }
  return data, status_cache[root].ts
end

return M
