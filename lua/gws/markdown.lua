-- Markdown to Google Docs batchUpdate request converter
-- Parses markdown and generates insertText + formatting requests
local M = {}

---@class MarkdownParseResult
---@field text string Plain text content (markdown markers stripped)
---@field formats FormatEntry[] Formatting entries with character indices
---@field bullets BulletEntry[] Bullet/list entries

---@class FormatEntry
---@field start_index number
---@field end_index number
---@field type string "bold"|"italic"|"code"|"link"|"heading"
---@field level? number Heading level (1-6)
---@field url? string Link URL

---@class BulletEntry
---@field start_index number
---@field end_index number
---@field type string "unordered"|"ordered"

--- Parse inline formatting from a line, returning stripped text and format entries
---@param line string
---@param base_index number Starting index in the document
---@return string stripped_text
---@return FormatEntry[] formats
local function parse_inline(line, base_index)
  local formats = {}
  local result = ""
  local i = 1
  local len = #line

  while i <= len do
    local ch = line:sub(i, i)

    -- Bold+Italic: ***text***
    if line:sub(i, i + 2) == "***" then
      local close = line:find("%*%*%*", i + 3, true)
      if close then
        local inner = line:sub(i + 3, close - 1)
        local start_pos = base_index + #result
        result = result .. inner
        table.insert(formats, { start_index = start_pos, end_index = start_pos + #inner, type = "bold" })
        table.insert(formats, { start_index = start_pos, end_index = start_pos + #inner, type = "italic" })
        i = close + 3
        goto continue
      end
    end

    -- Bold: **text**
    if line:sub(i, i + 1) == "**" then
      local close = line:find("%*%*", i + 2, true)
      if close then
        local inner = line:sub(i + 2, close - 1)
        local start_pos = base_index + #result
        result = result .. inner
        table.insert(formats, { start_index = start_pos, end_index = start_pos + #inner, type = "bold" })
        i = close + 2
        goto continue
      end
    end

    -- Italic: *text* (but not **)
    if ch == "*" and line:sub(i + 1, i + 1) ~= "*" then
      local close = line:find("%*", i + 1, true)
      if close and line:sub(close + 1, close + 1) ~= "*" then
        local inner = line:sub(i + 1, close - 1)
        local start_pos = base_index + #result
        result = result .. inner
        table.insert(formats, { start_index = start_pos, end_index = start_pos + #inner, type = "italic" })
        i = close + 1
        goto continue
      end
    end

    -- Link: [text](url)
    if ch == "[" then
      local bracket_close = line:find("]", i + 1, true)
      if bracket_close and line:sub(bracket_close + 1, bracket_close + 1) == "(" then
        local paren_close = line:find(")", bracket_close + 2, true)
        if paren_close then
          local text = line:sub(i + 1, bracket_close - 1)
          local url = line:sub(bracket_close + 2, paren_close - 1)
          local start_pos = base_index + #result
          result = result .. text
          table.insert(formats, { start_index = start_pos, end_index = start_pos + #text, type = "link", url = url })
          i = paren_close + 1
          goto continue
        end
      end
    end

    -- Inline code: `text`
    if ch == "`" and line:sub(i + 1, i + 1) ~= "`" then
      local close = line:find("`", i + 1, true)
      if close then
        local inner = line:sub(i + 1, close - 1)
        local start_pos = base_index + #result
        result = result .. inner
        table.insert(formats, { start_index = start_pos, end_index = start_pos + #inner, type = "code" })
        i = close + 1
        goto continue
      end
    end

    result = result .. ch
    i = i + 1
    ::continue::
  end

  return result, formats
end

--- Parse markdown content into plain text + formatting requests
---@param markdown string
---@return MarkdownParseResult
function M.parse(markdown)
  local lines = vim.split(markdown, "\n")
  local text_parts = {}
  local formats = {}
  local bullets = {}
  local current_index = 1 -- Google Docs body starts at index 1
  local in_code_block = false

  for _, line in ipairs(lines) do
    -- Code block toggle
    if line:match("^```") then
      in_code_block = not in_code_block
      -- Skip the fence line itself but add a newline
      table.insert(text_parts, "\n")
      current_index = current_index + 1
      goto next_line
    end

    -- Inside code block: insert as-is with code formatting
    if in_code_block then
      local start_pos = current_index
      table.insert(text_parts, line .. "\n")
      current_index = current_index + #line + 1
      if #line > 0 then
        table.insert(formats, { start_index = start_pos, end_index = start_pos + #line, type = "code" })
      end
      goto next_line
    end

    -- Heading: # through ######
    local heading_markers, heading_text = line:match("^(#+)%s+(.*)")
    if heading_markers then
      local level = math.min(#heading_markers, 6)
      local stripped, inline_formats = parse_inline(heading_text, current_index)
      local start_pos = current_index

      table.insert(text_parts, stripped .. "\n")
      current_index = current_index + #stripped + 1

      table.insert(formats, { start_index = start_pos, end_index = start_pos + #stripped + 1, type = "heading", level = level })
      for _, fmt in ipairs(inline_formats) do
        table.insert(formats, fmt)
      end
      goto next_line
    end

    -- Horizontal rule: --- or *** or ___
    if line:match("^%s*[-*_][-*_][-*_]%s*$") then
      local hr = string.rep("─", 20) .. "\n"
      table.insert(text_parts, hr)
      current_index = current_index + #hr
      goto next_line
    end

    -- Unordered list: - item or * item
    local ul_text = line:match("^%s*[-*]%s+(.*)")
    if ul_text then
      local start_pos = current_index
      local stripped, inline_formats = parse_inline(ul_text, current_index)

      table.insert(text_parts, stripped .. "\n")
      current_index = current_index + #stripped + 1

      table.insert(bullets, { start_index = start_pos, end_index = start_pos + #stripped + 1, type = "unordered" })
      for _, fmt in ipairs(inline_formats) do
        table.insert(formats, fmt)
      end
      goto next_line
    end

    -- Ordered list: 1. item
    local ol_text = line:match("^%s*%d+%.%s+(.*)")
    if ol_text then
      local start_pos = current_index
      local stripped, inline_formats = parse_inline(ol_text, current_index)

      table.insert(text_parts, stripped .. "\n")
      current_index = current_index + #stripped + 1

      table.insert(bullets, { start_index = start_pos, end_index = start_pos + #stripped + 1, type = "ordered" })
      for _, fmt in ipairs(inline_formats) do
        table.insert(formats, fmt)
      end
      goto next_line
    end

    -- Regular paragraph line
    local stripped, inline_formats = parse_inline(line, current_index)
    table.insert(text_parts, stripped .. "\n")
    current_index = current_index + #stripped + 1
    for _, fmt in ipairs(inline_formats) do
      table.insert(formats, fmt)
    end

    ::next_line::
  end

  return {
    text = table.concat(text_parts),
    formats = formats,
    bullets = bullets,
  }
end

--- Heading level to Google Docs named style
local HEADING_STYLES = {
  [1] = "HEADING_1",
  [2] = "HEADING_2",
  [3] = "HEADING_3",
  [4] = "HEADING_4",
  [5] = "HEADING_5",
  [6] = "HEADING_6",
}

--- Convert parsed markdown to Google Docs batchUpdate requests
---@param parsed MarkdownParseResult
---@param end_index number Current document end index (for delete range)
---@return table[] requests
function M.to_batch_requests(parsed, end_index)
  local requests = {}

  -- Step 1: Delete existing content
  if end_index > 2 then
    table.insert(requests, {
      deleteContentRange = {
        range = { startIndex = 1, endIndex = end_index - 1, segmentId = "" },
      },
    })
  end

  -- Step 2: Insert plain text
  if parsed.text ~= "" then
    table.insert(requests, {
      insertText = {
        location = { index = 1 },
        text = parsed.text,
      },
    })
  end

  -- Step 3: Apply formatting (process in reverse order to keep indices stable)

  -- Headings
  for i = #parsed.formats, 1, -1 do
    local fmt = parsed.formats[i]
    if fmt.type == "heading" then
      table.insert(requests, {
        updateParagraphStyle = {
          range = { startIndex = fmt.start_index, endIndex = fmt.end_index },
          paragraphStyle = { namedStyleType = HEADING_STYLES[fmt.level] or "HEADING_1" },
          fields = "namedStyleType",
        },
      })
    end
  end

  -- Text styles (bold, italic, code, links)
  for i = #parsed.formats, 1, -1 do
    local fmt = parsed.formats[i]
    if fmt.type == "bold" then
      table.insert(requests, {
        updateTextStyle = {
          range = { startIndex = fmt.start_index, endIndex = fmt.end_index },
          textStyle = { bold = true },
          fields = "bold",
        },
      })
    elseif fmt.type == "italic" then
      table.insert(requests, {
        updateTextStyle = {
          range = { startIndex = fmt.start_index, endIndex = fmt.end_index },
          textStyle = { italic = true },
          fields = "italic",
        },
      })
    elseif fmt.type == "code" then
      table.insert(requests, {
        updateTextStyle = {
          range = { startIndex = fmt.start_index, endIndex = fmt.end_index },
          textStyle = {
            weightedFontFamily = { fontFamily = "Courier New" },
            backgroundColor = {
              color = { rgbColor = { red = 0.95, green = 0.95, blue = 0.95 } },
            },
          },
          fields = "weightedFontFamily,backgroundColor",
        },
      })
    elseif fmt.type == "link" then
      table.insert(requests, {
        updateTextStyle = {
          range = { startIndex = fmt.start_index, endIndex = fmt.end_index },
          textStyle = { link = { url = fmt.url } },
          fields = "link",
        },
      })
    end
  end

  -- Bullets
  for i = #parsed.bullets, 1, -1 do
    local bullet = parsed.bullets[i]
    local preset
    if bullet.type == "ordered" then
      preset = "NUMBERED_DECIMAL_ALPHA_ROMAN"
    else
      preset = "BULLET_DISC_CIRCLE_SQUARE"
    end
    table.insert(requests, {
      createParagraphBullets = {
        range = { startIndex = bullet.start_index, endIndex = bullet.end_index },
        bulletPreset = preset,
      },
    })
  end

  return requests
end

return M
