-- Plugin-free language server setup on nvim 0.9's built-in client: no
-- nvim-lspconfig, no mason. Each server below is started with vim.lsp.start()
-- from a FileType autocmd, but only if its binary is on PATH, so a server you
-- haven't installed simply never runs (:LspStatus shows what's missing).
-- vim.lsp.start reuses a running client with the same name and root_dir, so
-- every file in one project shares one server.
--
-- Completion is omni-completion fed by the server: <C-Space> in insert mode.
local M = {}

local servers = {
  marksman = {
    cmd = { "marksman", "server" },
    filetypes = { "markdown" },
    root = { ".marksman.toml", ".git" },
    install = "dnf install marksman, or the binary from github.com/artempyanykh/marksman/releases",
  },
  jsonls = {
    cmd = { "vscode-json-language-server", "--stdio" },
    filetypes = { "json", "jsonc" },
    root = { ".git" },
    init_options = { provideFormatter = true },
    install = "npm i -g vscode-langservers-extracted",
  },
  bashls = {
    cmd = { "bash-language-server", "start" },
    filetypes = { "sh", "bash" },
    root = { ".git" },
    install = "npm i -g bash-language-server",
  },
  pyright = {
    cmd = { "pyright-langserver", "--stdio" },
    filetypes = { "python" },
    root = { "pyproject.toml", "setup.py", "setup.cfg", "requirements.txt", "Pipfile", ".git" },
    settings = {
      python = {
        analysis = { autoSearchPaths = true, useLibraryCodeForTypes = true, diagnosticMode = "openFilesOnly" },
      },
    },
    install = "npm i -g pyright",
  },
  gopls = {
    cmd = { "gopls" },
    filetypes = { "go", "gomod", "gowork", "gotmpl" },
    root = { "go.work", "go.mod", ".git" },
    install = "go install golang.org/x/tools/gopls@latest",
  },
  jdtls = {
    -- jdtls keeps a per-project index; -data gives each project root its own
    cmd = function(root)
      local name = root:gsub("[/\\:]", "_")
      return { "jdtls", "-data", vim.fn.stdpath("cache") .. "/jdtls/" .. name }
    end,
    filetypes = { "java" },
    root = { "settings.gradle", "settings.gradle.kts", "pom.xml", "build.gradle", "build.gradle.kts", ".git" },
    install = "the jdtls tarball from download.eclipse.org/jdtls, with its bin/ on PATH",
  },
  kotlin_ls = {
    cmd = { "kotlin-language-server" },
    filetypes = { "kotlin" },
    root = { "settings.gradle", "settings.gradle.kts", "pom.xml", "build.gradle", "build.gradle.kts", ".git" },
    install = "the release zip from github.com/fwcd/kotlin-language-server, with its bin/ on PATH",
  },
}

local function binary(cfg)
  return type(cfg.cmd) == "table" and cfg.cmd[1] or cfg.cmd("")[1]
end

local function servers_for(ft)
  local found = {}
  for name, cfg in pairs(servers) do
    if vim.tbl_contains(cfg.filetypes, ft) then
      found[name] = cfg
    end
  end
  return found
end

-- Nearest directory above the file holding one of the markers, else the
-- file's own directory (single-file mode).
local function root_dir(buf, markers)
  local file = vim.api.nvim_buf_get_name(buf)
  local dir = vim.fn.fnamemodify(file, ":p:h")
  local hit = vim.fs.find(markers, { upward = true, path = dir })[1]
  return hit and vim.fs.dirname(hit) or dir
end

local function start(buf)
  if vim.bo[buf].buftype ~= "" or vim.api.nvim_buf_get_name(buf) == "" then
    return
  end
  for name, cfg in pairs(servers_for(vim.bo[buf].filetype)) do
    if vim.fn.executable(binary(cfg)) == 1 then
      local root = root_dir(buf, cfg.root)
      vim.lsp.start({
        name = name,
        cmd = type(cfg.cmd) == "function" and cfg.cmd(root) or cfg.cmd,
        root_dir = root,
        settings = cfg.settings,
        init_options = cfg.init_options,
      }, { bufnr = buf })
    end
  end
