local M = {}

local MAX_NONBLANK_LINES = 3
local DEFAULT_MAX_DISPLAY_WIDTH = 120
local SHORT_KIND = "short"

local COMMENT_POSITIONS = {
  leading = true,
  inline = true,
  trailing = true,
}

local DIAGNOSTIC_HIGHLIGHTS = {
  [vim.diagnostic.severity.ERROR] = "DiagnosticUnderlineError",
  [vim.diagnostic.severity.WARN] = "DiagnosticUnderlineWarn",
  [vim.diagnostic.severity.INFO] = "DiagnosticUnderlineInfo",
  [vim.diagnostic.severity.HINT] = "DiagnosticUnderlineHint",
}

local fold_backgrounds = {}
local default_settings = {
  max_display_width = DEFAULT_MAX_DISPLAY_WIDTH,
  kept_comments = {},
}
local filetype_settings = {}
local comment_ranges_by_line

local function comment_position_set(values)
  if not vim.islist(values) then
    error("keep_comments must be a list")
  end

  local result = {}
  for _, value in ipairs(values) do
    if not COMMENT_POSITIONS[value] then
      error(("invalid keep_comments value: %s"):format(vim.inspect(value)))
    end
    result[value] = true
  end
  return result
end

local function resolved_settings(opts, fallback)
  local max_display_width = opts.max_display_width == nil and fallback.max_display_width or opts.max_display_width
  if type(max_display_width) ~= "number" or max_display_width < 1 or max_display_width % 1 ~= 0 then
    error("max_display_width must be a positive integer")
  end

  return {
    max_display_width = max_display_width,
    kept_comments = opts.keep_comments == nil and fallback.kept_comments or comment_position_set(opts.keep_comments),
  }
end

local function configure(opts)
  local fallback = {
    max_display_width = DEFAULT_MAX_DISPLAY_WIDTH,
    kept_comments = {},
  }
  default_settings = resolved_settings(opts, fallback)
  filetype_settings = {}

  local overrides = opts.filetype_overrides or {}
  if type(overrides) ~= "table" then
    error("filetype_overrides must be a table")
  end
  for filetype, override in pairs(overrides) do
    if type(filetype) ~= "string" or type(override) ~= "table" then
      error("filetype_overrides must map filetype names to tables")
    end
    filetype_settings[filetype] = resolved_settings(override, default_settings)
  end
end

local function settings_for_buffer(bufnr)
  return filetype_settings[vim.bo[bufnr].filetype] or default_settings
end

