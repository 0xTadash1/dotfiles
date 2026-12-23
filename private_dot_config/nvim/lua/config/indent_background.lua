local M = {}

local HIGHLIGHT = "UserIndentBackgroundOdd"
local DARKEN_RATIO = 0.12
local namespace = vim.api.nvim_create_namespace("user_indent_background")
local colors_available = false
local window_options = {}

local function blend(from, to, ratio)
  local function channel(color, divisor)
    return math.floor(color / divisor) % 256
  end

  local red = channel(from, 0x10000) * (1 - ratio) + channel(to, 0x10000) * ratio
  local green = channel(from, 0x100) * (1 - ratio) + channel(to, 0x100) * ratio
  local blue = channel(from, 1) * (1 - ratio) + channel(to, 1) * ratio

  return math.floor(red + 0.5) * 0x10000 + math.floor(green + 0.5) * 0x100 + math.floor(blue + 0.5)
end

local function set_highlights()
  local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
  if not normal.bg then
    colors_available = false
    return
  end

  vim.api.nvim_set_hl(0, HIGHLIGHT, {
    bg = blend(normal.bg, 0x000000, DARKEN_RATIO),
  })
  colors_available = true
end

local function calculate_highlight_ranges(line, shiftwidth, tabstop)
  if shiftwidth <= 0 or tabstop <= 0 then
    return {}
  end

  local ranges = {}
  local display_col = 0
  local indent_end = 0
  local range_level
  local range_start

  for byte = 1, #line do
    local character = line:byte(byte)
    if character ~= 0x20 and character ~= 0x09 then
      break
    end

    local level = math.floor(display_col / shiftwidth) + 1
    if level ~= range_level then
      if range_level and range_level % 2 == 1 then
        ranges[#ranges + 1] = { start_col = range_start, end_col = byte - 1 }
      end
      range_level = level
      range_start = byte - 1
    end

    if character == 0x09 then
      display_col = display_col + tabstop - (display_col % tabstop)
    else
      display_col = display_col + 1
    end
    indent_end = byte
  end

  if range_level and range_level % 2 == 1 then
    ranges[#ranges + 1] = { start_col = range_start, end_col = indent_end }
  end

  return ranges
end

local function enabled(buf)
  return colors_available and vim.bo[buf].buftype == "" and vim.b[buf].indent_background ~= false
end

local function get_window_options(win, buf)
  local tabstop = vim.bo[buf].tabstop
  local shiftwidth = vim.bo[buf].shiftwidth
  local cursorlineopt = vim.wo[win].cursorlineopt
  local has_cursorline = vim.wo[win].cursorline
    and (cursorlineopt == "both" or cursorlineopt:find("line", 1, true))

  return {
    tabstop = tabstop,
    shiftwidth = shiftwidth == 0 and tabstop or shiftwidth,
    cursor_row = has_cursorline and vim.api.nvim_win_get_cursor(win)[1] - 1 or nil,
  }
end

local function on_win(_, win, buf)
  if not enabled(buf) then
    window_options[win] = nil
    return false
  end

  window_options[win] = get_window_options(win, buf)
  return true
end

local function set_indent_marks(buf, row, line, options)
  for _, range in ipairs(calculate_highlight_ranges(line, options.shiftwidth, options.tabstop)) do
    vim.api.nvim_buf_set_extmark(buf, namespace, row, range.start_col, {
      end_row = row,
      end_col = range.end_col,
      hl_group = HIGHLIGHT,
      ephemeral = true,
      priority = 1,
    })
  end
end

local function on_range(_, win, buf, begin_row, _, end_row, end_col)
  local options = window_options[win]
  if not options then
    return false
  end

  local last_row = end_row + (end_col > 0 and 1 or 0)
  local lines = vim.api.nvim_buf_get_lines(buf, begin_row, last_row, false)
  for index, line in ipairs(lines) do
    local row = begin_row + index - 1
    if row ~= options.cursor_row then
      set_indent_marks(buf, row, line, options)
    end
  end
  return last_row, 0
end

local function on_start()
  window_options = {}
end

function M.setup()
  set_highlights()

  vim.api.nvim_create_autocmd("ColorScheme", {
    group = vim.api.nvim_create_augroup("user_indent_background", { clear = true }),
    callback = set_highlights,
  })

  vim.api.nvim_set_decoration_provider(namespace, {
    on_start = on_start,
    on_win = on_win,
    on_range = on_range,
  })
end

return M
