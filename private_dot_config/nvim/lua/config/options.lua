-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

vim.g.lazyvim_picker = "snacks"
vim.g.editorconfig = false

vim.opt.spelllang = { "en", "cjk" }
vim.opt.breakindent = true
vim.opt.tabstop = 8
vim.opt.softtabstop = -1

-- nvim-ufo owns folds. Keeping this non-expr also prevents LazyVim's
-- Tree-sitter and LSP integrations from installing competing foldexprs.
vim.opt.foldmethod = "manual"
vim.opt.foldlevel = 99
vim.opt.foldlevelstart = 99
vim.opt.foldenable = true
