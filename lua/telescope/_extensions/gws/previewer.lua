-- Custom previewers for gws telescope pickers
local previewers = require("telescope.previewers")
local preview = require("gws.preview")

local M = {}

--- Drive file previewer with async content loading
function M.drive_previewer()
  return previewers.new_buffer_previewer({
    title = "Preview",
    define_preview = function(self, entry)
      local file = entry.value
      local bufnr = self.state.bufnr

      -- Show metadata immediately
      local meta_lines = preview.format_metadata(file)
      table.insert(meta_lines, "")
      table.insert(meta_lines, "Loading content...")
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, meta_lines)

      -- Fetch content asynchronously
      preview.fetch_content(file.id, file.mimeType or "", function(content_lines, filetype)
        -- Check buffer is still valid (user may have moved to another entry)
        if not vim.api.nvim_buf_is_valid(bufnr) then
          return
        end

        local lines = preview.format_metadata(file)
        table.insert(lines, "")
        table.insert(lines, string.rep("─", 40))
        table.insert(lines, "")
        for _, line in ipairs(content_lines) do
          table.insert(lines, line)
        end

        vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)

        -- Apply filetype for syntax highlighting on content portion
        if filetype == "markdown" then
          vim.api.nvim_set_option_value("filetype", "markdown", { buf = bufnr })
        end
      end)
    end,
  })
end

--- Calendar event detail previewer
function M.calendar_previewer()
  return previewers.new_buffer_previewer({
    title = "Event Details",
    define_preview = function(self, entry)
      local event = entry.value
      local lines = {
        event.summary or "(no title)",
        string.rep("─", 40),
        "",
      }

      if event.start then
        local start_str = event.start.dateTime or event.start.date or ""
        table.insert(lines, "Start:    " .. start_str)
      end
      if event["end"] then
        local end_str = event["end"].dateTime or event["end"].date or ""
        table.insert(lines, "End:      " .. end_str)
      end

      if event.location then
        table.insert(lines, "Location: " .. event.location)
      end

      if event.attendees and #event.attendees > 0 then
        table.insert(lines, "")
        table.insert(lines, "Attendees:")
        for _, attendee in ipairs(event.attendees) do
          local status = attendee.responseStatus or "unknown"
          table.insert(lines, ("  - %s (%s)"):format(attendee.email or "", status))
        end
      end

      if event.conferenceData and event.conferenceData.entryPoints then
        table.insert(lines, "")
        for _, ep in ipairs(event.conferenceData.entryPoints) do
          if ep.uri then
            table.insert(lines, "Meet:     " .. ep.uri)
          end
        end
      end

      if event.description then
        table.insert(lines, "")
        table.insert(lines, string.rep("─", 40))
        table.insert(lines, "")
        for line in event.description:gmatch("[^\n]+") do
          table.insert(lines, line)
        end
      end

      vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, lines)
    end,
  })
end

return M
