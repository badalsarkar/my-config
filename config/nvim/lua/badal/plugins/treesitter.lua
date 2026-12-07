return {
  "nvim-treesitter/nvim-treesitter",
  branch = "master",
  build = ":TSUpdate",
  opts = {
    -- highlighting (and folding, see options.lua) for these; anything else
    -- falls back to nvim's regex syntax files. Parsers are compiled with gcc
    -- on first start after a new one is added here.
    ensure_installed = {
      "markdown", "markdown_inline",
      "json", "jsonc",
      "bash", "python",
      "go", "gomod", "gosum",
      "java", "kotlin",
      -- nvim's own languages, so editing this config is highlighted too
      "lua", "vim", "vimdoc", "query",
    },
    highlight = { enable = true },
  },
  config = function(_, opts)
    require("nvim-treesitter.configs").setup(opts)
  end,
}
