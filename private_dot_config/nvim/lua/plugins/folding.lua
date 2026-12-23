return {
  {
    "kevinhwang91/nvim-ufo",
    dependencies = { "kevinhwang91/promise-async" },
    opts = {
      max_display_width = 120,
      keep_comments = {},
      filetype_overrides = {},
    },
    config = function(_, opts)
      require("config.folding").setup(opts)
    end,
  },
  {
    "nvim-treesitter/nvim-treesitter",
    opts = { folds = { enable = false } },
  },
  {
    "neovim/nvim-lspconfig",
    opts = { folds = { enabled = false } },
  },
}
