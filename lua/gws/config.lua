-- Configuration management with defaults
local M = {}

---@type table
local current_config = nil

local defaults = {
  gws_path = "gws",

  drive = {
    page_size = 50,
    show_trashed = false,
    order_by = "folder,name",
  },

  docs = {
    export_mime = "text/markdown",
  },

  sheets = {
    default_range = "Sheet1",
    separator = "\t",
  },

  calendar = {
    default_view = "today",
    calendar_id = nil,
    timezone = nil,
  },

  cache = {
    ttl = 30,
    enabled = true,
  },

  telescope = {
    theme = nil,
  },

  keymaps = {
    drive_enter = "<CR>",
    drive_download = "<C-d>",
    drive_delete = "<C-x>",
    drive_upload = "<C-u>",
    drive_mkdir = "<C-m>",
    drive_go_up = "<BS>",
    drive_rename = "<C-r>",
    calendar_create = "<C-n>",
    calendar_toggle_view = "<C-w>",
  },
}

--- Setup configuration by merging user opts with defaults
---@param opts? table
function M.setup(opts)
  current_config = vim.tbl_deep_extend("force", defaults, opts or {})
end

--- Get current configuration
---@return table
function M.get()
  if not current_config then
    M.setup({})
  end
  return current_config
end

return M
