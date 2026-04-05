-- Shared telescope actions for gws pickers
local actions = require("telescope.actions")
local action_state = require("telescope.actions.state")

local M = {}

--- Open a Drive file based on its mimeType
---@param prompt_bufnr number
function M.open_file(prompt_bufnr)
  local entry = action_state.get_selected_entry()
  if not entry then
    return
  end

  local file = entry.value
  actions.close(prompt_bufnr)

  local mime = file.mimeType or ""
  if mime == "application/vnd.google-apps.document" then
    require("gws.docs").open(file.id)
  elseif mime == "application/vnd.google-apps.spreadsheet" then
    require("gws.sheets").open(file.id)
  elseif mime == "application/vnd.google-apps.folder" then
    -- Handled by enter_folder, not here
    return
  else
    -- Generic file: download to tmp and open
    local tmp = vim.fn.tempname()
    require("gws.drive").download(file.id, tmp, function(result)
      if result.ok then
        vim.cmd("edit " .. vim.fn.fnameescape(tmp))
      else
        vim.notify("[gws.nvim] Download failed: " .. (result.error and result.error.message or ""), vim.log.levels.ERROR)
      end
    end)
  end
end

--- Download a Drive file to current working directory
---@param prompt_bufnr number
function M.download_file(prompt_bufnr)
  local entry = action_state.get_selected_entry()
  if not entry then
    return
  end

  local file = entry.value
  local dest = vim.fn.getcwd() .. "/" .. (file.name or "download")

  vim.notify("[gws.nvim] Downloading " .. file.name .. "...", vim.log.levels.INFO)

  require("gws.drive").download(file.id, dest, function(result)
    if result.ok then
      vim.notify("[gws.nvim] Downloaded: " .. dest, vim.log.levels.INFO)
    else
      vim.notify("[gws.nvim] Download failed: " .. (result.error and result.error.message or ""), vim.log.levels.ERROR)
    end
  end)
end

--- Delete a Drive file (with confirmation)
---@param prompt_bufnr number
function M.delete_file(prompt_bufnr)
  local entry = action_state.get_selected_entry()
  if not entry then
    return
  end

  local file = entry.value
  vim.ui.select({ "Yes", "No" }, {
    prompt = ("Delete '%s'?"):format(file.name or file.id),
  }, function(choice)
    if choice ~= "Yes" then
      return
    end
    require("gws.drive").delete(file.id, function(result)
      if result.ok then
        vim.notify("[gws.nvim] Deleted: " .. (file.name or file.id), vim.log.levels.INFO)
      else
        vim.notify("[gws.nvim] Delete failed: " .. (result.error and result.error.message or ""), vim.log.levels.ERROR)
      end
    end)
  end)
end

--- Upload a file to the current Drive folder
---@param current_folder_id string
---@return fun(prompt_bufnr: number)
function M.upload_file(current_folder_id)
  return function(prompt_bufnr)
    vim.ui.input({ prompt = "File path to upload: ", completion = "file" }, function(path)
      if not path or path == "" then
        return
      end
      path = vim.fn.expand(path)
      if vim.fn.filereadable(path) ~= 1 then
        vim.notify("[gws.nvim] File not found: " .. path, vim.log.levels.ERROR)
        return
      end
      vim.notify("[gws.nvim] Uploading " .. path .. "...", vim.log.levels.INFO)
      require("gws.drive").upload(path, current_folder_id, function(result)
        if result.ok then
          vim.notify("[gws.nvim] Upload complete", vim.log.levels.INFO)
        else
          vim.notify(
            "[gws.nvim] Upload failed: " .. (result.error and result.error.message or ""),
            vim.log.levels.ERROR
          )
        end
      end)
    end)
  end
end

--- Create a folder in the current Drive folder
---@param current_folder_id string
---@return fun(prompt_bufnr: number)
function M.create_folder(current_folder_id)
  return function(prompt_bufnr)
    vim.ui.input({ prompt = "Folder name: " }, function(name)
      if not name or name == "" then
        return
      end
      require("gws.drive").mkdir(name, current_folder_id, function(result)
        if result.ok then
          vim.notify("[gws.nvim] Created folder: " .. name, vim.log.levels.INFO)
        else
          vim.notify(
            "[gws.nvim] Create folder failed: " .. (result.error and result.error.message or ""),
            vim.log.levels.ERROR
          )
        end
      end)
    end)
  end
end

--- Rename a Drive file
---@param prompt_bufnr number
function M.rename_file(prompt_bufnr)
  local entry = action_state.get_selected_entry()
  if not entry then
    return
  end

  local file = entry.value
  vim.ui.input({ prompt = "New name: ", default = file.name or "" }, function(new_name)
    if not new_name or new_name == "" or new_name == file.name then
      return
    end
    require("gws.drive").rename(file.id, new_name, function(result)
      if result.ok then
        vim.notify("[gws.nvim] Renamed to: " .. new_name, vim.log.levels.INFO)
      else
        vim.notify("[gws.nvim] Rename failed: " .. (result.error and result.error.message or ""), vim.log.levels.ERROR)
      end
    end)
  end)
end

--- Create a calendar event via prompts
---@param prompt_bufnr number
function M.create_event(prompt_bufnr)
  actions.close(prompt_bufnr)

  vim.ui.input({ prompt = "Event summary: " }, function(summary)
    if not summary or summary == "" then
      return
    end
    vim.ui.input({ prompt = "Start (e.g., 2026-04-05T10:00:00): " }, function(start_time)
      if not start_time or start_time == "" then
        return
      end
      vim.ui.input({ prompt = "End (e.g., 2026-04-05T11:00:00): " }, function(end_time)
        if not end_time or end_time == "" then
          return
        end
        require("gws.calendar").insert({
          summary = summary,
          start_time = start_time,
          end_time = end_time,
        }, function(result)
          if result.ok then
            vim.notify("[gws.nvim] Event created: " .. summary, vim.log.levels.INFO)
          else
            vim.notify(
              "[gws.nvim] Create event failed: " .. (result.error and result.error.message or ""),
              vim.log.levels.ERROR
            )
          end
        end)
      end)
    end)
  end)
end

return M
