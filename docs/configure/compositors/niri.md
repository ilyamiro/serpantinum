---
sidebar_position: 2
title: Niri
sidebar_label: Niri
slug: /configure/compositors/niri
---

# Niri

Configuration is stored in `~/.config/niri`. The main file is `config.kdl`, which includes files from the `config/` directory:

- `env.kdl` - environment variables
- `input.kdl` - keyboard layout, touchpad, and mouse settings
- `output.kdl` - display and resolution setup
- `layout.kdl` - gaps, column width, and border settings
- `autostart.kdl` - startup processes
- `keybinds.kdl` - keybindings for compositor actions and shell controls

## Autostart

The shell daemon is launched from `config/autostart.kdl`:

```kdl
spawn-at-startup "serpantinumd" "start"
```

`serpantinumd start` also starts the [audio engine](/audio). The shell keeps the clipboard history through [serpantinum-core](/core#clipboard), so no `wl-paste` or cliphist watcher is needed. When you update, the two cliphist lines older versions put here are removed once, with a `.pre-clipboard.bak` copy of the file kept next to it.

## Keybindings

Shell overlays and controls are bound in `config/keybinds.kdl` using `spawn "serpantinum" "msg" "toggle" "<module>"`:

- `launcher` - application launcher (`Mod+D`)
- `system` - system control panel (`Mod+B`)
- `clipboard` - clipboard history (`Mod+C`)
- `music` - media player (`Mod+M`)
- `wallpaper` - wallpaper selector (`Mod+W`)
- `calendar` - calendar popout (`Mod+S`)
- `network` - network connections (`Mod+N`)
- `volume` - audio popout (`Mod+V`)
- `settings` - cheat sheet for keybindings (`Mod+H`)

Workspace switching is routed through the shell to update bar indicators:

```kdl
Mod+1 { spawn "serpantinum" "msg" "workspace" "1"; }
Mod+2 { spawn "serpantinum" "msg" "workspace" "2"; }
// ...
Mod+Shift+1 { spawn "serpantinum" "msg" "workspace" "1" "move"; }
```

Quick utility actions:
- Lock screen: `Mod+L { spawn "serpantinum" "lock"; }`
- Reload shell: `Mod+R { spawn "serpantinum" "reload"; }`
- Bar autohide: `Mod+A { spawn "serpantinum" "msg" "bar" "autohide"; }`
- Screenshots: `Print { spawn "serpantinum" "screenshot"; }` (add `--edit` or `--full`)
- Brightness: `XF86MonBrightnessDown` and `XF86MonBrightnessUp`
- Volume: `XF86AudioLowerVolume`, `XF86AudioRaiseVolume`, and `XF86AudioMute`
