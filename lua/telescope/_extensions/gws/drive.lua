-- Drive telescope picker with folder navigation
local pickers = require("telescope.pickers")
local finders = require("telescope.finders")
local conf = require("telescope.config").values
local actions = require("telescope.actions")

local gws_actions = require("telescope._extensions.gws.actions")
local entry_maker = require("telescope._extensions.gws.entry_maker")
local previewer = require("telescope._extensions.gws.previewer")

local auth = require("gws.auth")
local drive = require("gws.drive")
local config = require("gws.config")
local cli = require("gws.cli")

local M = {}

--- Open Drive picker with folder navigation
---@param opts? { folder_id?: string }
function M.picker(opts)
  opts = opts or {}
  local cfg = config.get()

  -- Apply telescope theme
  if cfg.telescope.theme then
    opts = require("telescope.themes")["get_" .. cfg.telescope.theme](opts)
  end

  local folder_stack = {}
  local current_folder = opts.folder_id or "root"

  local function open_picker(folder_id)
    auth.ensure(function(ok)
      if not ok then
        return
      end

      drive.list(folder_id, { order_by = "modifiedTime desc" }, function(result)
        if not result.ok then
          vim.notify(
            "[gws.nvim] Drive list failed: " .. cli.format_error(result.error),
            vim.log.levels.ERROR
          )
          return
        end

        local files = result.files or {}

        pickers
          .new(opts, {
            prompt_title = "Google Drive" .. (folder_id ~= "root" and " (subfolder)" or ""),
            finder = finders.new_table({
              results = files,
              entry_maker = entry_maker.drive_entry(),
            }),
            sorter = conf.generic_sorter(opts),
            previewer = previewer.drive_previewer(),
            attach_mappings = function(prompt_bufnr, map)
              -- Enter folder or open file
              actions.select_default:replace(function()
                local entry = require("telescope.actions.state").get_selected_entry()
                if not entry then
                  return
                end

                local file = entry.value
                if file.mimeType == "application/vnd.google-apps.folder" then
                  actions.close(prompt_bufnr)
                  table.insert(folder_stack, current_folder)
                  current_folder = file.id
                  require("gws.cache").invalidate("drive_list:" .. file.id)
                  open_picker(file.id)
                else
                  gws_actions.open_file(prompt_bufnr)
                end
              end)

              -- Go up to parent folder
              local km = cfg.keymaps
              map("n", km.drive_go_up, function()
                if #folder_stack > 0 then
                  actions.close(prompt_bufnr)
                  current_folder = table.remove(folder_stack)
                  open_picker(current_folder)
                else
                  vim.notify("[gws.nvim] Already at root", vim.log.levels.INFO)
                end
              end)

              map({ "i", "n" }, km.drive_download, function()
                gws_actions.download_file(prompt_bufnr)
              end)

              map({ "i", "n" }, km.drive_delete, function()
                gws_actions.delete_file(prompt_bufnr)
              end)

              map({ "i", "n" }, km.drive_upload, function()
                gws_actions.upload_file(current_folder)(prompt_bufnr)
              end)

              map({ "i", "n" }, km.drive_mkdir, function()
                gws_actions.create_folder(current_folder)(prompt_bufnr)
              end)

              map({ "i", "n" }, km.drive_rename, function()
                gws_actions.rename_file(prompt_bufnr)
              end)

              return true
            end,
          })
          :find()
      end)
    end)
  end

  open_picker(current_folder)
end

return M
