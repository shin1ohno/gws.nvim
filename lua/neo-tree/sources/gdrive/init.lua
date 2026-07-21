-- Neo-tree Google Drive source
local renderer = require("neo-tree.ui.renderer")
local events = require("neo-tree.events")
local manager = require("neo-tree.sources.manager")

local cli = require("gws.cli")
local drive = require("gws.drive")
local auth = require("gws.auth")

local M = {
  name = "gdrive",
  display_name = "Google Drive",
}

local MIME_ICONS = {
  ["application/vnd.google-apps.folder"] = { icon = "", hl = "Directory" },
  ["application/vnd.google-apps.document"] = { icon = "", hl = "NeotreeFileIcon" },
  ["application/vnd.google-apps.spreadsheet"] = { icon = "", hl = "Number" },
  ["application/vnd.google-apps.presentation"] = { icon = "", hl = "Constant" },
  ["application/pdf"] = { icon = "", hl = "NeotreeFileIcon" },
}

--- Convert Drive API files to neo-tree node items
---@param files table[] Drive file objects
---@param parent_id string
---@return table[] items
local function files_to_items(files, parent_id)
  local items = {}
  for _, file in ipairs(files) do
    local is_folder = file.mimeType == "application/vnd.google-apps.folder"
    local icon_info = MIME_ICONS[file.mimeType] or { icon = "", hl = "NeotreeFileIcon" }

    table.insert(items, {
      id = file.id,
      name = file.name or "(untitled)",
      type = is_folder and "directory" or "file",
      extra = {
        mime_type = file.mimeType,
        modified_time = file.modifiedTime,
        size = file.size,
        web_view_link = file.webViewLink,
        icon = icon_info.icon,
        icon_hl = icon_info.hl,
        parent_id = parent_id,
      },
      children = is_folder and {} or nil,
      loaded = not is_folder,
    })
  end
  return items
end

--- Navigate / refresh the Drive tree
---@param state table Neo-tree state
---@param path? string Folder ID to navigate to (defaults to "root")
function M.navigate(state, path)
  local folder_id = path or state.path or "root"
  state.path = folder_id

  auth.ensure(function(ok)
    if not ok then
      vim.notify("[gws.nvim] Authentication required", vim.log.levels.WARN)
      return
    end

    drive.list(folder_id, {}, function(result)
      if not result.ok then
        vim.notify(
          "[gws.nvim] Drive list failed: " .. cli.format_error(result.error),
          vim.log.levels.ERROR
        )
        return
      end

      local items = files_to_items(result.files or {}, folder_id)

      vim.schedule(function()
        renderer.show_nodes(items, state)
      end)
    end)
  end)
end

--- Load children for a folder node (lazy loading)
---@param state table
---@param node table
---@param callback fun()
function M.load_children(state, node, callback)
  local folder_id = node.id

  drive.list(folder_id, {}, function(result)
    if not result.ok then
      vim.notify(
        "[gws.nvim] Failed to load folder: " .. cli.format_error(result.error),
        vim.log.levels.ERROR
      )
      callback()
      return
    end

    local children = files_to_items(result.files or {}, folder_id)
    node.children = children
    node.loaded = true

    vim.schedule(function()
      renderer.show_nodes(state.tree:get_nodes(), state)
      callback()
    end)
  end)
end

--- Setup the source
---@param config table Source configuration
---@param global_config table Global neo-tree config
function M.setup(config, global_config)
  -- Subscribe to refresh events
  manager.subscribe("gdrive", {
    event = events.NEO_TREE_BUFFER_ENTER,
    handler = function(args)
      -- Could auto-refresh here if desired
    end,
  })
end

--- Default configuration
function M.default_config()
  return {
    follow_current_file = false,
    renderers = {
      file = {
        { "gdrive_icon" },
        { "name" },
        { "gdrive_modified" },
      },
      directory = {
        { "gdrive_icon" },
        { "name" },
      },
    },
    window = {
      mappings = {
        ["<cr>"] = "gdrive_open",
        ["o"] = "gdrive_open",
        ["d"] = "gdrive_download",
        ["D"] = "gdrive_delete",
        ["r"] = "gdrive_rename",
        ["a"] = "gdrive_mkdir",
        ["u"] = "gdrive_upload",
        ["p"] = "gdrive_preview",
        ["R"] = "gdrive_refresh",
        ["y"] = "gdrive_copy_id",
        ["gx"] = "gdrive_open_browser",
      },
    },
  }
end

return M
