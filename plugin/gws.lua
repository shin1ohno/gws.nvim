-- Lazy-load: commands are registered in gws.setup()
-- This file ensures the plugin is discoverable by plugin managers
if vim.g.loaded_gws then
  return
end
vim.g.loaded_gws = true
