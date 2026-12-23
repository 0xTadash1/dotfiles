local M = {}

local HIGHLIGHT = "LineNr"
local GLYPH = "╱"
local base_renderer
local right_padding

local function continuation(width, padding)
  local padding_width = math.min(padding, width)
  local indicator_width = width - padding_width
  return "%#" .. HIGHLIGHT .. "#" .. GLYPH:rep(indicator_width) .. string.rep(" ", padding_width) .. "%*"
end

function M.render()
  if vim.v.virtnum <= 0 then
    return base_renderer()
  end

  local win = vim.g.statusline_winid
  local wininfo = vim.fn.getwininfo(win)[1]
  return continuation(wininfo.textoff, right_padding)
end

function M.setup(opts)
  assert(type(opts.renderer) == "function", "wrap indicator requires a base statuscolumn renderer")
  base_renderer = opts.renderer
  right_padding = opts.right_padding or 0
  vim.opt.statuscolumn = "%!v:lua.require'config.wrap_indicator'.render()"
end

return M
