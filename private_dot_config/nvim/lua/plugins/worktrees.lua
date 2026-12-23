return {
  {
    "afonsofrancof/worktrees.nvim",
    event = "VeryLazy",
    opts = {
      base_path = "..",
      path_template = ".wt/{branch}",
      mappings = {
        create = "<leader>gW",
        switch = "<leader>gw",
      },
    },
  },
}
