-- Plugin-free formatter runner: pipes the buffer through an external formatter
-- and applies only the lines that changed, so the cursor, marks and folds
-- outside the edited hunks stay put.
--
-- Each filetype lists candidates in order of preference; the first one that
-- is usable wins. A candidate is either an argv list (usable when its binary
-- is on PATH; "%" is replaced with the buffer's file path, which formatters
-- like prettier/ruff/stylua use to find their config and infer the language)
-- or the string "lsp" (usable when an attached language server can format).
--
-- <leader>cf formats on demand; BufWritePre formats on save unless
-- :FormatOnSaveToggle turned it off. On save, a filetype with no usable
-- formatter is skipped silently; on demand, it says so.
local M = {}

local formatters = {
  markdown = { { "prettier", "--stdin-filepath", "%" } },
  -- jq comes last: jq 1.6 re-parses numbers as doubles, so large integers lose
  -- precision. prettier and jsonls rewrite whitespace only.
  json = { { "prettier", "--stdin-filepath", "%" }, "lsp", { "jq", "." } },
  jsonc = { { "prettier", "--stdin-filepath", "%" }, "lsp" },
  yaml = { { "prettier", "--stdin-filepath", "%" } },
  python = {
    { "ruff", "format", "--stdin-filename", "%", "-" },
    { "black", "--quiet", "--stdin-filename", "%", "-" },
    "lsp",
  },
  go = { { "goimports" }, { "gofmt" }, "lsp" },
  -- shfmt has no zsh mode, so zsh files are left alone
  sh = { { "shfmt", "-i", "2", "-filename", "%" }, "lsp" },
  bash = { { "shfmt", "-i", "2", "-filename", "%" }, "lsp" },
  lua = { { "stylua", "--stdin-filepath", "%", "-" } },
  java = { { "google-java-format", "-" }, "lsp" },
  kotlin = { { "ktfmt", "-" }, "lsp" },
}

vim.g.format_on_save = vim.g.format_on_save ~= false

local function lsp_can_format(buf)
  for _, client in ipairs(vim.lsp.get_active_clients({ bufnr = buf })) do
    if client.supports_method("textDocument/formatting") then
      return true
    end
  end
  return false
end

-- First usable candidate for the buffer's filetype, or nil.
local function pick(buf)
  for _, cand in ipairs(formatters[vim.bo[buf].filetype] or {}) do
    if cand == "lsp" then
      if lsp_can_format(buf) then return cand end
    elseif vim.fn.executable(cand[1]) == 1 then
      return cand
    end
  end
  return nil
end

-- Run argv with `lines` on stdin; returns the stdout lines, or nil + message.
local function run(argv, lines, cwd)
  local stdout, stderr = {}, {}
  local ok, job = pcall(vim.fn.jobstart, argv, {
    cwd = cwd,
    stdout_buffered = true,
    stderr_buffered = true,
    on_stdout = function(_, data) stdout = data end,
    on_stderr = function(_, data) stderr = data end,
  })
  if not ok or job <= 0 then
    return nil, "could not start " .. argv[1]
  end
  -- a trailing "" makes chansend end the last line with a newline
  vim.fn.chansend(job, vim.list_extend(vim.list_slice(lines), { "" }))
  vim.fn.chanclose(job, "stdin")
  local code = vim.fn.jobwait({ job }, 10000)[1]
  if code == -1 then
    vim.fn.jobstop(job)
    return nil, argv[1] .. " timed out"
  end
  if code ~= 0 then
    return nil, argv[1] .. " failed: " .. vim.trim(table.concat(stderr, "\n"))
  end
  -- buffered output ends with "" when the text ended in a newline
  if stdout[#stdout] == "" then
    table.remove(stdout)
  end
  return stdout
end

-- Replace only the changed hunks, bottom-up so earlier line numbers stay valid.
local function apply(buf, old, new)
  local a = table.concat(old, "\n") .. "\n"
  local b = table.concat(new, "\n") .. "\n"
  if a == b then return end
  local hunks = vim.diff(a, b, { result_type = "indices", algorithm = "histogram" })
  for i = #hunks, 1, -1 do
    local sa, ca, sb, cb = unpack(hunks[i])
    -- for a pure insertion, start_a is the line *after* which to insert
    local first = ca == 0 and sa or sa - 1
    vim.api.nvim_buf_set_lines(buf, first, first + ca, false, vim.list_slice(new, sb, sb + cb - 1))
  end
end

function M.format(opts)
  opts = opts or {}
  local buf = opts.buf or vim.api.nvim_get_current_buf()
  local cand = pick(buf)
  if not cand then
    if not opts.silent then
      vim.notify("No formatter available for filetype '" .. vim.bo[buf].filetype .. "'", vim.log.levels.WARN)
    end
    return
  end

  if cand == "lsp" then
    vim.lsp.buf.format({ bufnr = buf, async = false, timeout_ms = 5000 })
    return
  end

  local file = vim.api.nvim_buf_get_name(buf)
  local argv = vim.tbl_map(function(arg)
    return arg == "%" and file or arg
  end, cand)
  local cwd = file ~= "" and vim.fn.fnamemodify(file, ":h") or nil
  if cwd and vim.fn.isdirectory(cwd) == 0 then cwd = nil end

  local old = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
  local new, err = run(argv, old, cwd)
  if not new then
    vim.notify("Format: " .. err, vim.log.levels.ERROR)
    return
  end
  apply(buf, old, new)
end

function M.toggle_on_save()
  vim.g.format_on_save = not vim.g.format_on_save
  vim.notify("Format on save " .. (vim.g.format_on_save and "enabled" or "disabled"))
end

vim.api.nvim_create_autocmd("BufWritePre", {
  group = vim.api.nvim_create_augroup("BadalFormatOnSave", { clear = true }),
  callback = function(args)
    if vim.g.format_on_save and vim.b[args.buf].format_on_save ~= false then
      M.format({ buf = args.buf, silent = true })
    end
  end,
})

vim.api.nvim_create_user_command("Format", function() M.format() end, { desc = "Format the buffer" })
vim.api.nvim_create_user_command("FormatOnSaveToggle", M.toggle_on_save, { desc = "Toggle format on save" })

return M
