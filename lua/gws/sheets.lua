-- Google Sheets read/update/append operations
local M = {}

local cli = require("gws.cli")
local buffer = require("gws.buffer")
local config = require("gws.config")

--- Convert a values[][] array to a TSV string
---@param values table[][]
---@param separator string
---@return string
local function values_to_tsv(values, separator)
  local lines = {}
  for _, row in ipairs(values) do
    local cells = {}
    for _, cell in ipairs(row) do
      table.insert(cells, tostring(cell))
    end
    table.insert(lines, table.concat(cells, separator))
  end
  return table.concat(lines, "\n")
end

--- Parse a TSV string back to values[][]
---@param tsv string
---@param separator string
---@return string[][]
local function tsv_to_values(tsv, separator)
  local values = {}
  for line in tsv:gmatch("[^\n]+") do
    local row = {}
    for cell in (line .. separator):gmatch("([^" .. separator .. "]*)" .. separator) do
      table.insert(row, cell)
    end
    table.insert(values, row)
  end
  return values
end

--- Read a spreadsheet range
---@param spreadsheet_id string
---@param range? string Sheet range (e.g., "Sheet1!A1:Z100")
---@param callback fun(result: { ok: boolean, values: table[][]|nil, error: table|nil })
function M.read(spreadsheet_id, range, callback)
  local cfg = config.get()
  range = range or cfg.sheets.default_range

  local params = vim.json.encode({
    spreadsheetId = spreadsheet_id,
    range = range,
    valueRenderOption = "FORMATTED_VALUE",
  })

  cli.run({ "sheets", "spreadsheets", "values", "get", "--params", params }, {}, function(result)
    if not result.ok then
      callback({ ok = false, values = nil, error = result.error })
      return
    end

    local values = result.data and result.data.values or {}
    callback({ ok = true, values = values, error = nil })
  end)
end

--- Open a spreadsheet in a buffer as TSV
---@param spreadsheet_id string
---@param range? string
function M.open(spreadsheet_id, range)
  local cfg = config.get()
  range = range or cfg.sheets.default_range

  -- Check for existing buffer
  local existing = buffer.find(spreadsheet_id)
  if existing then
    vim.api.nvim_set_current_buf(existing)
    return
  end

  M.read(spreadsheet_id, range, function(result)
    if not result.ok then
      vim.notify(
        "[gws.nvim] Failed to read sheet: " .. (result.error and result.error.message or ""),
        vim.log.levels.ERROR
      )
      return
    end

    local tsv = values_to_tsv(result.values or {}, cfg.sheets.separator)

    buffer.create_doc_buffer(spreadsheet_id, tsv, "sheet", {
      filetype = "tsv",
      name = ("[gws-sheet://%s]"):format(spreadsheet_id:sub(1, 12)),
      extra = { range = range, separator = cfg.sheets.separator },
    })
  end)
end

--- Push buffer content back to a spreadsheet
---@param spreadsheet_id string
---@param tsv_content string
---@param extra table { range: string, separator: string }
---@param callback fun(result: { ok: boolean, error: table|nil })
function M.push_buffer(spreadsheet_id, tsv_content, extra, callback)
  local range = extra.range or config.get().sheets.default_range
  local separator = extra.separator or config.get().sheets.separator
  local values = tsv_to_values(tsv_content, separator)

  M.update(spreadsheet_id, range, values, callback)
end

--- Update a spreadsheet range with new values
---@param spreadsheet_id string
---@param range string
---@param values string[][]
---@param callback fun(result: { ok: boolean, error: table|nil })
function M.update(spreadsheet_id, range, values, callback)
  local params = vim.json.encode({
    spreadsheetId = spreadsheet_id,
    range = range,
    valueInputOption = "USER_ENTERED",
  })
  local body = vim.json.encode({ values = values })

  cli.run({ "sheets", "spreadsheets", "values", "update", "--params", params, "--json", body }, {}, callback)
end

--- Append rows to a spreadsheet
---@param spreadsheet_id string
---@param values string[][]
---@param range? string
---@param callback fun(result: { ok: boolean, error: table|nil })
function M.append(spreadsheet_id, values, range, callback)
  local cfg = config.get()
  range = range or cfg.sheets.default_range

  local params = vim.json.encode({
    spreadsheetId = spreadsheet_id,
    range = range,
    valueInputOption = "USER_ENTERED",
  })
  local body = vim.json.encode({ values = values })

  cli.run({ "sheets", "spreadsheets", "values", "append", "--params", params, "--json", body }, {}, callback)
end

return M
