-- gws.nvim: Google Workspace CLI integration for Neovim
local M = {}

local config = require("gws.config")

--- Setup gws.nvim with user configuration
---@param opts? table
function M.setup(opts)
  config.setup(opts)

  -- Register user commands
  local cmd = vim.api.nvim_create_user_command

  cmd("Gws", function()
    vim.ui.select({ "Drive", "Docs", "Sheets", "Calendar", "Auth" }, {
      prompt = "Google Workspace",
    }, function(choice)
      if choice == "Drive" then
        M.drive_browse()
      elseif choice == "Docs" then
        M.docs_browse()
      elseif choice == "Sheets" then
        M.sheets_browse()
      elseif choice == "Calendar" then
        M.calendar_agenda()
      elseif choice == "Auth" then
        M.auth_status()
      end
    end)
  end, { desc = "Google Workspace" })

  cmd("GwsDrive", function(args)
    M.drive_browse({ folder_id = args.fargs[1] })
  end, { nargs = "?", desc = "Browse Google Drive" })

  cmd("GwsDocs", function(args)
    if args.fargs[1] then
      M.doc_open(args.fargs[1])
    else
      M.docs_browse()
    end
  end, { nargs = "?", desc = "Open or browse Google Docs" })

  cmd("GwsSheets", function(args)
    if args.fargs[1] then
      M.sheet_open(args.fargs[1])
    else
      M.sheets_browse()
    end
  end, { nargs = "?", desc = "Open or browse Google Sheets" })

  cmd("GwsCalendar", function(args)
    M.calendar_agenda({ view = args.fargs[1] })
  end, { nargs = "?", desc = "Google Calendar agenda" })

  cmd("GwsAuth", function()
    M.auth_status()
  end, { desc = "Google Workspace auth status" })
end

--- Browse Google Drive
function M.drive_browse(opts)
  require("telescope").extensions.gws.drive(opts or {})
end

--- Browse Google Docs (filtered Drive listing)
function M.docs_browse(opts)
  require("telescope").extensions.gws.docs(opts or {})
end

--- Open a specific Google Doc by ID
function M.doc_open(file_id)
  require("gws.docs").open(file_id)
end

--- Browse Google Sheets (filtered Drive listing)
function M.sheets_browse(opts)
  require("telescope").extensions.gws.sheets(opts or {})
end

--- Open a specific Spreadsheet by ID
function M.sheet_open(spreadsheet_id, range)
  require("gws.sheets").open(spreadsheet_id, range)
end

--- Show Calendar agenda
function M.calendar_agenda(opts)
  require("telescope").extensions.gws.calendar(opts or {})
end

--- Check and display auth status
function M.auth_status()
  require("gws.auth").check(function(result)
    if result.authenticated then
      vim.notify("[gws.nvim] Authenticated", vim.log.levels.INFO)
    else
      vim.notify("[gws.nvim] Not authenticated", vim.log.levels.WARN)
      require("gws.auth").ensure(function() end)
    end
  end)
end

return M
