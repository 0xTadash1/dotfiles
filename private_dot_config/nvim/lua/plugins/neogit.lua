return {
  {
    "NeogitOrg/neogit",
    cmd = "Neogit",
    keys = {
      { "<leader>gn", "<cmd>Neogit<cr>", desc = "Neogit" },
    },
    dependencies = {
      "nvim-lua/plenary.nvim",
      "folke/snacks.nvim",
      { "esmuellert/codediff.nvim", cmd = "CodeDiff" },
    },
    opts = {
      integrations = {
        codediff = true,
        snacks = true,
      },
      diff_viewer = "codediff",
    },
  },
}
