# gws.nvim

Google Workspace CLI integration for Neovim. Browse Drive, edit Docs & Sheets, and view Calendar — all from telescope.nvim.

## Requirements

- Neovim >= 0.10
- [telescope.nvim](https://github.com/nvim-telescope/telescope.nvim)
- [Google Workspace CLI (gws)](https://github.com/googleworkspace/cli)

## Installation

### lazy.nvim

```lua
{
  "shin1ohno/gws.nvim",
  dependencies = { "nvim-telescope/telescope.nvim" },
  config = function()
    require("gws").setup()
    require("telescope").load_extension("gws")
  end,
}
```

### Neo-tree Integration (optional)

Add the gdrive source to your neo-tree config:

```lua
require("neo-tree").setup({
  sources = { "filesystem", "buffers", "git_status", "neo-tree.sources.gdrive" },
})
```

Open with `:Neotree gdrive`.

**Keybindings in Drive tree:**

| Key | Action |
|-----|--------|
| `<CR>` / `o` | Open file / toggle folder |
| `d` | Download to cwd |
| `D` | Delete (with confirmation) |
| `r` | Rename |
| `a` | Create folder |
| `u` | Upload file |
| `R` | Refresh |
| `y` | Copy file ID |
| `gx` | Open in browser |

## Setup

```bash
# Install gws CLI
npm install -g @googleworkspace/cli

# Authenticate (one-time)
gws auth setup
gws auth login
```

## Usage

### Commands

| Command | Description |
|---------|-------------|
| `:Gws` | Service selection menu |
| `:GwsDrive [folder_id]` | Browse Google Drive |
| `:GwsDocs [file_id]` | Browse or open Google Docs |
| `:GwsSheets [spreadsheet_id]` | Browse or open Spreadsheets |
| `:GwsCalendar [today\|week\|N]` | Calendar agenda |
| `:GwsAuth` | Check auth status |

### Telescope Pickers

```vim
:Telescope gws drive
:Telescope gws docs
:Telescope gws sheets
:Telescope gws calendar
```

### Drive Keybindings

| Key | Action |
|-----|--------|
| `<CR>` | Enter folder / open file |
| `<BS>` | Go up to parent folder |
| `<C-d>` | Download file |
| `<C-u>` | Upload file |
| `<C-m>` | Create folder |
| `<C-x>` | Delete file |
| `<C-r>` | Rename file |

### Calendar Keybindings

| Key | Action |
|-----|--------|
| `<CR>` | View event details |
| `<C-n>` | Create new event |
| `<C-w>` | Toggle today/week view |

### Docs & Sheets Editing

Google Docs open as markdown buffers. Spreadsheets open as TSV. Save with `:w` to push changes back.

## Configuration

```lua
require("gws").setup({
  gws_path = "gws",
  drive = { page_size = 50, show_trashed = false },
  docs = { export_mime = "text/markdown" },
  sheets = { default_range = "Sheet1", separator = "\t" },
  calendar = { default_view = "today", timezone = nil },
  cache = { ttl = 30 },
  telescope = { theme = nil },
})
```

## Known Limitations

- **Docs**: Push converts markdown to rich text (headings, bold, italic, links, lists, code). Images and complex layouts are not preserved
- **Sheets**: TSV-based editing, no custom grid UI
- **Drive**: Picker-based navigation (not a persistent tree view)

## License

MIT
