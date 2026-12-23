return {
  {
    "Darazaki/indent-o-matic",
    opts = {},
    config = function(_, opts)
      local indent = require("indent-o-matic")
      indent.setup(opts)

      local function detect(buf)
        if not vim.api.nvim_buf_is_valid(buf) then
          return
        end

        vim.api.nvim_buf_call(buf, function()
          local tabstop = vim.bo.tabstop
          local ok, err = pcall(indent.detect)
          vim.bo.tabstop = tabstop
          if not ok then
            error(err)
          end
        end)
      end

      pcall(vim.api.nvim_del_augroup_by_name, "indent_o_matic")
      local group = vim.api.nvim_create_augroup("user_indent_detection", { clear = true })

      vim.api.nvim_create_autocmd("BufReadPost", {
        group = group,
        callback = function(args)
          detect(args.buf)
        end,
      })
      vim.api.nvim_create_autocmd("BufNewFile", {
        group = group,
        callback = function(args)
          vim.api.nvim_create_autocmd("BufWritePost", {
            group = group,
            buffer = args.buf,
            once = true,
            callback = function(write_args)
              detect(write_args.buf)
            end,
          })
        end,
      })

      pcall(vim.api.nvim_del_user_command, "IndentOMatic")
      vim.api.nvim_create_user_command("IndentOMatic", function()
        detect(vim.api.nvim_get_current_buf())
      end, { desc = "Detect indentation without changing tabstop" })
    end,
  },
}
