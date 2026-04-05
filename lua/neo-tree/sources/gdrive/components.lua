-- Neo-tree Google Drive custom rendering components
local highlights = require("neo-tree.ui.highlights")

local M = {}

--- Custom icon component using Drive mime type icons
function M.gdrive_icon(config, node, state)
  local icon = ""
  local hl = highlights.FILE_ICON

  if node.extra then
    icon = node.extra.icon or icon
    if node.extra.icon_hl then
      hl = node.extra.icon_hl
    end
  end

  if node.type == "directory" then
    if node:is_expanded() then
      icon = ""
    else
      icon = ""
    end
    hl = highlights.DIRECTORY_ICON
  end

  return {
    text = icon .. " ",
    highlight = hl,
  }
end

--- Modified time component
function M.gdrive_modified(config, node, state)
  if not node.extra or not node.extra.modified_time then
    return { text = "" }
  end

  local date = node.extra.modified_time:match("^(%d%d%d%d%-%d%d%-%d%d)") or ""
  return {
    text = "  " .. date,
    highlight = highlights.DIM_TEXT,
  }
end

return M
