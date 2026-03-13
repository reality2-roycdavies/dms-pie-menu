# Pie Menu for DankMaterialShell

A radial app launcher plugin for DMS that displays your pinned dock apps in a circular pie menu.

## Features

- Circular pie menu showing all pinned dock apps
- Smooth appear/hover animations with accent color highlighting
- App icons with labels and tooltips
- Click to launch, click outside or Escape to dismiss
- Full-screen overlay with dimmed background
- Configurable icon size, spacing, and animation speed
- Control Center toggle
- Adapts to DMS theme colors

## Installation

```bash
cp -r dms-pie-menu ~/.config/DankMaterialShell/plugins/pieMenu
```

Then in DMS Settings > Plugins > Scan for Plugins > enable Pie Menu.

## Usage

- Click the pie menu icon in the DankBar to open the popout, then "Show Pie Menu"
- Or bind `dms ipc call plugins action pieMenu show` to a keyboard shortcut in niri
- Click an app slice to launch it
- Click outside the menu or press Escape to close

## Configuration

Access settings through DMS Settings > Plugins > Pie Menu.

| Setting | Default | Description |
|---------|---------|-------------|
| Icon Size | 48px | Size of app icons |
| Icon Spacing | 80px | Spacing between icons on the circle |
| Show App Labels | On | Show app names below icons |
| Dimmed Background | On | Dim the screen behind the menu |
| Animation Speed | 15% | Speed of hover/appear animations |

## How It Works

The plugin reads your pinned apps from `SessionData.pinnedApps` (the same list as your DMS dock). It creates a full-screen layer shell overlay with a Canvas-rendered circular menu. Each slice represents one app, with icons positioned using trigonometry. Clicking a slice launches the app via `SessionService.launchDesktopEntry()`.

## Requirements

- DankMaterialShell >= 1.2.0
- Pinned apps in your DMS dock

## License

MIT
