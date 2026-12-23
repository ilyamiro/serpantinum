---
sidebar_position: 2
title: Serpantinum daemon
sidebar_label: Serpantinum daemon
slug: /cli/daemon
---

# Serpantinum daemon

`serpantinumd` is the background service daemon for the desktop shell.

## Options

- `-v, --verbose`: Enable verbose logging output.
- `--vulkan`: Render the shell with Vulkan instead of OpenGL. See [Vulkan renderer](#vulkan-renderer).
- `-V, --version`: Print installed version and exit.
- `-h, --help`: Show usage help and exit.

## Commands

### `start`

- `serpantinumd start`: Start the desktop shell and background services, including the [audio engine](/audio) (default command).

### `stop`

- `serpantinumd stop`: Stop the running daemon and all background shell processes (`serpantinum-core screentime track`, `quickshell`).

### `status`

- `serpantinumd status`: Check whether the daemon is currently running (exit code 0 if running, 1 if stopped).

## Vulkan renderer

The shell renders with OpenGL by default. Pass `--vulkan` to render it with Vulkan instead, which can use less memory on some systems:

```bash
serpantinumd --vulkan start
```

To keep it across logins, add the flag to your autostart line, for example `spawn-at-startup "serpantinumd" "--vulkan" "start"` on Niri. With the [Home Manager module](/installation/nixos/home-manager), set `programs.serpantinum.vulkan = true;`.

- Your GPU driver needs working Vulkan support (Mesa RADV or ANV, or the proprietary NVIDIA driver).
- On laptops with an NVIDIA GPU next to an integrated one, the NVIDIA Vulkan driver is hidden from the shell so the dedicated GPU stays asleep.
- Apps launched from the shell keep their own default renderer.
- If the shell freezes or stops redrawing with Vulkan (for example after the screen turns off or behind fullscreen windows), drop the flag to go back to OpenGL.

## Autostart

Compositor autostart examples:

- Hyprland (`config/autostart.lua`): `hl.exec_cmd("serpantinumd start")`
- Niri (`config/autostart.kdl`): `spawn-at-startup "serpantinumd" "start"`
- Sway (`configDir/autostart`): `exec serpantinumd start`
- Mango (`config/autostart.conf`): `exec_once=serpantinumd start`
- Umbriel (`config/autostart.toml`): `autostart = [..., "serpantinumd start"]`
