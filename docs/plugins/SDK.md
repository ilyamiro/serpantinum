---
sidebar_position: 15
title: SDK
sidebar_label: SDK
slug: /plugins/sdk
---

# SDK

Plugin files import one module:

```qml
import QtQuick
import qs.sdk
```

Every root type has a `plugin` property, the [plugin object](./Plugin-object.md). The shell sets it for you.

## Root types

| Type | For | Page |
| --- | --- | --- |
| `PluginMain` | Background code | [Background code and IPC](./IPC.md) |
| `Ipc` | Methods callable from outside, inside `PluginMain` | [Background code and IPC](./IPC.md) |
| `BarFace` | A bar module | [Bar modules](./Bar-modules.md) |
| `Widget` | A desktop widget | [Desktop widgets](./Desktop-widgets.md) |
| `Popup` | A popup | [Popups](./Popups.md) |
| `PluginWindow` | A window | [Windows](./Windows.md) |
| `LauncherProvider` | Launcher results | [Launcher results](./Launcher.md) |
| `QuickActionTab` | A quick actions tab | [Quick action tabs](./Quick-actions.md) |
| `SettingsPage` | Your own settings page | [Settings](./Settings.md) |
| `SettingsTab` | A tab in the settings window | [Settings tabs](./Settings-tabs.md) |
| `SettingsCard` | A card on one of the shell's settings pages | [Settings cards](./Settings-cards.md) |
| `PanelSection`, `QuickToggle`, `PanelSlider` | Parts of the system panel | [System panel](./System-panel.md) |
| `PanelTab` | A tab in the volume, network or music popup | [Volume popup](./Volume-popup.md#tab) |
| `NetworkInfo` | Bubbles in the network popup | [Network popup](./Network-popup.md#info-bubbles) |
| `LyricsSource` | A source of lyrics | [Music popup](./Music-popup.md#lyrics-source) |
| `WallpaperSource`, `WallpaperFilter` | Parts of the wallpaper picker | [Wallpaper picker](./Wallpaper-picker.md) |
| `DockItem` | An item on the dock | [Dock and desktop](./Dock-and-desktop.md#dock-item) |

## Controls

They look like the rest of the shell and follow the theme. Use them instead of drawing your own: `PluginSlider`, for example, is the slider the shell uses everywhere.

| Control | Is | Use |
| --- | --- | --- |
| `PluginText` | a `Text` with the shell's font and colour | any text |
| `PluginIcon` | a `Text` with the icon font | Nerd Font glyphs |
| `PluginCard` | a rounded surface | backgrounds. `baseColor` sets the colour: `surface0` by default, use `base` for a popup |
| `PluginButton` | a button | `text`, `icon`, `clicked()`, `rightClicked()` |
| `PluginIconButton` | a square button | `icon`, `clicked()` |
| `PluginSwitch` | an on and off switch | `checked`, `toggled(checked)` |
| `PluginSlider` | a slider | `from`, `to`, `stepSize`, `value` |
| `PluginNumber` | a number with arrows, that can also be typed | `from`, `to`, `stepSize`, `decimals`, `suffix`, `value`, `triggered()` |
| `PluginDropdown` | a list | `options`, `values`, `currentIndex` |
| `PluginInput` | a text field | `text`, `placeholderText`, `accepted(text)` |

### Saving by itself

`PluginSwitch`, `PluginSlider`, `PluginNumber`, `PluginDropdown` and `PluginInput` take a `settingKey`. They then show the saved value and save changes. They find `plugin` from the file they are in.

```qml
import QtQuick
import QtQuick.Layouts
import qs.sdk

SettingsPage {
    PluginSwitch {
        settingKey: "compact"
        defaultValue: false
    }

    PluginSlider {
        Layout.fillWidth: true
        settingKey: "opacity"
        from: 0
        to: 100
        stepSize: 5
        defaultValue: 80
    }

    PluginDropdown {
        settingKey: "unit"
        options: ["Celsius", "Fahrenheit"]
        values: ["c", "f"]
        defaultValue: "c"
    }

    PluginInput {
        Layout.fillWidth: true
        settingKey: "city"
        placeholderText: "City"
    }
}
```

`PluginDropdown` saves the entry of `values` at the picked position, or the text of the option when `values` is empty. `PluginInput` saves on Enter, when it loses focus and when it is cleared.

### Settings rows

Settings look best in the rows the shell's own settings use, in a popup too. `SettingsRow` comes from `qs.reusables`. Put the control inside it:

```qml
import QtQuick
import QtQuick.Layouts
import qs.sdk
import qs.reusables

SettingsPage {
    SettingsRow {
        searchable: false
        title: "Compact"
        description: "Show only the icon"
        icon: "󰘕"

        PluginSwitch {
            settingKey: "compact"
            defaultValue: false
        }
    }

    SettingsRow {
        searchable: false
        title: "Opacity"

        PluginSlider {
            Layout.preferredWidth: 180
            settingKey: "opacity"
            defaultValue: 80
        }
    }
}
```

`searchable: false` keeps the row out of the search in the shell's settings. In a [settings tab](./Settings-tabs.md) or [settings card](./Settings-cards.md) you can leave it out. In a row narrower than 560 the control goes below the title. Set `stackBelowWidth: 0` to keep it beside it.

`qs.reusables` has the rest of the shell's parts as well. They can change between versions, so take the one from `qs.sdk` where there is one.

To know what the shell is doing, or to open one of its windows, use [`plugin.shell`](./Shell-state.md) and not an import.

## Theme colours

`plugin.theme` has `base`, `mantle`, `crust`, `text`, `subtext0`, `subtext1`, `surface0`, `surface1`, `surface2`, `overlay0`, `overlay1`, `overlay2`, `blue`, `sapphire`, `peach`, `green`, `red`, `mauve`, `pink`, `yellow`, `maroon`, `teal`, and `borderRadius`, `fontFamily` and `iconFont`.

```qml
Rectangle {
    color: plugin.theme.surface0
    radius: plugin.theme.borderRadius
}
```
