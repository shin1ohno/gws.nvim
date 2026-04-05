-- Buffer lifecycle management for Google Workspace documents
local M = {}

---@type table<number, { file_id: string, file_type: string, extra: table }>
local active_buffers = {}

--- Find an existing buffer for a given file ID
---@param file_id string
---@return number|nil bufnr
function M.find(file_id)
  for bufnr, info in pairs(active_buffers) do
    if info.file_id == file_id and vim.api.nvim_buf_is_valid(bufnr) then
      return bufnr
    end
  end
  return nil
end

--- Create a document buffer with BufWriteCmd integration
---@param file_id string Google file ID
---@param content string Buffer content
---@param file_type string "doc" or "sheet"
---@param opts? { filetype?: string, name?: string, extra?: table }
---@return number bufnr
function M.create_doc_buffer(file_id, content, file_type, opts)
  opts = opts or {}

  -- Check for existing buffer
  local existing = M.find(file_id)
  if existing then
    vim.api.nvim_set_current_buf(existing)
    return existing
  end

  local bufnr = vim.api.nvim_create_buf(true, false)
  local name = opts.name or ("[gws://%s]"):format(file_id:sub(1, 12))

  vim.api.nvim_buf_set_name(bufnr, name)
  vim.api.nvim_set_option_value("buftype", "acwrite", { buf = bufnr })
  vim.api.nvim_set_option_value("filetype", opts.filetype or "markdown", { buf = bufnr })

  -- Set content
  local lines = vim.split(content, "\n")
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
  vim.api.nvim_set_option_value("modified", false, { buf = bufnr })

  -- Store buffer metadata
  active_buffers[bufnr] = {
    file_id = file_id,
    file_type = file_type,
    extra = opts.extra or {},
  }

  -- Set buffer variables for external access
  vim.api.nvim_buf_set_var(bufnr, "gws_file_id", file_id)
  vim.api.nvim_buf_set_var(bufnr, "gws_file_type", file_type)

  -- BufWriteCmd: intercept :w to push changes
  vim.api.nvim_create_autocmd("BufWriteCmd", {
    buffer = bufnr,
    callback = function()
      local info = active_buffers[bufnr]
      if not info then
        return
      end

      local buf_lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
      local buf_content = table.concat(buf_lines, "\n")

      if info.file_type == "doc" then
        require("gws.docs").push(info.file_id, buf_content, function(result)
          if result.ok then
            vim.api.nvim_set_option_value("modified", false, { buf = bufnr })
            vim.notify("[gws.nvim] Document saved", vim.log.levels.INFO)
          else
            vim.notify(
              "[gws.nvim] Save failed: " .. (result.error and result.error.message or "unknown"),
              vim.log.levels.ERROR
            )
          end
        end)
      elseif info.file_type == "sheet" then
        require("gws.sheets").push_buffer(info.file_id, buf_content, info.extra, function(result)
          if result.ok then
            vim.api.nvim_set_option_value("modified", false, { buf = bufnr })
            vim.notify("[gws.nvim] Spreadsheet saved", vim.log.levels.INFO)
          else
            vim.notify(
              "[gws.nvim] Save failed: " .. (result.error and result.error.message or "unknown"),
              vim.log.levels.ERROR
            )
          end
        end)
      end
    end,
  })

  -- Cleanup on buffer delete
  vim.api.nvim_create_autocmd("BufDelete", {
    buffer = bufnr,
    callback = function()
      active_buffers[bufnr] = nil
    end,
  })

  vim.api.nvim_set_current_buf(bufnr)
  return bufnr
end

--- Create a read-only buffer for previewing content
---@param name string Buffer name
---@param content string
---@param filetype string
---@return number bufnr
function M.create_readonly_buffer(name, content, filetype)
  local bufnr = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(bufnr, name)
  vim.api.nvim_set_option_value("filetype", filetype, { buf = bufnr })
  vim.api.nvim_set_option_value("modifiable", false, { buf = bufnr })

  local lines = vim.split(content, "\n")
  vim.api.nvim_set_option_value("modifiable", true, { buf = bufnr })
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
  vim.api.nvim_set_option_value("modifiable", false, { buf = bufnr })

  vim.api.nvim_set_current_buf(bufnr)
  return bufnr
end

--- Get metadata for a gws buffer
---@param bufnr number
---@return { file_id: string, file_type: string, extra: table }|nil
function M.get_info(bufnr)
  return active_buffers[bufnr]
end

return M
