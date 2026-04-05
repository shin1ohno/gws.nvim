-- Custom previewers for gws telescope pickers
local previewers = require("telescope.previewers")

local M = {}

--- Drive file metadata previewer
function M.drive_previewer()
  return previewers.new_buffer_previewer({
    title = "File Info",
    define_preview = function(self, entry)
      local file = entry.value
      local lines = {
        "Name:     " .. (file.name or ""),
        "ID:       " .. (file.id or ""),
        "Type:     " .. (file.mimeType or ""),
        "Modified: " .. (file.modifiedTime or ""),
      }

      if file.size then
        local size_kb = tonumber(file.size) / 1024
        if size_kb > 1024 then
          table.insert(lines, ("Size:     %.1f MB"):format(size_kb / 1024))
        else
          table.insert(lines, ("Size:     %.1f KB"):format(size_kb))
        end
      end

      if file.webViewLink then
        table.insert(lines, "")
        table.insert(lines, "Link:     " .. file.webViewLink)
      end

      vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, lines)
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
        "Summary:  " .. (event.summary or "(no title)"),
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
        table.insert(lines, "Description:")
        for line in event.description:gmatch("[^\n]+") do
          table.insert(lines, "  " .. line)
        end
      end

      vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, lines)
    end,
  })
end

return M
