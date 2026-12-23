-- bootstrap lazy.nvim, LazyVim and your plugins
require("config.lazy")
require("config.indent_background").setup()
require("config.wrap_indicator").setup({
  renderer = LazyVim.statuscolumn,
  right_padding = 2,
})
