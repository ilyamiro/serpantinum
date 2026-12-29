---
sidebar_position: 16
title: The plugin object
sidebar_label: The plugin object
slug: /plugins/plugin-object
---

# The plugin object

`plugin` is what the shell hands to every plugin file.

## About the plugin

| Member | Meaning |
| --- | --- |
| `id`, `pluginId` | The id. |
| `name`, `version` | From the manifest, translated. |
| `manifest` | The whole manifest. |
| `path`, `rootPath` | Folder the plugin was loaded from. |
| `dir` | The same as a `file://` address ending in `/`. Use it for images: `plugin.dir + "cat.png"`. |
| `dataDir` | Folder for files you want to keep. It exists before your code runs. |
| `cacheDir` | Folder for files you can fetch again. |
| `runDir` | Folder for files that may go at reboot. |
| `logPath` | The log file. |
| `main` | Your [`PluginMain`](./IPC.md), or `null`. |

A linked plugin runs from a copy of your folder, so do not save files into `path`.

## Settings and texts

| Member | Meaning |
| --- | --- |
| `setting(key, fallback)` | The saved value, else the manifest default, else `fallback`. |
| `setSetting(key, value)` | Saves a value. You can store your own keys too. |
| `settings` | The saved values only, without defaults. |
| `settingDefaults` | Defaults from the manifest list. |
| `t(key, fallback)` | A translated text. |
| `s(value)` | Passes a pixel size through the shell's scaling. |
| `theme` | [Theme colours](./SDK.md#theme-colours). |

## Actions

These need no permission.

| Member | Meaning |
| --- | --- |
| `notify(summary, body, options)` | Sends a notification. `options.icon` sets its icon. |
| `openUrl(url)` | Opens a link or file with the default app. |
| `log.info(text)`, `log.warn`, `log.error` | Writes to the plugin's log. |
| `logText()` | The last 500 log lines. |
| `windows.open(id)`, `close`, `toggle`, `isOpen` | Your [windows](./Windows.md). |
| `popups.open(id, anchor)`, `close(id)`, `toggle(id, anchor)` | Your [popups](./Popups.md). Leave `anchor` out. |
| `settingsTabs.open(id)` | Opens one of your [settings tabs](./Settings-tabs.md). |
| `osd.show(options)`, `osd.hide()` | Shows something in the [on-screen display](./On-screen-display.md). |

## Permissions

| Member | Meaning |
| --- | --- |
| `permissions.has(id)` | Whether you have the permission. |
| `permissions.granted`, `grantedList` | All you have. |

Without a permission, the matching member below is `null` and the functions return `false`. The user can switch a permission off while the plugin runs, so check:

```qml
PluginText {
    text: plugin.system ? plugin.system.cpu + "%" : "-"
}
```

## Needing a permission

### `fetch` (`network`)

`plugin.fetch(url, options, callback)`

| Option | Default |
| --- | --- |
| `method` | `"GET"` |
| `headers` | none |
| `body` | none |
| `timeout` | 15000 ms |

The callback gets `(status, text, json)`. `status` is `0` when the request failed or timed out. `json` is `null` when the text is not JSON.

### `exec` (`exec`)

`plugin.exec(argv, callback)` runs a program. `argv` is a list, such as `["uname", "-r"]`. No shell is involved. The callback gets `(exitCode, stdout, stderr)`.

- If the program is not installed, `exitCode` is `-1`.
- Without the permission `exec` returns `false` and the callback never comes. Do not wait for it:

```qml
loading = plugin.exec(["checkupdates"], (code, out) => {
    loading = false;
});
```

- The program is stopped when your plugin is turned off or the shell restarts. What it leaves in the background is stopped too, as soon as it prints something.
- To start an app or anything else that has to go on, use `Quickshell.execDetached(argv)` from `import Quickshell`. Check `plugin.permissions.has("exec")` first.

### `ipcCall` (`ipc`)

`plugin.ipcCall(target, method, args, callback)`. The callback gets `(ok, output)`. `ok` is false when the target or the method does not exist, or the number of arguments is wrong.

### `media` (`media`)

| Member | Meaning |
| --- | --- |
| `title`, `artist`, `album`, `artUrl` | The current track. |
| `playing` | Whether it plays. |
| `position`, `length` | Seconds. |
| `active`, `players` | The current player and all players. |
| `playPause()`, `next()`, `previous()`, `seek(seconds)` | Controls. |

### `audio` (`audio`)

| Member | Meaning |
| --- | --- |
| `volume` | 0 to 1.5, where 1 is 100%. |
| `muted` | Whether the output is muted. |
| `sink`, `sinks`, `sources` | Default output, all outputs, all inputs (PipeWire nodes). |
| `setVolume(value)`, `toggleMute()` | Controls. |

### `system` (`system`)

| Member | Meaning |
| --- | --- |
| `cpu`, `ram`, `disk` | Percent used. |
| `ramGb` | Memory used in GB. |
| `temp` | Temperature in °C. |
| `netRx`, `netTx` | Bytes per second received and sent. |
| `uptime` | Seconds since boot. |
| `hostname` | Computer name. |
| `battery` | Percent, or `-1` with no battery. |
| `charging` | Charging or full. |

### `network` (`network`)

`connected`, `wifiEnabled`, `ssid`, `bluetoothEnabled`.

### `weather` (`weather`)

| Member | Meaning |
| --- | --- |
| `ready` | Data has arrived. |
| `temperature` | Text with the unit. |
| `condition` | Short text, translated. |
| `icon` | A glyph. |
| `code` | WMO weather code. |
| `data`, `forecast` | The raw data the shell uses. Its shape can change. |

### `location` (`location`)

`latitude`, `longitude`, `city`, `region`, `country`, `timezone`.

### `compositor` (`compositor`)

| Member | Meaning |
| --- | --- |
| `name` | `hyprland`, `niri`, `sway`, `mango` or `umbriel`. |
| `windows` | List of `{ id, appId, title, workspace, workspaceLabel, output, focused }`. |
| `focusedWindow` | One of them, or `null`. |
| `workspaces` | Workspaces that have windows: `{ id, label, windows }`. Ids start at 0. |
| `activeWorkspace` | Workspace of the focused window, or `-1`. |
| `keyboardLayout` | Current layout. |
| `focusWorkspace(id)`, `focusWindow(id)` | Switching. |

### `notifications` (`notifications`)

| Member | Meaning |
| --- | --- |
| `list`, `model`, `count` | The history, newest first. Items have `appName`, `summary`, `body`, `timestamp`, `urgency`. |
| `dnd`, `setDnd(on)` | Do not disturb. |
| `clear()` | Clears all. |

### `clipboard` (`clipboard`)

| Member | Meaning |
| --- | --- |
| `list(offset, limit, callback)` | A page of the history: `{ id, content, type, pinned }`. `type` is `text` or `image`, and for images `content` is a file path. The callback gets `null` on failure. |
| `copy(text)` | Copies text. |

### `wallpaper` (`wallpaper`)

`current` is the path of a current wallpaper. `set(path)` sets it on all screens.

### `themeControl` (`theme-control`)

`setPreset(name)`, `setMatugen(on)`.

### `power` (`power`)

`lock()`, `suspend()`, `reboot()`, `poweroff()`, `logout()`. They act at once, so ask the user first.

### `shellSettings` (`shell-settings`)

`get(key, fallback)` and `set(key, value)` for any shell setting, such as `"bar.position"`.
