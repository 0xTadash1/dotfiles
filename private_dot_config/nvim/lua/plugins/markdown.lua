local markdown_filetypes = { "markdown", "markdown.mdx", "text", "tex", "plaintex", "norg" }
local render_markdown_filetypes = { "markdown", "norg", "rmd", "org", "codecompanion", "gitcommit" }
local markdownlint_config = vim.fn.stdpath("config") .. "/markdownlint.jsonc"
local heading_underline_h1 = "UserRenderMarkdownH1Underline"
local heading_underline_h2 = "UserRenderMarkdownH2Underline"
local heading_backgrounds = {
  heading_underline_h1,
  heading_underline_h2,
  "RenderMarkdownH3Bg",
  "RenderMarkdownH4Bg",
  "RenderMarkdownH5Bg",
  "RenderMarkdownH6Bg",
}
local heading_widths = { "full", "full", "block", "block", "block", "block" }

local function load_plugin(plugin)
  local ok, lazy = pcall(require, "lazy")
  if ok then
    lazy.load({ plugins = { plugin } })
  end
end

local function set_markdown_wrap_for_render_markdown()
  vim.opt_local.wrap = true
  vim.opt_local.linebreak = false
  vim.opt_local.breakindent = false
end

local function set_render_markdown(buf, enabled)
  load_plugin("render-markdown.nvim")

  local ok, manager = pcall(require, "render-markdown.core.manager")
  if ok then
    manager.set_buf(buf, enabled)
  end
end

local function use_render_markdown()
  local buf = vim.api.nvim_get_current_buf()
  set_markdown_wrap_for_render_markdown()
  set_render_markdown(buf, true)
  vim.notify("Using render-markdown.nvim for this buffer", vim.log.levels.INFO)
end

local function set_markdown_heading_highlights()
  local h1 = vim.api.nvim_get_hl(0, { name = "RenderMarkdownH1Bg" })
  local h2 = vim.api.nvim_get_hl(0, { name = "RenderMarkdownH2Bg" })
  local h1_fg = vim.api.nvim_get_hl(0, { name = "@markup.heading.1.markdown" })
  local h2_fg = vim.api.nvim_get_hl(0, { name = "@markup.heading.2.markdown" })
  h1.fg = h1_fg.fg
  h2.fg = h2_fg.fg
  h1.underline = true
  h2.underline = false
  vim.api.nvim_set_hl(0, heading_underline_h1, h1)
  vim.api.nvim_set_hl(0, heading_underline_h2, h2)
end

return {
  {
    "gaoDean/autolist.nvim",
    ft = markdown_filetypes,
    config = function()
      require("autolist").setup()

      local group = vim.api.nvim_create_augroup("user_autolist_keymaps", { clear = true })
      vim.api.nvim_create_autocmd("FileType", {
        group = group,
        pattern = markdown_filetypes,
        callback = function(event)
          local function map(mode, lhs, rhs, desc, opts)
            opts = vim.tbl_extend("force", { buffer = event.buf, silent = true, desc = desc }, opts or {})
            vim.keymap.set(mode, lhs, rhs, opts)
          end

          map("i", "<Tab>", "<cmd>AutolistTab<cr>", "Autolist indent")
          map("i", "<S-Tab>", "<cmd>AutolistShiftTab<cr>", "Autolist outdent")
          map("i", "<CR>", "<CR><cmd>AutolistNewBullet<cr>", "Autolist new bullet")
          map("n", "o", "o<cmd>AutolistNewBullet<cr>", "Autolist new bullet")
          map("n", "O", "O<cmd>AutolistNewBulletBefore<cr>", "Autolist new bullet before")
          map("n", "<CR>", "<cmd>AutolistToggleCheckbox<cr><CR>", "Toggle checkbox")
          map("n", "<C-r>", "<cmd>AutolistRecalculate<cr>", "Recalculate list")
          map("n", "<leader>cn", require("autolist").cycle_next_dr, "Cycle list marker", { expr = true })
          map("n", "<leader>cp", require("autolist").cycle_prev_dr, "Cycle list marker back", { expr = true })
        end,
      })

      local current_ft = vim.bo.filetype
      if vim.tbl_contains(markdown_filetypes, current_ft) then
        vim.api.nvim_exec_autocmds("FileType", { buffer = 0, modeline = false })
      end
    end,
  },
  {
    "MeanderingProgrammer/render-markdown.nvim",
    ft = render_markdown_filetypes,
    opts = {
      enabled = true,
      file_types = render_markdown_filetypes,
      injections = {
        gitcommit = {
          enabled = true,
          query = [[
            ((subject) @injection.content
              (#set! injection.include-children)
              (#set! injection.language "markdown_inline"))
            ((message_line) @injection.content
              (#not-match? @injection.content "^\\s*//")
              (#set! injection.include-children)
              (#set! injection.language "markdown_inline"))
          ]],
        },
      },
      anti_conceal = {
        enabled = true,
        above = 0,
        below = 0,
        ignore = {
          table_border = true,
        },
      },
      code = {
        conceal_delimiters = true,
        inline_pad = 1,
        width = "full",
        border = "thick",
        position = "left",
        highlight_language = "Comment",
        highlight_info = "Comment",
      },
      heading = {
        position = "overlay",
        width = heading_widths,
        -- icons = { "󰉫 ", "󰉬 ", "󰉭 ", "󰉮 ", "󰉯 ", "󰉰 " },
        -- icons = { " ", "󰉬 ", "󰉭 ", "󰉮 ", "󰉯 ", "󰉰 " },
        icons = { " ", "󰉬 ", "󰉭 ", "󰉮 ", "󰉯 ", "󰉰 " },
        backgrounds = heading_backgrounds,
      },
      indent = {
        enabled = false,
      },
      paragraph = {
        left_margin = 0,
        indent = 0,
      },
      pipe_table = {
        cell = "raw",
      },
      quote = {
        repeat_linebreak = true,
      },
      win_options = {
        showbreak = {
          default = vim.o.showbreak,
          rendered = "  ",
        },
        breakindent = {
          default = vim.o.breakindent,
          rendered = true,
        },
        breakindentopt = {
          default = vim.o.breakindentopt,
          rendered = "",
        },
      },
    },
    config = function(_, opts)
      require("render-markdown").setup(opts)
      set_markdown_heading_highlights()

      vim.api.nvim_create_autocmd("ColorScheme", {
        group = vim.api.nvim_create_augroup("user_render_markdown_highlights", { clear = true }),
        callback = set_markdown_heading_highlights,
      })

      vim.api.nvim_create_user_command("MarkdownModeRenderMarkdown", use_render_markdown, {
        desc = "Use render-markdown.nvim for the current buffer",
      })

      vim.keymap.set("n", "<leader>um", use_render_markdown, { desc = "Markdown mode: render-markdown.nvim" })
    end,
  },
  {
    "mfussenegger/nvim-lint",
    optional = true,
    opts = function(_, opts)
      opts.linters = opts.linters or {}
      opts.linters["markdownlint-cli2"] = opts.linters["markdownlint-cli2"] or {}
      opts.linters["markdownlint-cli2"].args = {
        "--config",
        markdownlint_config,
        "-",
      }
    end,
  },
  {
    "stevearc/conform.nvim",
    optional = true,
    opts = function(_, opts)
      opts.formatters = opts.formatters or {}
      opts.formatters["markdownlint-cli2"] = opts.formatters["markdownlint-cli2"] or {}
      opts.formatters["markdownlint-cli2"].args = {
        "--config",
        markdownlint_config,
        "--fix",
        "$FILENAME",
      }
    end,
  },
}
