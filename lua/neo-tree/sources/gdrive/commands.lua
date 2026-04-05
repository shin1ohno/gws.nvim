-- Neo-tree Google Drive commands (actions)
local manager = require("neo-tree.sources.manager")

local drive = require("gws.drive")
local docs = require("gws.docs")
local sheets = require("gws.sheets")

local M = {}

--- Open a file (enter folder, or open doc/sheet/download)
function M.gdrive_open(state)
  local node = state.tree:get_node()
  if not node then
    return
  end

  if node.type == "directory" then
    -- Toggle folder expansion with lazy loading
    if node.loaded and node:is_expanded() then
      node:collapse()
      require("neo-tree.ui.renderer").show_nodes(state.tree:get_nodes(), state)
    elseif node.loaded then
      node:expand()
      require("neo-tree.ui.renderer").show_nodes(state.tree:get_nodes(), state)
    else
      require("neo-tree.sources.gdrive").load_children(state, node, function()
        node:expand()
      end)
    end
    return
  end

  local mime = node.extra and node.extra.mime_type or ""
  if mime == "application/vnd.google-apps.document" then
    docs.open(node.id)
  elseif mime == "application/vnd.google-apps.spreadsheet" then
    sheets.open(node.id)
  else
    -- Download to tmp and open
    local tmp = vim.fn.tempname() .. "_" .. node.name
    drive.download(node.id, tmp, function(result)
      if result.ok then
        vim.schedule(function()
          vim.cmd("edit " .. vim.fn.fnameescape(tmp))
        end)
      else
        vim.notify("[gws.nvim] Download failed: " .. (result.error and result.error.message or ""), vim.log.levels.ERROR)
      end
    end)
  end
end

--- Download file to current working directory
function M.gdrive_download(state)
  local node = state.tree:get_node()
  if not node or node.type == "directory" then
    return
  end

  local dest = vim.fn.getcwd() .. "/" .. node.name
  vim.notify("[gws.nvim] Downloading " .. node.name .. "...", vim.log.levels.INFO)

  drive.download(node.id, dest, function(result)
    if result.ok then
      vim.notify("[gws.nvim] Downloaded: " .. dest, vim.log.levels.INFO)
    else
      vim.notify("[gws.nvim] Download failed: " .. (result.error and result.error.message or ""), vim.log.levels.ERROR)
    end
  end)
end

--- Delete a file or folder
function M.gdrive_delete(state)
  local node = state.tree:get_node()
  if not node then
    return
  end

  vim.ui.select({ "Yes", "No" }, {
    prompt = ("Delete '%s'?"):format(node.name),
  }, function(choice)
    if choice ~= "Yes" then
      return
    end
    drive.delete(node.id, function(result)
      if result.ok then
        vim.notify("[gws.nvim] Deleted: " .. node.name, vim.log.levels.INFO)
        manager.refresh("gdrive")
      else
        vim.notify("[gws.nvim] Delete failed: " .. (result.error and result.error.message or ""), vim.log.levels.ERROR)
      end
    end)
  end)
end

--- Rename a file or folder
function M.gdrive_rename(state)
  local node = state.tree:get_node()
  if not node then
    return
  end

  vim.ui.input({ prompt = "New name: ", default = node.name }, function(new_name)
    if not new_name or new_name == "" or new_name == node.name then
      return
    end
    drive.rename(node.id, new_name, function(result)
      if result.ok then
        vim.notify("[gws.nvim] Renamed to: " .. new_name, vim.log.levels.INFO)
        manager.refresh("gdrive")
      else
        vim.notify("[gws.nvim] Rename failed: " .. (result.error and result.error.message or ""), vim.log.levels.ERROR)
      end
    end)
  end)
end

--- Create a new folder
function M.gdrive_mkdir(state)
  local node = state.tree:get_node()
  -- Determine parent: use selected folder or its parent
  local parent_id = "root"
  if node then
    if node.type == "directory" then
      parent_id = node.id
    elseif node.extra and node.extra.parent_id then
      parent_id = node.extra.parent_id
    end
  end

  vim.ui.input({ prompt = "Folder name: " }, function(name)
    if not name or name == "" then
      return
    end
    drive.mkdir(name, parent_id, function(result)
      if result.ok then
        vim.notify("[gws.nvim] Created folder: " .. name, vim.log.levels.INFO)
        manager.refresh("gdrive")
      else
        vim.notify(
          "[gws.nvim] Create folder failed: " .. (result.error and result.error.message or ""),
          vim.log.levels.ERROR
        )
      end
    end)
  end)
end

--- Upload a file
function M.gdrive_upload(state)
  local node = state.tree:get_node()
  local parent_id = "root"
  if node then
    if node.type == "directory" then
      parent_id = node.id
    elseif node.extra and node.extra.parent_id then
      parent_id = node.extra.parent_id
    end
  end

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
    drive.upload(path, parent_id, function(result)
      if result.ok then
        vim.notify("[gws.nvim] Upload complete", vim.log.levels.INFO)
        manager.refresh("gdrive")
      else
        vim.notify("[gws.nvim] Upload failed: " .. (result.error and result.error.message or ""), vim.log.levels.ERROR)
      end
    end)
  end)
end

--- Refresh the tree
function M.gdrive_refresh(state)
  require("gws.cache").clear()
  require("neo-tree.sources.gdrive").navigate(state, state.path)
end

--- Copy file ID to clipboard
function M.gdrive_copy_id(state)
  local node = state.tree:get_node()
  if not node then
    return
  end
  vim.fn.setreg("+", node.id)
  vim.notify("[gws.nvim] Copied ID: " .. node.id, vim.log.levels.INFO)
end

--- Open in browser
function M.gdrive_open_browser(state)
  local node = state.tree:get_node()
  if not node or not node.extra or not node.extra.web_view_link then
    vim.notify("[gws.nvim] No web link available", vim.log.levels.WARN)
    return
  end

  local cmd
  if vim.fn.has("mac") == 1 then
    cmd = { "open", node.extra.web_view_link }
  else
    cmd = { "xdg-open", node.extra.web_view_link }
  end
  vim.fn.jobstart(cmd, { detach = true })
end

return M
