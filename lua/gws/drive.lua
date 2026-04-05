-- Google Drive operations
local M = {}

local cli = require("gws.cli")
local cache = require("gws.cache")
local config = require("gws.config")

--- Build the fields parameter for Drive file listing
---@return string
local function list_fields()
  return "files(id,name,mimeType,modifiedTime,size,parents,webViewLink),nextPageToken"
end

--- Build query string for listing files in a folder
---@param parent_id string
---@param show_trashed boolean
---@return string
local function build_query(parent_id, show_trashed)
  local parts = { ("'%s' in parents"):format(parent_id) }
  if not show_trashed then
    table.insert(parts, "trashed=false")
  end
  return table.concat(parts, " and ")
end

--- List files in a Drive folder
---@param parent_id? string Folder ID (defaults to "root")
---@param opts? { query?: string, order_by?: string, no_cache?: boolean }
---@param callback fun(result: { ok: boolean, files: table[]|nil, error: table|nil })
function M.list(parent_id, opts, callback)
  opts = opts or {}
  local cfg = config.get()

  local cache_key = "drive_list:" .. (parent_id or opts.query or "root")
  if not opts.no_cache then
    local cached = cache.get(cache_key)
    if cached then
      callback({ ok = true, files = cached, error = nil })
      return
    end
  end

  local q = opts.query or build_query(parent_id or "root", cfg.drive.show_trashed)
  local params = vim.json.encode({
    q = q,
    pageSize = cfg.drive.page_size,
    fields = list_fields(),
    orderBy = opts.order_by or cfg.drive.order_by,
    corpora = "allDrives",
    includeItemsFromAllDrives = true,
    supportsAllDrives = true,
  })

  cli.run({ "drive", "files", "list", "--params", params }, {}, function(result)
    if not result.ok then
      callback({ ok = false, files = nil, error = result.error })
      return
    end

    local files = result.data and result.data.files or {}
    cache.set(cache_key, files)
    callback({ ok = true, files = files, error = nil })
  end)
end

--- Search files across Drive
---@param query string Search query
---@param callback fun(result: { ok: boolean, files: table[]|nil, error: table|nil })
function M.search(query, callback)
  local cfg = config.get()
  local q = ("name contains '%s' and trashed=false"):format(query:gsub("'", "\\'"))
  local params = vim.json.encode({
    q = q,
    pageSize = cfg.drive.page_size,
    fields = list_fields(),
    corpora = "allDrives",
    includeItemsFromAllDrives = true,
    supportsAllDrives = true,
  })

  cli.run({ "drive", "files", "list", "--params", params }, {}, function(result)
    if not result.ok then
      callback({ ok = false, files = nil, error = result.error })
      return
    end
    callback({ ok = true, files = result.data and result.data.files or {}, error = nil })
  end)
end

--- Download a file to local path
---@param file_id string
---@param dest_path string
---@param callback fun(result: { ok: boolean, error: table|nil })
function M.download(file_id, dest_path, callback)
  local params = vim.json.encode({ fileId = file_id, alt = "media" })
  cli.run_to_file({ "drive", "files", "get", "--params", params, "--output", dest_path }, callback)
end

--- Export a Google Workspace file (Docs, Sheets, etc.) to a specific format
---@param file_id string
---@param mime_type string Target MIME type (e.g., "text/markdown")
---@param dest_path string
---@param callback fun(result: { ok: boolean, error: table|nil })
function M.export(file_id, mime_type, dest_path, callback)
  local params = vim.json.encode({ fileId = file_id, mimeType = mime_type })
  cli.run_to_file({ "drive", "files", "export", "--params", params, "--output", dest_path }, callback)
end

--- Upload a local file to Drive
---@param local_path string
---@param parent_id? string Destination folder ID
---@param callback fun(result: { ok: boolean, data: table|nil, error: table|nil })
function M.upload(local_path, parent_id, callback)
  local args = { "drive", "+upload", local_path }
  if parent_id then
    table.insert(args, "--parent")
    table.insert(args, parent_id)
  end
  cli.run(args, {}, function(result)
    if result.ok then
      cache.clear()
    end
    callback(result)
  end)
end

--- Create a folder
---@param name string
---@param parent_id? string
---@param callback fun(result: { ok: boolean, data: table|nil, error: table|nil })
function M.mkdir(name, parent_id, callback)
  local body = { name = name, mimeType = "application/vnd.google-apps.folder" }
  if parent_id then
    body.parents = { parent_id }
  end
  cli.run({ "drive", "files", "create", "--json", vim.json.encode(body) }, {}, function(result)
    if result.ok then
      cache.clear()
    end
    callback(result)
  end)
end

--- Delete a file
---@param file_id string
---@param callback fun(result: { ok: boolean, error: table|nil })
function M.delete(file_id, callback)
  local params = vim.json.encode({ fileId = file_id })
  cli.run({ "drive", "files", "delete", "--params", params }, {}, function(result)
    if result.ok then
      cache.clear()
    end
    callback(result)
  end)
end

--- Rename a file
---@param file_id string
---@param new_name string
---@param callback fun(result: { ok: boolean, error: table|nil })
function M.rename(file_id, new_name, callback)
  local params = vim.json.encode({ fileId = file_id })
  local body = vim.json.encode({ name = new_name })
  cli.run({ "drive", "files", "update", "--params", params, "--json", body }, {}, function(result)
    if result.ok then
      cache.clear()
    end
    callback(result)
  end)
end

return M
