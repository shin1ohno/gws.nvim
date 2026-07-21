-- Sheets telescope picker with recent files and API search
local pickers = require("telescope.pickers")
local finders = require("telescope.finders")
local conf = require("telescope.config").values
local actions = require("telescope.actions")
local action_state = require("telescope.actions.state")

local gws_actions = require("telescope._extensions.gws.actions")
local entry_maker = require("telescope._extensions.gws.entry_maker")
local previewer = require("telescope._extensions.gws.previewer")

local auth = require("gws.auth")
local drive = require("gws.drive")
local config = require("gws.config")
local cli = require("gws.cli")

local M = {}

--- Build query for sheets with optional name filter
---@param search_term? string
---@return string
local function build_query(search_term)
  local parts = { "mimeType='application/vnd.google-apps.spreadsheet'", "trashed=false" }
  if search_term and search_term ~= "" then
    table.insert(parts, ("name contains '%s'"):format(search_term:gsub("'", "\\'")))
  end
  return table.concat(parts, " and ")
end

--- Open sheets picker with given files
---@param opts table
---@param files table[]
---@param title string
local function open_picker(opts, files, title)
  pickers
    .new(opts, {
      prompt_title = title,
      finder = finders.new_table({
        results = files,
        entry_maker = entry_maker.drive_entry(),
      }),
      sorter = conf.generic_sorter(opts),
      previewer = previewer.drive_previewer(),
      attach_mappings = function(prompt_bufnr, map)
        actions.select_default:replace(function()
          gws_actions.open_file(prompt_bufnr)
        end)

        -- <C-s>: search Drive API with current prompt text
        map({ "i", "n" }, "<C-s>", function()
          local current_prompt = action_state.get_current_line()
          actions.close(prompt_bufnr)

          drive.list(nil, {
            query = build_query(current_prompt),
            order_by = "modifiedTime desc",
            no_cache = true,
          }, function(result)
            if not result.ok then
              vim.notify("[gws.nvim] Search failed: " .. cli.format_error(result.error), vim.log.levels.ERROR)
              return
            end
            open_picker(opts, result.files or {}, "Google Sheets: " .. current_prompt)
          end)
        end)

        return true
      end,
    })
    :find()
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

    drive.list(nil, {
      query = build_query(),
      order_by = "modifiedTime desc",
    }, function(result)
      if not result.ok then
        vim.notify("[gws.nvim] Sheets list failed: " .. cli.format_error(result.error), vim.log.levels.ERROR)
        return
      end

      open_picker(opts, result.files or {}, "Google Sheets (<C-s> to search)")
    end)
  end)
end

return M