end

-- Which servers apply to the current buffer, and whether each is installed
-- and running. Stands in for lspconfig's :LspInfo.
function M.status()
  local buf = vim.api.nvim_get_current_buf()
  local running = {}
  for _, c in ipairs(vim.lsp.get_active_clients({ bufnr = buf })) do
    running[c.name] = c
  end
  local lines = {}
  for name, cfg in pairs(servers_for(vim.bo[buf].filetype)) do
    if running[name] then
      table.insert(lines, ("%s: running (root %s)"):format(name, running[name].config.root_dir))
    elseif vim.fn.executable(binary(cfg)) == 1 then
      table.insert(lines, name .. ": installed, not attached")
    else
      table.insert(lines, ("%s: not installed (%s)"):format(name, cfg.install))
    end
  end
  if #lines == 0 then
    lines = { "No language server configured for filetype '" .. vim.bo[buf].filetype .. "'" }
  end
  vim.notify(table.concat(lines, "\n"))
end

vim.diagnostic.config({
  virtual_text = { spacing = 2, prefix = "●" },
  severity_sort = true,
  update_in_insert = false,
  float = { border = "rounded", source = "always" },
})

vim.lsp.handlers["textDocument/hover"] = vim.lsp.with(vim.lsp.handlers.hover, { border = "rounded" })
vim.lsp.handlers["textDocument/signatureHelp"] =
  vim.lsp.with(vim.lsp.handlers.signature_help, { border = "rounded" })

local group = vim.api.nvim_create_augroup("BadalLsp", { clear = true })

vim.api.nvim_create_autocmd("FileType", {
  group = group,
  callback = function(args) start(args.buf) end,
})

vim.api.nvim_create_autocmd("LspAttach", {
  group = group,
  callback = function(args)
    local buf = args.buf
    -- nvim only fills omnifunc when it's empty, and ftplugins like python's
    -- set their own, so claim it explicitly
    vim.bo[buf].omnifunc = "v:lua.vim.lsp.omnifunc"

    local function map(mode, lhs, rhs, desc)
      vim.keymap.set(mode, lhs, rhs, { buffer = buf, desc = desc })
    end
    map("n", "gd", vim.lsp.buf.definition, "Go to definition")
    map("n", "gD", vim.lsp.buf.declaration, "Go to declaration")
    map("n", "gi", vim.lsp.buf.implementation, "Go to implementation")
    map("n", "gr", vim.lsp.buf.references, "List references")
    map("n", "K", vim.lsp.buf.hover, "Hover documentation")
    map("i", "<C-s>", vim.lsp.buf.signature_help, "Signature help")
    map("n", "<leader>rn", vim.lsp.buf.rename, "Rename symbol")
    map({ "n", "v" }, "<leader>ca", vim.lsp.buf.code_action, "Code action")
    -- terminals send <C-Space> as NUL, which nvim reads as <C-@>
    map("i", "<C-Space>", "<C-x><C-o>", "LSP completion")
    map("i", "<C-@>", "<C-x><C-o>", "LSP completion")
  end,
})

-- diagnostics come from more than LSP, so these are global
vim.keymap.set("n", "[d", vim.diagnostic.goto_prev, { desc = "Previous diagnostic" })
vim.keymap.set("n", "]d", vim.diagnostic.goto_next, { desc = "Next diagnostic" })
vim.keymap.set("n", "<leader>dd", vim.diagnostic.open_float, { desc = "Show diagnostic under cursor" })
vim.keymap.set("n", "<leader>dl", vim.diagnostic.setloclist, { desc = "List buffer diagnostics" })

vim.api.nvim_create_user_command("LspStatus", M.status, { desc = "Language servers for this buffer" })

return M
