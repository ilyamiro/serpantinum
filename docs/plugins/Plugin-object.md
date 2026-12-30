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
| `notify(summary, body, options)` | Sends a [notification](#notify), with buttons if you like. |
| `openUrl(url)` | Opens a link or file with the default app. |
| `log.info(text)`, `log.warn`, `log.error` | Writes to the plugin's log. |
| `logText()` | The last 500 log lines. |
| `windows.open(id)`, `close`, `toggle`, `isOpen` | Your [windows](./Windows.md). |
| `popups.open(id, anchor)`, `close(id)`, `toggle(id, anchor)` | Your [popups](./Popups.md). Leave `anchor` out. |
| `settingsTabs.open(id)` | Opens one of your [settings tabs](./Settings-tabs.md). |
| `osd.show(options)`, `osd.hide()` | Shows something in the [on-screen display](./On-screen-display.md). |
| `shell` | What the shell is doing, and its windows. See [Shell state](./Shell-state.md). |

### `notify`

`plugin.notify(summary, body, options)`

| Option | Meaning |
| --- | --- |
| `icon` | The name of an icon, or a path. |
| `buttons` | A list of `{ text, onClicked }`. |

```qml
plugin.notify("Backup finished", "12 files", {
    icon: "document-save",
    buttons: [
        { text: plugin.t("show", "Show"), onClicked: () => plugin.windows.open("files") },
        { text: plugin.t("undo", "Undo"), onClicked: () => root.undo() }
    ]
})
```

- People see the buttons when they open the notification with its arrow. A click on the notification itself does the same as the first button, so put the most useful one first.
- A notification can be answered once. It goes away with the click.
- The buttons do nothing any more after your plugin was reloaded or turned off, or the shell was restarted. Do not make them the only way to do something important.
- Buttons need Serpantinum 2.8.3. Older versions show the notification without them.

## Permissions

| Member | Meaning |
| --- | --- |
| `permissions.has(id)` | Whether you have the permission. |
| `permissions.granted`, `grantedList` | All you have. |

Without a permission, the matching member below is `null` and the functions return `false`, or `null` for `run`. The user can switch a permission off while the plugin runs, so check:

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

For a program that does one thing and ends. For live output, input or stopping it, use [`run`](#run-exec).

`plugin.exec(argv, callback, options)` runs a program. `argv` is a list, such as `["uname", "-r"]`. No shell is involved. The callback gets `(exitCode, stdout, stderr)`.

- If the program is not installed, `exitCode` is `-1`, and the log says so.
- `options.timeout` stops it after that many milliseconds. `exitCode` is then `-2`. Older versions than 2.8.3 ignore it.
- A program that waits for input never ends. Use [`run`](#run-exec) for one that reads it.
- Without the permission `exec` returns `false` and the callback never comes. Do not wait for it:

```qml
loading = plugin.exec(["checkupdates"], (code, out) => {
    loading = false;
});
```

- The program is stopped when your plugin is turned off or the shell restarts. What it leaves in the background is stopped too, as soon as it prints something.
- To start an app or anything else that has to go on, use `Quickshell.execDetached(argv)` from `import Quickshell`. Check `plugin.permissions.has("exec")` first.
- Name every program under [`programs`](./Manifest.md#programs) in the manifest, so that people see which one is missing.

### `run` (`exec`)

`plugin.run(argv, options)` runs a program that goes on for a while, tells you what it prints as it happens, and lets you write to it and stop it. It returns the running job, or `null` without the permission. It needs Serpantinum 2.8.3.

| Option | Meaning |
| --- | --- |
| `onLine(line)` | Called for each line it prints. |
| `onErrorLine(line)` | Called for each line of its error output. |
| `onExit(exitCode, stdout, stderr)` | Called once when it ended. |
| `timeout` | Stops it after that many milliseconds. |
| `input` | A text to send to it. `true` keeps its input open, for `write`. Without either, the program finds its input empty. |

| Job | Meaning |
| --- | --- |
| `running` | Whether it is still running. Updates on its own. |
| `write(text)` | Sends text to it. Needs `input: true`. Add `"\n"` to end a line. |
| `stop()` | Stops it. None of the functions above is called after that. |

```qml
PluginMain {
    id: root

    property var job: null
    property int percent: 0

    function download(url) {
        job = plugin.run(["curl", "-#", "-o", plugin.cacheDir + "/file", url], {
            onErrorLine: line => plugin.log.info(line),
            onExit: code => { if (code !== 0) plugin.notify("Download failed") }
        });
    }

    Ipc {
        function cancel() {
            if (root.job) root.job.stop();
        }
    }
}
```

- `exitCode` is `-1` when the program is not installed. It is `-2` when it was stopped by `timeout`, or because the user switched off the permission.
- `stdout` is empty when there is `onLine`, and `stderr` when there is `onErrorLine`. Those lines were already yours.
- A program that ignores being stopped is killed after 3 seconds.
- Keep the job in a property if you want to stop it later or show `running`. The program itself goes on without it, until it ends or your plugin is turned off.
- Many programs hold their output back when they do not write to a terminal. Look for an option such as `--line-buffered`, or `-u` for Python.
- Prefer this to `Process` from `Quickshell.Io`. A `Process` does not stop when the permission is switched off, and says nothing in your log.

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
| `apps` | The apps that play sound (PipeWire nodes). Since 2.8.3. |
| `setVolume(value)`, `toggleMute()` | Controls. |

### `brightness` (`brightness`)

Since 2.8.3.

| Member | Meaning |
| --- | --- |
| `available` | Whether the brightness of a screen can be changed. |
| `value` | Percent. |
| `set(percent)` | Changes it. |

### `system` (`system`)

| Member | Meaning |
| --- | --- |
| `cpu`, `ram`, `disk` | Percent used. |
| `ramGb` | Memory used in GB. |
| `temp` | Temperature in °C. |
| `netRx`, `netTx` | Bytes per second received and sent. |
| `uptime` | Seconds since boot. |
| `hostname` | Computer name. |
| `username` | Login name. Since 2.8.3. |
| `avatar` | Path of the user's picture, or empty. Since 2.8.3. |
| `battery` | Percent, or `-1` with no battery. |
| `charging` | Charging or full. |

### `network` (`network`)

`connected`, `wifiEnabled`, `ssid`, `bluetoothEnabled`.

### `weather` (`weather`)

| Member | Meaning |
| --- | --- |
| `ready` | Data has arrived. |
| `loading` | It is being fetched because someone asked for it. Since 2.8.3. |
| `temperature` | Text with the unit. |
| `condition` | Short text, translated. |
| `icon` | A glyph. |
| `code` | WMO weather code. |
| `data`, `forecast` | The raw data the shell uses. Its shape can change. |
| `refresh()` | Fetches it again. The shell does this on its own, so only call it for a button. Since 2.8.3. |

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

| Member | Meaning |
| --- | --- |
| `setPreset(name)` | Switches to a theme preset. |
| `setMatugen(on)` | Turns the Matugen colours on or off. |
| `setIcons(theme)` | Shows the icons of this theme in the shell right away: launcher, dock, notifications and menus. Newer than 2.8.3. |

`theme` is the name of the folder of an [icon theme](https://specifications.freedesktop.org/icon-theme-spec/latest/), such as `Papirus`. An empty text brings back the icons the shell started with. It only changes the shell and lasts until the shell restarts, so call it again when your plugin starts. Other apps follow the icon theme in gsettings, GTK and Qt, which your plugin has to set itself. In older versions the function is missing, so check for it:

```qml
if (plugin.themeControl && plugin.themeControl.setIcons) plugin.themeControl.setIcons("Papirus");
```

### `power` (`power`)

`lock()`, `suspend()`, `reboot()`, `poweroff()`, `logout()`. They act at once, so ask the user first.

### `shellSettings` (`shell-settings`)

`get(key, fallback)` and `set(key, value)` for any shell setting, such as `"bar.position"`.
