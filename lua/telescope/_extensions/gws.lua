-- Telescope extension registration for gws.nvim
local telescope = require("telescope")

return telescope.register_extension({
  setup = function(ext_config)
    -- Extension-specific setup (merged into gws config via gws.setup)
  end,
  exports = {
    drive = function(opts)
      require("telescope._extensions.gws.drive").picker(opts)
    end,
    docs = function(opts)
      require("telescope._extensions.gws.docs").picker(opts)
    end,
    sheets = function(opts)
      require("telescope._extensions.gws.sheets").picker(opts)
    end,
    calendar = function(opts)
      require("telescope._extensions.gws.calendar").picker(opts)
    end,
  },
})
