-- gws CLI wrapper: async/sync execution with JSON/NDJSON parsing
local M = {}

local config = require("gws.config")

--- Error code mapping from gws CLI
local ERROR_CODES = {
  [0] = "success",
  [1] = "api_error",
  [2] = "auth_error",
  [3] = "validation_error",
  [4] = "discovery_error",
  [5] = "internal_error",
}

--- Build the full command table from args
---@param args string[]
---@return string[]
local function build_cmd(args)
  local cmd = { config.get().gws_path }
  for _, arg in ipairs(args) do
    table.insert(cmd, arg)
  end
  return cmd
end

--- Parse JSON output, handling both single JSON and NDJSON (one JSON per line)
---@param raw string
---@return boolean ok
---@return table|nil data
---@return string|nil err_msg
local function parse_json(raw)
  if raw == "" then
    return true, nil, nil
  end

  -- Try single JSON first
  local ok, decoded = pcall(vim.json.decode, raw)
  if ok then
    return true, decoded, nil
  end

  -- Try NDJSON (one JSON object per line)
  local results = {}
  for line in raw:gmatch("[^\n]+") do
    local line_ok, line_data = pcall(vim.json.decode, line)
    if line_ok then
      table.insert(results, line_data)
    end
  end

  if #results > 0 then
    return true, results, nil
  end

  return false, nil, "Failed to parse JSON: " .. raw:sub(1, 200)
end

--- Format an error table into a human-readable string for notifications
---@param err { code: string, message: string }|nil
---@return string
function M.format_error(err)
  if not err then
    return ""
  end
  return err.message or err.code or vim.inspect(err)
end

--- Run gws CLI asynchronously
---@param args string[] CLI arguments (e.g., {"drive", "files", "list", "--params", "{...}"})
---@param opts? table Options: { timeout_ms?: number }
---@param callback fun(result: { ok: boolean, data: table|nil, error: { code: string, message: string }|nil })
function M.run(args, opts, callback)
  opts = opts or {}
  local cmd = build_cmd(args)
  local stdout_chunks = {}
  local stderr_chunks = {}

  local job_id = vim.fn.jobstart(cmd, {
    stdout_buffered = true,
    stderr_buffered = true,
    on_stdout = function(_, data)
      if data then
        for _, line in ipairs(data) do
          if line ~= "" then
            table.insert(stdout_chunks, line)
          end
        end
      end
    end,
    on_stderr = function(_, data)
      if data then
        for _, line in ipairs(data) do
          if line ~= "" then
            table.insert(stderr_chunks, line)
          end
        end
      end
    end,
    on_exit = function(_, exit_code)
      vim.schedule(function()
        local raw_stdout = table.concat(stdout_chunks, "\n")
        local raw_stderr = table.concat(stderr_chunks, "\n")

        if exit_code ~= 0 then
          callback({
            ok = false,
            data = nil,
            error = {
              code = ERROR_CODES[exit_code] or ("unknown_" .. exit_code),
              message = raw_stderr ~= "" and raw_stderr or ("gws exited with code " .. exit_code),
            },
          })
          return
        end

        local parse_ok, data, parse_err = parse_json(raw_stdout)
        if not parse_ok then
          callback({
            ok = false,
            data = nil,
            error = { code = "parse_error", message = parse_err },
          })
          return
        end

        callback({ ok = true, data = data, error = nil })
      end)
    end,
  })

  if job_id <= 0 then
    vim.schedule(function()
      callback({
        ok = false,
        data = nil,
        error = { code = "spawn_error", message = "Failed to start gws process" },
      })
    end)
  end

  return job_id
end

--- Run gws CLI synchronously (for short operations like auth check)
---@param args string[] CLI arguments
---@param opts? table Options: { timeout_ms?: number }
---@return { ok: boolean, data: table|nil, error: { code: string, message: string }|nil }
function M.run_sync(args, opts)
  opts = opts or {}
  local cmd = build_cmd(args)
  local timeout = opts.timeout_ms or 10000

  local result = vim.system(cmd, { text = true, timeout = timeout }):wait()

  if result.code ~= 0 then
    return {
      ok = false,
      data = nil,
      error = {
        code = ERROR_CODES[result.code] or ("unknown_" .. (result.code or "nil")),
        message = result.stderr ~= "" and result.stderr or ("gws exited with code " .. (result.code or "nil")),
      },
    }
  end

  local raw = result.stdout or ""
  local parse_ok, data, parse_err = parse_json(raw)
  if not parse_ok then
    return {
      ok = false,
      data = nil,
      error = { code = "parse_error", message = parse_err },
    }
  end

  return { ok = true, data = data, error = nil }
end

--- Run gws CLI and write output to a file (for export/download)
---@param args string[] CLI arguments (should include --output flag)
---@param callback fun(result: { ok: boolean, error: { code: string, message: string }|nil })
function M.run_to_file(args, callback)
  local cmd = build_cmd(args)
  local stderr_chunks = {}

  local job_id = vim.fn.jobstart(cmd, {
    stderr_buffered = true,
    on_stderr = function(_, data)
      if data then
        for _, line in ipairs(data) do
          if line ~= "" then
            table.insert(stderr_chunks, line)
          end
        end
      end
    end,
    on_exit = function(_, exit_code)
      vim.schedule(function()
        if exit_code ~= 0 then
          callback({
            ok = false,
            error = {
              code = ERROR_CODES[exit_code] or ("unknown_" .. exit_code),
              message = table.concat(stderr_chunks, "\n"),
            },
          })
        else
          callback({ ok = true, error = nil })
        end
      end)
    end,
  })

  if job_id <= 0 then
    vim.schedule(function()
      callback({
        ok = false,
        error = { code = "spawn_error", message = "Failed to start gws process" },
      })
    end)
  end

  return job_id
end

return M
