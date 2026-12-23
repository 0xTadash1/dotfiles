return {
  {
    "stevearc/overseer.nvim",
    opts = {
      output = {
        use_terminal = false,
      },
    },
  },
  {
    "vim-test/vim-test",
    dependencies = { "stevearc/overseer.nvim" },
    cmd = { "TestNearest", "TestFile", "TestSuite", "TestLast" },
    init = function()
      _G.VimTestOverseerStrategy = function(command)
        local overseer = require("overseer")
        local task = overseer.new_task({
          cmd = command,
          cwd = vim.fn.getcwd(),
          name = "vim-test: " .. command,
          components = {
            "default",
            { "open_output", direction = "dock", focus = false, on_start = "always" },
          },
        })
        task:start()
      end

      vim.cmd([[
        function! VimTestOverseerStrategy(cmd) abort
          call v:lua.VimTestOverseerStrategy(a:cmd)
        endfunction
        let g:test#custom_strategies = {'overseer': function('VimTestOverseerStrategy')}
      ]])

      vim.g["test#strategy"] = "overseer"
    end,
    keys = {
      { "<leader>tr", "<cmd>TestNearest<cr>", desc = "Run Nearest Test" },
      { "<leader>tf", "<cmd>TestFile<cr>", desc = "Run Test File" },
      { "<leader>ts", "<cmd>TestSuite<cr>", desc = "Run Test Suite" },
      { "<leader>tl", "<cmd>TestLast<cr>", desc = "Run Last Test" },
    },
  },
}
