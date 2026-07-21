-- Calendar telescope picker
local pickers = require("telescope.pickers")
local finders = require("telescope.finders")
local conf = require("telescope.config").values
local actions = require("telescope.actions")

local gws_actions = require("telescope._extensions.gws.actions")
local entry_maker = require("telescope._extensions.gws.entry_maker")
local previewer = require("telescope._extensions.gws.previewer")

local auth = require("gws.auth")
local calendar = require("gws.calendar")
local config = require("gws.config")
local cli = require("gws.cli")

local M = {}

function M.picker(opts)
  opts = opts or {}
  local cfg = config.get()

  if cfg.telescope.theme then
    opts = require("telescope.themes")["get_" .. cfg.telescope.theme](opts)
  end

  local view = opts.view or cfg.calendar.default_view

  auth.ensure(function(ok)
    if not ok then
      return
    end

    local function open_calendar(current_view)
      calendar.agenda({ view = current_view }, function(result)
        if not result.ok then
          vim.notify(
            "[gws.nvim] Calendar failed: " .. cli.format_error(result.error),
            vim.log.levels.ERROR
          )
          return
        end

        local events = result.events or {}
        local title = "Calendar"
        if current_view == "today" then
          title = "Calendar (Today)"
        elseif current_view == "week" then
          title = "Calendar (This Week)"
        elseif tonumber(current_view) then
          title = ("Calendar (Next %s days)"):format(current_view)
        end

        pickers
          .new(opts, {
            prompt_title = title,
            finder = finders.new_table({
              results = events,
              entry_maker = entry_maker.calendar_entry(),
            }),
            sorter = conf.generic_sorter(opts),
            previewer = previewer.calendar_previewer(),
            attach_mappings = function(prompt_bufnr, map)
              -- Default action: view event details in a readonly buffer
              actions.select_default:replace(function()
                local entry = require("telescope.actions.state").get_selected_entry()
                if not entry then
                  return
                end
                actions.close(prompt_bufnr)

                local event = entry.value
                local lines = { event.summary or "(no title)", "" }

                if event.start then
                  table.insert(lines, "Start: " .. (event.start.dateTime or event.start.date or ""))
                end
                if event["end"] then
                  table.insert(lines, "End:   " .. (event["end"].dateTime or event["end"].date or ""))
                end
                if event.location then
                  table.insert(lines, "Location: " .. event.location)
                end
                if event.description then
                  table.insert(lines, "")
                  table.insert(lines, event.description)
                end

                require("gws.buffer").create_readonly_buffer(
                  "[gws-event://" .. (event.id or ""):sub(1, 12) .. "]",
                  table.concat(lines, "\n"),
                  "markdown"
                )
              end)

              local km = cfg.keymaps
              map({ "i", "n" }, km.calendar_create, function()
                gws_actions.create_event(prompt_bufnr)
              end)

              -- Toggle view
              map({ "i", "n" }, km.calendar_toggle_view, function()
                actions.close(prompt_bufnr)
                local next_view = current_view == "today" and "week" or "today"
                open_calendar(next_view)
              end)

              return true
            end,
          })
          :find()
      end)
    end

    open_calendar(view)
  end)
end

return M
