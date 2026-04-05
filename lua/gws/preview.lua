-- Content preview fetcher for Drive files
-- Used by both telescope previewer and neo-tree preview
local M = {}

local cli = require("gws.cli")
local cache = require("gws.cache")

--- Format file metadata lines
---@param file table Drive file object with id, name, mimeType, modifiedTime, size, webViewLink
---@return string[]
function M.format_metadata(file)
  local lines = {
    "Name:     " .. (file.name or ""),
    "ID:       " .. (file.id or ""),
    "Type:     " .. (file.mimeType or ""),
    "Modified: " .. (file.modifiedTime or ""),
  }

  if file.size then
    local size_kb = tonumber(file.size) / 1024
    if size_kb > 1024 then
      table.insert(lines, ("Size:     %.1f MB"):format(size_kb / 1024))
    else
      table.insert(lines, ("Size:     %.1f KB"):format(size_kb))
    end
  end

  if file.webViewLink then
    table.insert(lines, "")
    table.insert(lines, "Link:     " .. file.webViewLink)
  end

  return lines
end

--- Fetch content preview for a Drive file
--- Returns cached content if available, otherwise fetches asynchronously
---@param file_id string
---@param mime_type string
---@param callback fun(lines: string[], filetype: string)
function M.fetch_content(file_id, mime_type, callback)
  local cache_key = "preview:" .. file_id

  local cached = cache.get(cache_key)
  if cached then
    callback(cached.lines, cached.filetype)
    return
  end

  if mime_type == "application/vnd.google-apps.document" then
    M._fetch_doc(file_id, callback)
  elseif mime_type == "application/vnd.google-apps.spreadsheet" then
    M._fetch_sheet(file_id, callback)
  elseif mime_type == "application/vnd.google-apps.folder" then
    M._fetch_folder(file_id, callback)
  elseif mime_type == "application/vnd.google-apps.presentation" then
    M._fetch_metadata_only(file_id, mime_type, callback)
  elseif mime_type and mime_type:match("^text/") then
    M._fetch_raw_text(file_id, callback)
  else
    M._fetch_metadata_only(file_id, mime_type, callback)
  end
end

--- Fetch Google Doc content as markdown
function M._fetch_doc(file_id, callback)
  local tmp = vim.fn.tempname()
  local params = vim.json.encode({ fileId = file_id, mimeType = "text/markdown" })

  cli.run_to_file({ "drive", "files", "export", "--params", params, "--output", tmp }, function(result)
    if not result.ok then
      callback({ "(preview unavailable)" }, "text")
      return
    end

    local content = vim.fn.readfile(tmp)
    vim.fn.delete(tmp)

    -- Limit preview length
    local lines = {}
    for i = 1, math.min(#content, 80) do
      table.insert(lines, content[i])
    end
    if #content > 80 then
      table.insert(lines, "")
      table.insert(lines, ("... (%d more lines)"):format(#content - 80))
    end

    cache.set("preview:" .. file_id, { lines = lines, filetype = "markdown" }, 60)
    callback(lines, "markdown")
  end)
end

--- Fetch Spreadsheet content as TSV
function M._fetch_sheet(file_id, callback)
  local params = vim.json.encode({
    spreadsheetId = file_id,
    range = "Sheet1",
    valueRenderOption = "FORMATTED_VALUE",
  })

  cli.run({ "sheets", "spreadsheets", "values", "get", "--params", params }, {}, function(result)
    if not result.ok then
      callback({ "(preview unavailable)" }, "text")
      return
    end

    local values = result.data and result.data.values or {}
    local lines = {}
    for i = 1, math.min(#values, 40) do
      local row = values[i]
      local cells = {}
      for _, cell in ipairs(row) do
        table.insert(cells, tostring(cell))
      end
      table.insert(lines, table.concat(cells, "\t"))
    end
    if #values > 40 then
      table.insert(lines, "")
      table.insert(lines, ("... (%d more rows)"):format(#values - 40))
    end

    cache.set("preview:" .. file_id, { lines = lines, filetype = "tsv" }, 60)
    callback(lines, "tsv")
  end)
end

--- Fetch folder listing as preview
function M._fetch_folder(file_id, callback)
  local drive = require("gws.drive")
  drive.list(file_id, {}, function(result)
    if not result.ok then
      callback({ "(preview unavailable)" }, "text")
      return
    end

    local files = result.files or {}
    local lines = { ("%d items"):format(#files), "" }
    for i = 1, math.min(#files, 30) do
      local f = files[i]
      local is_dir = f.mimeType == "application/vnd.google-apps.folder"
      local prefix = is_dir and " " or " "
      table.insert(lines, prefix .. (f.name or ""))
    end
    if #files > 30 then
      table.insert(lines, "")
      table.insert(lines, ("... (%d more)"):format(#files - 30))
    end

    cache.set("preview:" .. file_id, { lines = lines, filetype = "text" }, 60)
    callback(lines, "text")
  end)
end

--- Fetch raw text file content
function M._fetch_raw_text(file_id, callback)
  local tmp = vim.fn.tempname()
  local params = vim.json.encode({ fileId = file_id, alt = "media" })

  cli.run_to_file({ "drive", "files", "get", "--params", params, "--output", tmp }, function(result)
    if not result.ok then
      callback({ "(preview unavailable)" }, "text")
      return
    end

    local content = vim.fn.readfile(tmp)
    vim.fn.delete(tmp)

    local lines = {}
    for i = 1, math.min(#content, 80) do
      table.insert(lines, content[i])
    end
    if #content > 80 then
      table.insert(lines, "")
      table.insert(lines, ("... (%d more lines)"):format(#content - 80))
    end

    cache.set("preview:" .. file_id, { lines = lines, filetype = "text" }, 60)
    callback(lines, "text")
  end)
end

--- Show metadata only (for unsupported file types)
function M._fetch_metadata_only(file_id, mime_type, callback)
  local lines = {
    "Type: " .. (mime_type or "unknown"),
    "",
    "(content preview not available for this file type)",
  }
  callback(lines, "text")
end

return M
