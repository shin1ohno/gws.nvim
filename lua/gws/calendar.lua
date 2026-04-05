-- Google Calendar operations
local M = {}

local cli = require("gws.cli")
local config = require("gws.config")

--- Get calendar agenda
---@param opts? { view?: string, calendar_id?: string }
---@param callback fun(result: { ok: boolean, events: table[]|nil, error: table|nil })
function M.agenda(opts, callback)
  opts = opts or {}
  local cfg = config.get()

  local args = { "calendar", "+agenda" }

  local view = opts.view or cfg.calendar.default_view
  if view == "today" then
    table.insert(args, "--today")
  elseif view == "week" then
    table.insert(args, "--week")
  elseif tonumber(view) then
    table.insert(args, "--days")
    table.insert(args, tostring(view))
  end

  local cal_id = opts.calendar_id or cfg.calendar.calendar_id
  if cal_id then
    table.insert(args, "--calendar")
    table.insert(args, cal_id)
  end

  if cfg.calendar.timezone then
    table.insert(args, "--timezone")
    table.insert(args, cfg.calendar.timezone)
  end

  cli.run(args, {}, function(result)
    if not result.ok then
      callback({ ok = false, events = nil, error = result.error })
      return
    end

    -- gws calendar +agenda returns events directly or in items array
    local events = result.data
    if type(events) == "table" and events.items then
      events = events.items
    end
    if type(events) ~= "table" then
      events = {}
    end

    callback({ ok = true, events = events, error = nil })
  end)
end

--- Insert a new calendar event
---@param event_data { summary: string, start_time: string, end_time: string, location?: string, attendees?: string[] }
---@param callback fun(result: { ok: boolean, data: table|nil, error: table|nil })
function M.insert(event_data, callback)
  local args = {
    "calendar", "+insert",
    "--summary", event_data.summary,
    "--start", event_data.start_time,
    "--end", event_data.end_time,
  }

  if event_data.location then
    table.insert(args, "--location")
    table.insert(args, event_data.location)
  end

  if event_data.attendees then
    for _, email in ipairs(event_data.attendees) do
      table.insert(args, "--attendee")
      table.insert(args, email)
    end
  end

  cli.run(args, {}, callback)
end

--- Get a specific event's details
---@param event_id string
---@param calendar_id? string
---@param callback fun(result: { ok: boolean, data: table|nil, error: table|nil })
function M.get(event_id, calendar_id, callback)
  calendar_id = calendar_id or "primary"
  local params = vim.json.encode({ calendarId = calendar_id, eventId = event_id })
  cli.run({ "calendar", "events", "get", "--params", params }, {}, callback)
end

return M
