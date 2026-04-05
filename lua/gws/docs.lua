-- Google Docs pull/push operations
local M = {}

local cli = require("gws.cli")
local drive = require("gws.drive")
local buffer = require("gws.buffer")
local config = require("gws.config")

--- Pull a Google Doc as markdown and open in buffer
---@param file_id string
---@param callback? fun(result: { ok: boolean, error: table|nil })
function M.open(file_id, callback)
  callback = callback or function() end

  -- Check for existing buffer
  local existing = buffer.find(file_id)
  if existing then
    vim.api.nvim_set_current_buf(existing)
    callback({ ok = true })
    return
  end

  M.pull(file_id, function(result)
    if not result.ok then
      vim.notify("[gws.nvim] Failed to pull doc: " .. (result.error and result.error.message or ""), vim.log.levels.ERROR)
      callback(result)
      return
    end

    buffer.create_doc_buffer(file_id, result.content, "doc", {
      filetype = "markdown",
      name = result.title and ("[gws://%s]"):format(result.title) or nil,
    })

    callback({ ok = true })
  end)
end

--- Pull a Google Doc and return its content
---@param file_id string
---@param callback fun(result: { ok: boolean, content: string|nil, title: string|nil, error: table|nil })
function M.pull(file_id, callback)
  local cfg = config.get()
  local tmp = vim.fn.tempname()

  -- First get the document title
  local params = vim.json.encode({ documentId = file_id })
  cli.run({ "docs", "documents", "get", "--params", params }, {}, function(meta_result)
    local title = meta_result.ok and meta_result.data and meta_result.data.title or nil

    -- Export as markdown
    drive.export(file_id, cfg.docs.export_mime, tmp, function(result)
      if not result.ok then
        callback({ ok = false, content = nil, title = nil, error = result.error })
        return
      end

      local content = vim.fn.readfile(tmp)
      vim.fn.delete(tmp)
      callback({
        ok = true,
        content = table.concat(content, "\n"),
        title = title,
        error = nil,
      })
    end)
  end)
end

--- Push content back to a Google Doc (full document replace)
---@param file_id string
---@param content string
---@param callback fun(result: { ok: boolean, error: table|nil })
function M.push(file_id, content, callback)
  -- Step 1: Get current document to find the end index
  local params = vim.json.encode({ documentId = file_id })
  cli.run({ "docs", "documents", "get", "--params", params }, {}, function(result)
    if not result.ok then
      callback(result)
      return
    end

    local doc = result.data
    if not doc or not doc.body or not doc.body.content then
      callback({ ok = false, error = { code = "parse_error", message = "Cannot read document structure" } })
      return
    end

    -- Find the end index of the document body
    local end_index = 1
    for _, element in ipairs(doc.body.content) do
      if element.endIndex and element.endIndex > end_index then
        end_index = element.endIndex
      end
    end

    -- Build batchUpdate requests
    -- Note: index 1 is after the initial newline that every doc has
    local requests = {}

    -- Delete existing content (if any beyond the initial newline)
    if end_index > 2 then
      table.insert(requests, {
        deleteContentRange = {
          range = {
            startIndex = 1,
            endIndex = end_index - 1,
            segmentId = "",
          },
        },
      })
    end

    -- Insert new content
    if content ~= "" then
      table.insert(requests, {
        insertText = {
          location = { index = 1 },
          text = content,
        },
      })
    end

    if #requests == 0 then
      callback({ ok = true })
      return
    end

    local batch_params = vim.json.encode({ documentId = file_id })
    local batch_body = vim.json.encode({ requests = requests })
    cli.run({ "docs", "documents", "batchUpdate", "--params", batch_params, "--json", batch_body }, {}, callback)
  end)
end

return M
