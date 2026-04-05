-- Sheets telescope picker (filtered Drive listing for Spreadsheets)
local pickers = require("telescope.pickers")
local finders = require("telescope.finders")
local conf = require("telescope.config").values

local gws_actions = require("telescope._extensions.gws.actions")
local entry_maker = require("telescope._extensions.gws.entry_maker")
local previewer = require("telescope._extensions.gws.previewer")

local auth = require("gws.auth")
local drive = require("gws.drive")
local config = require("gws.config")

local M = {}

function M.picker(opts)
  opts = opts or {}
  local cfg = config.get()

  if cfg.telescope.theme then
    opts = require("telescope.themes")["get_" .. cfg.telescope.theme](opts)
  end

  auth.ensure(function(ok)
    if not ok then
      return
    end

    drive.list("root", {
      query = "mimeType='application/vnd.google-apps.spreadsheet' and trashed=false",
    }, function(result)
      if not result.ok then
        vim.notify(
          "[gws.nvim] Sheets list failed: " .. (result.error and result.error.message or ""),
          vim.log.levels.ERROR
        )
        return
      end

      pickers
        .new(opts, {
          prompt_title = "Google Sheets",
          finder = finders.new_table({
            results = result.files or {},
            entry_maker = entry_maker.drive_entry(),
          }),
          sorter = conf.generic_sorter(opts),
          previewer = previewer.drive_previewer(),
          attach_mappings = function(prompt_bufnr, map)
            local actions = require("telescope.actions")
            actions.select_default:replace(function()
              gws_actions.open_file(prompt_bufnr)
            end)
            return true
          end,
        })
        :find()
    end)
  end)
end

return M
