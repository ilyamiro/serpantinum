---
sidebar_position: 16.5
title: Shell state
sidebar_label: Shell state
slug: /plugins/shell-state
---

# Shell state

`plugin.shell` tells your plugin what the shell is doing: which screen has the focus, which of its windows are open, the language, where the bar is. It needs no permission. Everything except the functions updates on its own, so you can use it in bindings.

```qml
PluginText {
    visible: !plugin.shell.isFullscreen()
    horizontalAlignment: plugin.shell.textAlignment
    text: plugin.shell.compositor
}
```

:::tip[Use this instead of the shell's own files]
`import qs` and `import qs.singletons...` reach the inside of the shell. It works, but those names are not made for plugins: they change without notice, and your plugin breaks with an update that nobody could test with it. `plugin.shell` and the other members of [`plugin`](./Plugin-object.md) stay the same. [What to use instead](#instead-of-an-import) lists them side by side.
:::

It needs Serpantinum 2.8.3, so set `"serpantinum": ">=2.8.3"` in the [manifest](./Manifest.md#fields).

## Screens and windows

| Member | Meaning |
| --- | --- |
| `focusedScreen` | The screen with the focus, as in `Quickshell.screens`. Can be `null` for a moment while screens change. |
| `isFullscreen(screen)` | Whether an app covers that screen. Without a screen, the focused one. |
| `locked` | Whether the lock screen is up. Stays `false` while a widget of your plugin is [on the lock screen](./Desktop-widgets.md#on-the-lock-screen), so that work you pause with it goes on there. `isFullscreen()` is `false` then too. |
| `compositor` | `hyprland`, `niri`, `sway`, `mango` or `umbriel`. |
| `barPosition` | `top`, `bottom`, `left` or `right`. |
| `version` | The version of Serpantinum, such as `2.8.3`. |

To see and switch windows and workspaces, use [`plugin.compositor`](./Plugin-object.md#compositor-compositor).

## The shell's own windows

| Member | Meaning |
| --- | --- |
| `openWindows` | The names of the open ones. |
| `isOpen(name)` | Whether one is open. |
| `open(name, page, screen)` | Opens one. `page` and `screen` can be left out. |
| `toggle(name, page, screen)` | Opens or closes one. |
| `close(name)` | Closes one, or all of them without a name. |

The functions return `false` for a name that does not exist. The names are the same as in the terminal, and so are the pages:

| Name | Window | Pages |
| --- | --- | --- |
| `system` | System panel | - |
| `network` | Network | `wifi`, `bt`, `ethernet` |
| `volume` | Volume | - |
| `music` | Music | - |
| `wallpaper` | Wallpaper picker | - |
| `settings` | Settings | The page, such as `bar` or `plugins` |
| `launcher` | Launcher | - |
| `clipboard` | Clipboard | - |
| `calendar` | Calendar | - |
| `quickactions` | Quick actions | - |

```qml
onClicked: plugin.shell.toggle("network", "bt")
```

Only open one when the user did something that asks for it. Your own windows and popups are in [`plugin.windows` and `plugin.popups`](./Plugin-object.md#actions).

## Language

| Member | Meaning |
| --- | --- |
| `language` | The code of the shell's language, such as `en` or `zh_tw`. |
| `locale` | The same for `Qt.locale(...)`, to format dates and numbers. |
| `rtl` | Whether it is read from right to left. |
| `layoutDirection` | For a `Row`, a `RowLayout` or a `Flow`. |
| `textAlignment` | For the `horizontalAlignment` of a text. |
| `is12Hour` | Whether the user chose a 12-hour clock. |

For your own texts use `plugin.t`, see [Translations](./Guidelines.md#translations).

## Example

A bar module that opens the Bluetooth page and lights up while the network window is open.

`BarBluetooth.qml`:

```qml
import QtQuick
import qs.sdk

BarFace {
    id: root

    readonly property bool open: plugin.shell.isOpen("network")

    onClicked: plugin.shell.toggle("network", "bt")

    PluginIcon {
        text: "󰂯"
        color: root.open ? plugin.theme.blue : plugin.theme.text
        font.pixelSize: root.s(16)
    }
}
```

## Instead of an import

| Inside of the shell | Use |
| --- | --- |
| `Compositor.focusedScreen()` | `plugin.shell.focusedScreen` |
| `Compositor.isFullscreenOn(screen)` | `plugin.shell.isFullscreen(screen)` |
| `Compositor.name` | `plugin.shell.compositor` |
| `WindowTracker.windows` | [`plugin.compositor.windows`](./Plugin-object.md#compositor-compositor) |
| `ShellRouter.sessionLocked` | `plugin.shell.locked` |
| `ShellRouter.open(...)`, `close(...)`, `toggle(...)` | `plugin.shell.open(...)`, `close(...)`, `toggle(...)` |
| `ShellRouter.masterWindow.targetActive`, `DashboardController.isVisible`, `LauncherController.isVisible`, `ClipboardController.isVisible` | `plugin.shell.isOpen(name)` |
| `I18n.currentLang`, `qtLocaleName`, `rtl`, `layoutDirection`, `textAlignment` | `plugin.shell.language`, `locale`, `rtl`, `layoutDirection`, `textAlignment` |
| `I18n.t(...)` | `plugin.t(...)` with your own texts |
| `DateTime.is12Hour` | `plugin.shell.is12Hour` |
| `SurfaceRegistry.barPosition` | `plugin.shell.barPosition` |
| `Updater.packageVersion` | `plugin.shell.version` |
| `Brightness.value`, `available`, `set(...)` | [`plugin.brightness`](./Plugin-object.md#brightness-brightness) |
| `Audio.apps` | [`plugin.audio.apps`](./Plugin-object.md#audio-audio) |
| `Weather.isLoading`, `refresh()` | [`plugin.weather.loading`, `refresh()`](./Plugin-object.md#weather-weather) |
| `SystemInfo.username`, `avatarPath` | [`plugin.system.username`, `avatar`](./Plugin-object.md#system-system) |
| `Config.getSetting(...)`, `Config.rawSettings` | [`plugin.shellSettings.get(...)`](./Plugin-object.md#shellsettings-shell-settings) |
| `ThemeBackend.text`, `borderRadius`, `fontFamily` | [`plugin.theme`](./SDK.md#theme-colours) |
| `Scaler.s(...)` | `plugin.s(...)` |
| `Caching.getCacheDir(...)`, `getStateDir(...)` | `plugin.cacheDir`, `plugin.dataDir` |
| `SysNotif.send(...)` | [`plugin.notify(...)`](./Plugin-object.md#notify) |
| `Process` with an `exec` permission | [`plugin.run(...)`](./Plugin-object.md#run-exec) |

Some things have no replacement yet: the bars of the music visualizer (`Spectrum`), icons of apps (`AppMatcher`), the glass look (`ThemeBackend.liquidGlass`) and the shape of the bar. If you import the shell for one of them, or for something else that is missing here, please [open an issue](https://github.com/ilyamiro/serpantinum/issues) and say what you need. Until then, import only that one thing, and make sure the plugin still works when it is gone.
