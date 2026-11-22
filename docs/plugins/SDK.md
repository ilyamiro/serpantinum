---
sidebar_position: 5
title: SDK
sidebar_label: SDK
slug: /plugins/sdk
---

# SDK

Plugins are written in QML against the `qs.sdk` module. Every type in it takes care of the shell side for you: theming, scaling, layer-shell setup and registration with the host.

```qml
import QtQuick
import qs.sdk
```

Every root type has a `plugin` property. The host sets it before the component finishes loading, so you can use `plugin.t(...)` or `plugin.settings` directly, without a null check. The [`plugin` context](#the-plugin-context) describes everything it offers.

The [manifest](./Manifest.md) says which files the shell loads and in which role. [Permissions](./Permissions.md) explains why some members of `plugin` can be `null`.

## Types

| Type | Role | Declared in the manifest as |
| --- | --- | --- |
| [`PluginMain`](#pluginmain) | Long-lived state, timers and IPC | `main` |
| [`BarFace`](#barface) | A bar module | `contributes.barModules[].face` |
| [`Widget`](#widget) | A desktop widget | `contributes.widgets[].variants.*.file` |
| [`PluginWindow`](#pluginwindow) | A layer-shell window | `contributes.windows[].file` |
| [`Popup`](#popup) | A popup next to the bar | `contributes.popups[].file` |
| [`LauncherProvider`](#launcherprovider) | Results in the launcher | `contributes.launcher[].file` |
| [`QuickActionTab`](#quickactiontab) | A tab in the quick actions panel | `contributes.quickActions[].file` |
| [`SettingsPage`](#settingspage) | The plugin's settings page | `contributes.settings` |
| [`Ipc`](#ipc) | Methods callable from the command line | declared inside `Main.qml` |

Menu items have no QML. They run an IPC method, open a window or open a popup, as the manifest says.

### PluginMain

The plugin's long-lived brain. The shell creates one instance when the plugin loads and destroys it when the plugin unloads. Other files reach it as `plugin.main`.

| Member | Description |
| --- | --- |
| `plugin` | The [context](#the-plugin-context). |
| `loaded()` | Signal. Emitted after the plugin's contributions are registered. |
| `unloading()` | Signal. Emitted just before the instance is destroyed. |

```qml
import QtQuick
import qs.sdk

PluginMain {
    id: root

    property int count: 0

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.count++
    }

    onUnloading: plugin.log.info("Bye")
}
```

### BarFace

The face of a bar module. Whatever you put inside it is centred and sizes the module, so you never set `implicitWidth` by hand.

| Member | Description |
| --- | --- |
| `plugin` | The context. |
| `variant` | The variant id chosen by the user, when the module declares variants. |
| `tooltip` | Tooltip text. |
| `padding` | Space around the content. Defaults to `s(12)`. |
| `barHeight` | Thickness of the bar. |
| `isVertical`, `isCompact`, `isPreview`, `barWindow` | Bar state from the base type. |
| `s(value)` | Scales a pixel value for the bar. |
| `clicked(mouse)` | Signal for the left and middle buttons. |
| `rightClicked(mouse)` | Signal for the right button. |
| `scrolled(delta)` | Signal for the mouse wheel, with the vertical angle delta. |
| `toggleWindow(id)` | Toggles one of the plugin's windows. |

You can still override `implicitWidth` or `targetLength` when you need a fixed size.

```qml
import QtQuick
import qs.sdk

BarFace {
    id: root

    onClicked: toggleWindow("panel")
    onScrolled: function(delta) { plugin.main.count += delta > 0 ? 1 : -1 }

    PluginText {
        text: plugin.main.count
        font.pixelSize: root.s(13)
    }
}
```

### Widget

A desktop widget. It fills the space the user gives it.

| Member | Description |
| --- | --- |
| `plugin` | The context. |
| `variant` | The variant id of this instance. |
| `previewMode` | `true` in pickers and previews. |
| `editing` | `true` while the widget editor is open. |
| `minWidth`, `minHeight` | Smallest size in pixels. Default 60 and 30. |
| `maxWidth`, `maxHeight` | Largest size in pixels. Default 2000 and 800. |
| `minAspect`, `maxAspect` | Smallest and largest width to height ratio. Default 0.2 and 20. |
| `isRound` | Forces a square shape. |

```qml
import QtQuick
import qs.sdk

Widget {
    minWidth: 160
    minHeight: 80

    PluginCard {
        anchors.fill: parent

        PluginText {
            anchors.centerIn: parent
            text: plugin.system ? Math.round(plugin.system.cpu) + "%" : "-"
        }
    }
}
```

### PluginWindow

A layer-shell window. It is a Quickshell `PanelWindow`, so `anchors`, `margins`, `implicitWidth`, `implicitHeight`, `screen` and `exclusiveZone` work as usual.

| Member | Description |
| --- | --- |
| `plugin` | The context. |
| `windowId` | The window's local id from the manifest. |
| `layer` | `"background"`, `"bottom"`, `"top"` (default) or `"overlay"`. |
| `keyboardFocus` | Takes keyboard focus on demand when `true`. |
| `close()` | Closes this window. |

The background is transparent and the layer-shell namespace is `serpantinum-plugin-<id>`. Draw your own surface, usually with `PluginCard`.

```qml
import QtQuick
import qs.sdk

PluginWindow {
    id: root

    anchors { top: true; right: true }
    margins { top: plugin.s(60); right: plugin.s(12) }
    implicitWidth: plugin.s(320)
    implicitHeight: plugin.s(160)

    PluginCard {
        anchors.fill: parent

        PluginButton {
            anchors.centerIn: parent
            text: plugin.t("close", "Close")
            onClicked: root.close()
        }
    }
}
```

### Popup

A popup that opens next to the bar like the network and volume popups. The manifest sets its size and anchor. The host gives it exactly that space.

| Member | Description |
| --- | --- |
| `plugin` | The context. |
| `popupId` | The popup's local id. |
| `shown` | `true` while the popup is visible. |
| `close()` | Closes this popup. |

```qml
import QtQuick
import qs.sdk

Popup {
    PluginCard {
        anchors.fill: parent

        PluginText {
            anchors.centerIn: parent
            text: shown ? "Visible" : "Hidden"
        }
    }
}
```

Open it from anywhere with `plugin.popups.toggle("stats")`, from a menu item, or with [`serpantinum plugin popup`](./IPC.md#windows-and-popups).

### LauncherProvider

Adds results to the launcher. With a `prefix`, the provider answers only queries that start with it. With `global: true` it also answers queries without a prefix, after the app results, with at most five items.

| Member | Description |
| --- | --- |
| `plugin` | The context. |
| `providerId` | The provider's local id. |
| `query(text)` | Called with the query text, prefix removed. Return an array of items, or `undefined` and call `publish` later. |
| `publish(text, items)` | Delivers results for `text` asynchronously. |
| `resultsReady(text, items)` | Signal emitted by `publish`. |
| `activate(item)` | Called when the user picks an item. Return `false` to keep the launcher open. |

An item is `{ id, title, subtitle, icon, iconPath }`. `icon` is a Nerd Font glyph or a freedesktop icon name. `iconPath` is an image path or URL and is optional.

```qml
import QtQuick
import qs.sdk

LauncherProvider {
    function query(text) {
        return [{ id: "hello", title: "Hello " + text, subtitle: "Say hello", icon: "󰎞" }];
    }

    function activate(item) {
        plugin.notify(item.title);
        return true;
    }
}
```

Results for stale queries are dropped, so a slow answer never replaces newer text.

### QuickActionTab

A tab in the floating quick actions panel. It fills the tab's content area.

| Member | Description |
| --- | --- |
| `plugin` | The context. |
| `tabId` | The tab's local id. |
| `active` | `true` while the tab is shown. Use it to pause work that nobody sees. |

```qml
import QtQuick
import qs.sdk

QuickActionTab {
    PluginButton {
        anchors.centerIn: parent
        text: "Reset"
        onClicked: plugin.main.count = 0
    }
}
```

### SettingsPage

The root of `contributes.settings`. It is a `ColumnLayout` whose width the host sets, so children use `Layout.fillWidth`. Spacing defaults to `Scaler.s(12)`.

| Member | Description |
| --- | --- |
| `plugin` | The context. |

Controls with a `settingKey` inside a settings page find the plugin by themselves.

```qml
import QtQuick
import QtQuick.Layouts
import qs.sdk

SettingsPage {
    RowLayout {
        Layout.fillWidth: true

        PluginText {
            Layout.fillWidth: true
            text: plugin.t("show_seconds", "Show seconds")
        }

        PluginSwitch { settingKey: "showSeconds" }
    }
}
```

### Ipc

An invisible object that exposes its functions to `serpantinum plugin ipc`. Put it anywhere inside the plugin, most often inside `PluginMain`. It registers itself with the plugin while it exists.

```qml
Ipc {
    function toggle() { plugin.windows.toggle("panel"); }
    function increment(by: int) { root.count += by; }
    function status(): string { return "Count: " + root.count; }
}
```

Every function you declare is callable. Names starting with an underscore are private. [IPC](./IPC.md) covers calling them and how values convert.

## Controls

Themed controls that follow the user's theme and scale. They are plain QML items, so size them with `implicitWidth`, `implicitHeight` or layouts.

| Type | Based on | Main members |
| --- | --- | --- |
| `PluginText` | `Text` | Themed font and colour. All `Text` properties work. |
| `PluginIcon` | `Text` | Uses the glyph font. Set `text` to a Nerd Font glyph. |
| `PluginCard` | `Rectangle` | Themed surface with rounded corners. |
| `PluginButton` | Button | `text`, `icon`, `clicked()`, `accentColor`, `textColor`. |
| `PluginIconButton` | Icon button | `icon`, `size`, `clicked()`. |
| `PluginSwitch` | Toggle | `checked`, `toggled(checked)`, plus the settings binding. |
| `PluginSlider` | Slider | `from`, `to`, `value`, `moved(val)`, plus the settings binding. |
| `PluginDropdown` | Dropdown | `options`, `currentIndex`, `valueChanged(index, value)`, plus the settings binding. |
| `PluginInput` | Text input | `text`, `placeholderText`, `textEdited(text)`, `accepted(text)`, plus the settings binding. |

### Settings binding

`PluginSwitch`, `PluginSlider`, `PluginDropdown` and `PluginInput` can store their value for you.

| Member | Description |
| --- | --- |
| `plugin` | Defaults to the nearest ancestor's `plugin`. |
| `settingKey` | The key under the plugin's settings. Empty means no binding. |
| `defaultValue` | Shown while the key is unset. |
| `values` | `PluginDropdown` only. Values stored for each option. Defaults to the option texts. |

With a `settingKey`, the control shows `plugin.setting(settingKey, defaultValue)` and writes changes with `plugin.setSetting`. `PluginSlider` saves when the drag ends, and `PluginInput` saves after a short pause in typing or on Enter.

## The plugin context

`plugin` is one object per loaded plugin.

### Identity and paths

| Member | Description |
| --- | --- |
| `id`, `name`, `version` | From the manifest. `name` is already translated. |
| `path` | Absolute path of the plugin folder. |
| `dir` | The same as a `file://` URL with a trailing slash. |
| `dataDir` | Persistent data folder. Created for you. |
| `cacheDir` | Cache folder. Created for you. |
| `runDir` | Runtime folder, cleared on logout. Created for you. |
| `main` | The `PluginMain` instance, or `null`. |

### Settings, text and theme

| Member | Description |
| --- | --- |
| `settings` | Live object with the plugin's saved settings. Reading from it in a binding updates when settings change. |
| `setting(key, fallback)` | Reads one setting. |
| `setSetting(key, value)` | Writes one setting. |
| `settingsChanged()` | Signal emitted after settings change. |
| `t(key, fallback)` | Translates through the plugin's `i18n` folder, then English, then `fallback`, then the key. Updates when the language changes. |
| `theme` | The shell theme: `text`, `base`, `surface0`, `mauve` and the rest of the palette, `fontFamily`, `iconFont`, `borderRadius`. |
| `s(value)` | Scales a pixel value to the current display scale. |

### Actions

| Member | Description |
| --- | --- |
| `notify(summary, body, opts)` | Shows a notification under the plugin's name. `opts.icon` sets an icon. |
| `openUrl(url)` | Opens a URL in the default handler. |
| `log.info(msg)`, `log.warn(msg)`, `log.error(msg)` | Writes to the console and to `serpantinum plugin logs <id>`. |
| `windows.open(id)`, `close(id)`, `toggle(id)`, `isOpen(id)` | Controls the plugin's windows. |
| `popups.open(id)`, `close(id)`, `toggle(id)` | Controls the plugin's popups. |
| `permissions.granted` | Array of granted permission ids. |
| `permissions.has(id)` | Whether a permission is granted. |

### Permission-gated actions

These return `false` and log a warning when the permission is missing, without calling your callback.

| Member | Permission | Description |
| --- | --- | --- |
| `fetch(url, opts, cb)` | `network` | HTTP request. `opts` takes `method`, `headers`, `body` and `timeout`. `cb(status, text, json)` where `json` is `null` when the body is not JSON. |
| `exec(argv, cb)` | `exec` | Runs a program. `cb(exitCode, stdout, stderr)`. |
| `ipcCall(target, fn, args, cb)` | `ipc` | Calls any shell IPC target. `cb(ok, output)`. |

```qml
plugin.fetch("https://example.com/api", { method: "GET", timeout: 5000 }, function(status, text, json) {
    if (status === 200) plugin.main.data = json;
});
```

### Facades

Each granted permission turns one property of `plugin` into an object. Without the permission the property is `null`, so guard for it.

| Property | Permission | Members |
| --- | --- | --- |
| `media` | `media` | `players`, `active`, `title`, `artist`, `album`, `artUrl`, `playing`, `position`, `length`, `playPause()`, `next()`, `previous()`, `seek(sec)` |
| `audio` | `audio` | `sink`, `volume` (0 to 1), `muted`, `sinks`, `sources`, `setVolume(v)`, `toggleMute()` |
| `system` | `system` | `cpu`, `ram`, `ramGb`, `temp`, `disk`, `netRx`, `netTx`, `uptime`, `hostname`, `battery` (percent, or -1 without one), `charging` |
| `network` | `network` | `wifiEnabled`, `connected`, `ssid`, `bluetoothEnabled` |
| `weather` | `weather` | `temperature`, `condition`, `icon`, `code`, `ready`, `data`, `forecast` |
| `location` | `location` | `latitude`, `longitude`, `city`, `region`, `country`, `timezone` |
| `compositor` | `compositor` | `name`, `workspaces`, `activeWorkspace`, `windows`, `focusedWindow`, `keyboardLayout`, `focusWorkspace(id)`, `focusWindow(id)` |
| `notifications` | `notifications` | `list`, `count`, `dnd`, `setDnd(enabled)`, `clear()` |
| `clipboard` | `clipboard` | `list(offset, limit, cb)`, `copy(text)` |
| `wallpaper` | `wallpaper` | `current`, `set(path)` |
| `themeControl` | `theme-control` | `setPreset(name)`, `setMatugen(enabled)` |
| `power` | `power` | `lock()`, `suspend()`, `reboot()`, `poweroff()`, `logout()` |
| `shellSettings` | `shell-settings` | `get(key, fallback)`, `set(key, value)` |

```qml
PluginText {
    visible: plugin.media !== null && plugin.media.playing
    text: plugin.media ? plugin.media.title : ""
}
```

See [Permissions](./Permissions.md) for what each permission means for users.
