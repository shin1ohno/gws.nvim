-- Sheets telescope picker with live search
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

--- Build query for sheets with optional name filter
---@param search_term string
---@return string
local function build_query(search_term)
  local parts = { "mimeType='application/vnd.google-apps.spreadsheet'", "trashed=false" }
  if search_term ~= "" then
    table.insert(parts, ("name contains '%s'"):format(search_term:gsub("'", "\\'")))
  end
  return table.concat(parts, " and ")
end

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

    pickers
      .new(opts, {
        prompt_title = "Google Sheets (type to search)",
        finder = finders.new_dynamic({
          fn = function(prompt, process_complete)
            drive.list(nil, {
              query = build_query(prompt or ""),
              order_by = "modifiedTime desc",
              no_cache = prompt ~= "",
            }, function(result)
              process_complete(result.ok and result.files or {})
            end)
          end,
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
end

return M
