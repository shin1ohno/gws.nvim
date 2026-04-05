-- Entry makers for telescope pickers
local M = {}

local MIME_ICONS = {
  ["application/vnd.google-apps.folder"] = " ",
  ["application/vnd.google-apps.document"] = " ",
  ["application/vnd.google-apps.spreadsheet"] = " ",
  ["application/vnd.google-apps.presentation"] = " ",
  ["application/vnd.google-apps.form"] = " ",
  ["application/pdf"] = " ",
  ["image/"] = " ",
  ["video/"] = " ",
  ["audio/"] = " ",
}

--- Get icon for a MIME type
---@param mime_type string
---@return string
local function get_icon(mime_type)
  -- Exact match first
  if MIME_ICONS[mime_type] then
    return MIME_ICONS[mime_type]
  end
  -- Prefix match
  for prefix, icon in pairs(MIME_ICONS) do
    if mime_type:find(prefix, 1, true) == 1 then
      return icon
    end
  end
  return " "
end

--- Format modified time for display
---@param modified_time string|nil ISO 8601 timestamp
---@return string
local function format_time(modified_time)
  if not modified_time then
    return ""
  end
  -- Extract date part from ISO 8601
  return modified_time:match("^(%d%d%d%d%-%d%d%-%d%d)") or ""
end

--- Create entry maker for Drive files
---@return fun(file: table): table
function M.drive_entry()
  return function(file)
    local icon = get_icon(file.mimeType or "")
    local time = format_time(file.modifiedTime)
    local display = ("%s%s  %s"):format(icon, file.name or "untitled", time)

    return {
      value = file,
      display = display,
      ordinal = file.name or "",
    }
  end
end

--- Create entry maker for calendar events
---@return fun(event: table): table
function M.calendar_entry()
  return function(event)
    local start_time = ""
    if event.start then
      if event.start.dateTime then
        start_time = event.start.dateTime:match("T(%d%d:%d%d)") or ""
      elseif event.start.date then
        start_time = "all-day"
      end
    end

    local end_time = ""
    if event["end"] then
      if event["end"].dateTime then
        end_time = event["end"].dateTime:match("T(%d%d:%d%d)") or ""
      end
    end

    local time_display = start_time
    if end_time ~= "" then
      time_display = start_time .. "-" .. end_time
    end

    local summary = event.summary or "(no title)"
    local display = ("%s  %s"):format(time_display, summary)

    return {
      value = event,
      display = display,
      ordinal = summary,
    }
  end
end

return M