local function without_comments(line, comments)
  if not comments or #comments == 0 then
    return line
  end

  local parts = {}
  local source_col = 0
  for _, comment in ipairs(comments) do
    parts[#parts + 1] = line:sub(source_col + 1, comment.first)
    parts[#parts + 1] = " "
    source_col = math.max(source_col, comment.last)
  end
  parts[#parts + 1] = line:sub(source_col + 1)
  return table.concat(parts)
end

local function compact_lines(lines, comments_by_line, first_row)
  local parts = {}

  for index, line in ipairs(lines) do
    line = without_comments(line, comments_by_line[first_row + index - 1])
    local part = index == 1 and line:gsub("%s+$", "") or vim.trim(line)
    if part:find("%S") then
      parts[#parts + 1] = part
    end
  end

  return parts
end

local function is_short_range(bufnr, range, comments_by_line)
  if range.endLine <= range.startLine then
    return false
  end

  local lines = vim.api.nvim_buf_get_lines(bufnr, range.startLine, range.endLine + 1, false)
  local parts = compact_lines(lines, comments_by_line, range.startLine)
  local settings = settings_for_buffer(bufnr)

  return #parts <= MAX_NONBLANK_LINES and vim.fn.strdisplaywidth(table.concat(parts, " ")) <= settings.max_display_width
end

local function short_fold_provider(bufnr)
  local ranges = require("ufo").getFolds(bufnr, "treesitter")
  if not ranges then
    return ranges
  end

  local comments_by_line = comment_ranges_by_line(bufnr, 0, vim.api.nvim_buf_line_count(bufnr) - 1)
  return vim.tbl_map(function(range)
    return vim.tbl_extend(
      "force",
      {},
      range,
      is_short_range(bufnr, range, comments_by_line) and { kind = SHORT_KIND } or {}
    )
  end, ranges)
end

local function add_highlight(highlight, extra)
  if not highlight then
    return extra
  end
  if type(highlight) ~= "table" then
    return { highlight, extra }
  end

  local result = vim.list_extend({}, highlight)
  result[#result + 1] = extra
  return result
end

local function is_inlay_highlight(highlight)
  if type(highlight) == "string" then
    return highlight:find("InlayHint", 1, true) ~= nil
  end
  if type(highlight) == "table" then
    return vim.iter(highlight):any(is_inlay_highlight)
  end
  return false
end

local function align_chunks(chunks, source)
  local segments = {}
  local source_col = 0
  local aligned = true

  for _, chunk in ipairs(chunks) do
    local text = chunk[1]
    local start_col

    if text ~= "" and aligned and not is_inlay_highlight(chunk[2]) then
      if source:sub(source_col + 1, source_col + #text) == text then
        start_col = source_col
      else
        aligned = false
      end
    end

    local segment = { text = text, highlight = chunk[2] }
    if start_col then
      segment.source_start = start_col
      segment.source_end = start_col + #text
      source_col = segment.source_end
    end
    segments[#segments + 1] = segment
  end

  return segments
end

local function diagnostic_ranges(diagnostics, row, line_length)
  local ranges = {}

  for _, diagnostic in ipairs(diagnostics) do
    local end_row = diagnostic.end_lnum or diagnostic.lnum
    if diagnostic.lnum <= row and row <= end_row then
      local start_col = row == diagnostic.lnum and diagnostic.col or 0
      local end_col = line_length
      if row == end_row then
        end_col = diagnostic.end_col or math.min(start_col + 1, line_length)
      end
      start_col = math.max(0, math.min(start_col, line_length))
      end_col = math.max(start_col, math.min(end_col, line_length))

      if start_col < end_col then
        ranges[#ranges + 1] = {
          first = start_col,
          last = end_col,
          severity = diagnostic.severity or vim.diagnostic.severity.ERROR,
        }
      end
    end
  end

  return ranges
end

local function diagnostic_at(ranges, first, last)
  local severity
  for _, range in ipairs(ranges) do
    if first < range.last and range.first < last then
      severity = severity and math.min(severity, range.severity) or range.severity
    end
  end
  return severity
end

local function add_diagnostics(segments, diagnostics, row, line_length)
  local ranges = diagnostic_ranges(diagnostics, row, line_length)
  if #ranges == 0 then
    return segments
  end

  local result = {}
  for _, segment in ipairs(segments) do
    if not segment.source_start or segment.source_start == segment.source_end then
      result[#result + 1] = segment
    else
      local boundaries = { segment.source_start, segment.source_end }
      for _, range in ipairs(ranges) do
        local first = math.max(segment.source_start, range.first)
        local last = math.min(segment.source_end, range.last)
        if first < last then
          boundaries[#boundaries + 1] = first
          boundaries[#boundaries + 1] = last
        end
      end
      table.sort(boundaries)

      for index = 1, #boundaries - 1 do
        local first, last = boundaries[index], boundaries[index + 1]
        if first < last then
          local severity = diagnostic_at(ranges, first, last)
          result[#result + 1] = {
            text = segment.text:sub(first - segment.source_start + 1, last - segment.source_start),
            highlight = severity and add_highlight(segment.highlight, DIAGNOSTIC_HIGHLIGHTS[severity])
              or segment.highlight,
            source_start = first,
            source_end = last,
          }
        end
      end
    end
  end

  return result
end

local function classify_comment(bufnr, start_row, start_col, end_row, end_col)
  if end_col == 0 and end_row > start_row then
    end_row = end_row - 1
    end_col = #(vim.api.nvim_buf_get_lines(bufnr, end_row, end_row + 1, false)[1] or "")
  end

  local first_line = vim.api.nvim_buf_get_lines(bufnr, start_row, start_row + 1, false)[1] or ""
  local last_line = start_row == end_row and first_line
    or vim.api.nvim_buf_get_lines(bufnr, end_row, end_row + 1, false)[1]
    or ""
  local has_code_before = first_line:sub(1, start_col):find("%S") ~= nil
  local has_code_after = last_line:sub(end_col + 1):find("%S") ~= nil

  if has_code_before and has_code_after then
    return "inline", false
  end
  -- A comment that ended its source line must remain last after lines are compacted.
  return has_code_before and "trailing" or "leading", not has_code_after
end

comment_ranges_by_line = function(bufnr, first_row, last_row)
  local by_line = {}
  local seen = {}
  local ok, parser = pcall(vim.treesitter.get_parser, bufnr)
  if not ok then
    return by_line
  end

  ok = pcall(function()
    parser:for_each_tree(function(tree, language_tree)
      local query = vim.treesitter.query.get(language_tree:lang(), "highlights")
      if not query then
        return
      end

      for capture_id, node in query:iter_captures(tree:root(), bufnr, first_row, last_row + 1) do
        local capture = query.captures[capture_id]
        if capture == "comment" or vim.startswith(capture, "comment.") then
          local start_row, start_col, end_row, end_col = node:range()
          local key = table.concat({ start_row, start_col, end_row, end_col }, ":")

          if not seen[key] then
            seen[key] = true
            local position, relocate = classify_comment(bufnr, start_row, start_col, end_row, end_col)
            local final_row = end_col == 0 and end_row - 1 or end_row

            for row = math.max(start_row, first_row), math.min(final_row, last_row) do
              local line = vim.api.nvim_buf_get_lines(bufnr, row, row + 1, false)[1] or ""
              by_line[row] = by_line[row] or {}
              by_line[row][#by_line[row] + 1] = {
                first = row == start_row and start_col or 0,
                last = row == end_row and end_col or #line,
                position = position,
                relocate = relocate,
              }
            end
          end
        end
      end
    end)
  end)

  for _, ranges in pairs(by_line) do
    table.sort(ranges, function(left, right)
      return left.first < right.first
    end)
  end
  return ok and by_line or {}
end

local function comment_at(ranges, first, last)
  for _, range in ipairs(ranges) do
    if first < range.last and range.first < last then
      return range
    end
  end
end

local trim_segments

local function apply_comment_policy(segments, comments, kept_comments)
  if not comments or #comments == 0 then
    return segments, {}
  end

  local visible = {}
  local relocated = {}
  local omitted_inline = false

  local function append_visible(part)
    if omitted_inline then
      local whitespace = part.text:match("^%s*")
      if #whitespace == #part.text then
        return
      end

      part.text = part.text:sub(#whitespace + 1)
      part.source_start = part.source_start and part.source_start + #whitespace
      if #visible > 0 then
        visible[#visible + 1] = { text = " ", highlight = "UfoFoldedFg" }
      end
      omitted_inline = false
    end
    visible[#visible + 1] = part
  end

  for _, segment in ipairs(segments) do
    if not segment.source_start or segment.source_start == segment.source_end then
      append_visible(segment)
    else
      local boundaries = { segment.source_start, segment.source_end }
      for _, comment in ipairs(comments) do
        local first = math.max(segment.source_start, comment.first)
        local last = math.min(segment.source_end, comment.last)
        if first < last then
          boundaries[#boundaries + 1] = first
          boundaries[#boundaries + 1] = last
        end
      end
      table.sort(boundaries)

      for index = 1, #boundaries - 1 do
        local first, last = boundaries[index], boundaries[index + 1]
        if first < last then
          local comment = comment_at(comments, first, last)
          local position = comment and comment.position
          local part = {
            text = segment.text:sub(first - segment.source_start + 1, last - segment.source_start),
            highlight = segment.highlight,
            source_start = first,
            source_end = last,
          }

          if not position then
            append_visible(part)
          elseif kept_comments[position] then
            if comment.relocate then
              relocated[#relocated + 1] = part
            else
              append_visible(part)
            end
          elseif position == "inline" then
            trim_segments(visible, false)
            omitted_inline = true
          end
        end
      end
    end
  end

  return visible, relocated
end

trim_segments = function(segments, left)
  while #segments > 0 do
    local index = left and 1 or #segments
    local segment = segments[index]
    local whitespace = segment.text:match(left and "^%s*" or "%s*$")

    if segment.text == "" or #whitespace == #segment.text then
      table.remove(segments, index)
    elseif whitespace == "" then
      return
    elseif left then
      segment.text = segment.text:sub(#whitespace + 1)
      if segment.source_start then
        segment.source_start = segment.source_start + #whitespace
      end
      return
    else
      segment.text = segment.text:sub(1, #segment.text - #whitespace)
      if segment.source_end then
        segment.source_end = segment.source_end - #whitespace
      end
      return
    end
  end
end

local function truncate_segments(segments, width, truncate)
  local result = {}
  local used = 0

  for _, segment in ipairs(segments) do
    local chunk_width = vim.fn.strdisplaywidth(segment.text)
    if used + chunk_width <= width then
      result[#result + 1] = { segment.text, segment.highlight }
      used = used + chunk_width
    else
      local text = truncate(segment.text, math.max(width - used, 0))
      if text ~= "" then
        result[#result + 1] = { text, segment.highlight }
      end
      break
    end
  end

  return result
end

local function segments_for_line(bufnr, line_number, chunks, diagnostics)
  local source = vim.api.nvim_buf_get_lines(bufnr, line_number - 1, line_number, false)[1] or ""
  local segments = align_chunks(chunks, source)
  return add_diagnostics(segments, diagnostics, line_number - 1, #source)
end

local function default_fold_text(first_line_chunks, lnum, end_lnum, width, truncate, context, diagnostics)
  local segments = segments_for_line(context.bufnr, lnum, first_line_chunks, diagnostics)

  local suffix = (" ⋯ %d lines "):format(end_lnum - lnum + 1)
  suffix = truncate(suffix, width)
  local target_width = math.max(width - vim.fn.strdisplaywidth(suffix), 0)
  local result = truncate_segments(segments, target_width, truncate)
  result[#result + 1] = { suffix, "UfoFoldedEllipsis" }
  return result
end

local function fold_virt_text_handler(first_line_chunks, lnum, end_lnum, width, truncate, context)
  local diagnostics = vim.diagnostic.get(context.bufnr)
  local comments_by_line = comment_ranges_by_line(context.bufnr, lnum - 1, end_lnum - 1)
  if not is_short_range(context.bufnr, { startLine = lnum - 1, endLine = end_lnum - 1 }, comments_by_line) then
    return default_fold_text(first_line_chunks, lnum, end_lnum, width, truncate, context, diagnostics)
  end

  local compacted = {}
  local relocated_comments = {}
  local settings = settings_for_buffer(context.bufnr)

  for line_number = lnum, end_lnum do
    local chunks = line_number == lnum and first_line_chunks or context.get_fold_virt_text(line_number)
    local segments = segments_for_line(context.bufnr, line_number, chunks, diagnostics)
    local relocated
    segments, relocated = apply_comment_policy(segments, comments_by_line[line_number - 1], settings.kept_comments)
    trim_segments(segments, false)
    if line_number ~= lnum then
      trim_segments(segments, true)
    end

    if #segments > 0 then
      if #compacted > 0 then
        compacted[#compacted + 1] = { text = " ", highlight = "UfoFoldedFg" }
      end
      vim.list_extend(compacted, segments)
    end

    trim_segments(relocated, true)
    trim_segments(relocated, false)
    if #relocated > 0 then
      if #relocated_comments > 0 then
        relocated_comments[#relocated_comments + 1] = { text = " ", highlight = "UfoFoldedFg" }
      end
      vim.list_extend(relocated_comments, relocated)
    end
  end

  if #relocated_comments > 0 then
    if #compacted > 0 then
      compacted[#compacted + 1] = { text = " ", highlight = "UfoFoldedFg" }
    end
    vim.list_extend(compacted, relocated_comments)
  end

  return truncate_segments(compacted, width, truncate)
end

local function remap_highlight(value, source, target)
  local entries = {}
  local previous = false

  for entry in value:gmatch("[^,]+") do
    local name, mapped = entry:match("^([^:]+):(.+)$")
    if name == source then
      previous = mapped
    else
      entries[#entries + 1] = entry
    end
  end
  if target then
    entries[#entries + 1] = source .. ":" .. target
  end

  return table.concat(entries, ","), previous
end

local function use_normal_fold_background(winid, enabled)
  if not vim.api.nvim_win_is_valid(winid) then
    return
  end

  local value = vim.api.nvim_get_option_value("winhighlight", { win = winid })
  if enabled and fold_backgrounds[winid] == nil then
    local updated, previous = remap_highlight(value, "Folded", "Normal")
    fold_backgrounds[winid] = previous
    vim.api.nvim_set_option_value("winhighlight", updated, { win = winid })
  elseif not enabled and fold_backgrounds[winid] ~= nil then
    local updated, current = remap_highlight(value, "Folded")
    if current == "Normal" then
      updated = remap_highlight(updated, "Folded", fold_backgrounds[winid])
      vim.api.nvim_set_option_value("winhighlight", updated, { win = winid })
    end
    fold_backgrounds[winid] = nil
  end
end

local function update_fold_background(winid)
  local bufnr = vim.api.nvim_win_get_buf(winid)
  local enabled = vim.bo[bufnr].buftype == "" and not vim.wo[winid].diff and vim.wo[winid].foldmethod ~= "marker"
  use_normal_fold_background(winid, enabled)
end

local function setup_fold_background()
  local group = vim.api.nvim_create_augroup("short_fold_background", { clear = true })
  vim.api.nvim_create_autocmd({ "BufEnter", "BufWinEnter", "WinEnter" }, {
    group = group,
    callback = function()
      update_fold_background(vim.api.nvim_get_current_win())
    end,
  })
  vim.api.nvim_create_autocmd("OptionSet", {
    group = group,
    pattern = { "buftype", "diff", "foldmethod" },
    callback = function()
      update_fold_background(vim.api.nvim_get_current_win())
    end,
  })
  vim.api.nvim_create_autocmd("WinClosed", {
    group = group,
    callback = function(event)
      fold_backgrounds[tonumber(event.match)] = nil
    end,
  })

  for _, winid in ipairs(vim.api.nvim_list_wins()) do
    update_fold_background(winid)
  end
end

function M.setup(opts)
  opts = opts or {}
  configure(opts)

  local ufo = require("ufo")
  ufo.setup({
    open_fold_hl_timeout = 0,
    provider_selector = function(_, _, buftype)
      if buftype ~= "" then
        return ""
      end
      return { short_fold_provider, "indent" }
    end,
    close_fold_kinds_for_ft = { default = { SHORT_KIND } },
    close_fold_current_line_for_ft = { default = true },
    enable_get_fold_virt_text = true,
    fold_virt_text_handler = fold_virt_text_handler,
  })

  vim.keymap.set("n", "zR", ufo.openAllFolds, { desc = "Open all folds" })
  vim.keymap.set("n", "zM", ufo.closeAllFolds, { desc = "Close all folds" })
  vim.keymap.set("n", "zr", ufo.openFoldsExceptKinds, { desc = "Open folds except configured kinds" })
  vim.keymap.set("n", "zm", ufo.closeFoldsWith, { desc = "Close folds to level" })

  setup_fold_background()
end

return M
