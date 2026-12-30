---
sidebar_position: 17
title: Permissions
sidebar_label: Permissions
slug: /plugins/permissions
---

# Permissions

A plugin lists what it uses in `permissions` in its [manifest](./Manifest.md):

```json
"permissions": ["media", "notifications"]
```

The user sees the list before installing and can switch each one off. If an update adds a permission, the user is asked again before it is installed.

:::warning[Permissions are not a sandbox]
They give you the shell's ready-made helpers and tell the user what to expect. A plugin is still code with your user rights and can reach things without them. Read [who to trust](./Overview.md#can-i-trust-a-plugin).
:::

| Id | Shown to users as | Gives |
| --- | --- | --- |
| `media` | See the current track and control playback | [`plugin.media`](./Plugin-object.md#media-media) |
| `audio` | Read and change the volume and see audio devices | [`plugin.audio`](./Plugin-object.md#audio-audio) |
| `brightness` | See and change the screen brightness | [`plugin.brightness`](./Plugin-object.md#brightness-brightness) |
| `system` | Read CPU, memory, temperature, disk and battery state | [`plugin.system`](./Plugin-object.md#system-system) |
| `network` | See network state and make internet requests | [`plugin.network`](./Plugin-object.md#network-network), [`plugin.fetch`](./Plugin-object.md#fetch-network) |
| `weather` | Read the current weather | [`plugin.weather`](./Plugin-object.md#weather-weather) |
| `location` | Read your approximate location | [`plugin.location`](./Plugin-object.md#location-location) |
| `compositor` | See windows and workspaces and switch between them | [`plugin.compositor`](./Plugin-object.md#compositor-compositor) |
| `notifications` | Read, clear and mute notifications | [`plugin.notifications`](./Plugin-object.md#notifications-notifications) |
| `clipboard` | Read the clipboard history and copy text | [`plugin.clipboard`](./Plugin-object.md#clipboard-clipboard) |
| `wallpaper` | See and change the wallpaper | [`plugin.wallpaper`](./Plugin-object.md#wallpaper-wallpaper) |
| `theme-control` | Switch theme presets, the Matugen colors and the icons in the shell | [`plugin.themeControl`](./Plugin-object.md#themecontrol-theme-control) |
| `power` | Lock, suspend, restart, power off and log out | [`plugin.power`](./Plugin-object.md#power-power) |
| `shell-settings` | Read and change the global shell settings | [`plugin.shellSettings`](./Plugin-object.md#shellsettings-shell-settings) |
| `ipc` | Call other IPC targets of the shell | [`plugin.ipcCall`](./Plugin-object.md#ipccall-ipc) |
| `exec` | Run any program with your user rights | [`plugin.exec`](./Plugin-object.md#exec-exec), [`plugin.run`](./Plugin-object.md#run-exec) |

Ask only for what you use. Sending notifications, opening links, your own settings, windows and popups, and the [shell state](./Shell-state.md) need no permission.

With `exec`, also list the [programs](./Manifest.md#programs) you run. The user sees them next to the permissions.

An unknown id is shown to the user as **Unknown permission** and gives nothing. The same goes for `brightness` before Serpantinum 2.8.3.
