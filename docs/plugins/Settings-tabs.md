---
sidebar_position: 12.5
title: Settings tabs
sidebar_label: Settings tabs
slug: /plugins/settings-tabs
---

# Settings tabs

A page of your own in the shell's settings window, shown as a tab at the top of **Settings → Plugins**. The root is a `SettingsTab`.

Most plugins do not need one. [Plugin settings](./Settings.md) are the default place for options: they show in **Settings → Plugins**, under the plugin. Use a tab when you have a whole page to show, such as statistics, a list the user manages, or more options than fit there. You can have both. For options that people look for on one of the shell's own pages there are [settings cards](./Settings-cards.md).

## Manifest entry

```json
"settingsTabs": [
  { "id": "stats", "name": "Typing stats", "icon": "󰌌", "file": "StatsTab.qml" }
]
```

| Key | Required | Meaning |
| --- | --- | --- |
| `id` | yes | Lowercase letters, digits, `_` or `-`. |
| `file` | yes | The QML file. |
| `name` | no | Text or `@key`. The plugin's name if left out. |
| `icon` | no | A Nerd Font glyph. The plugin's icon if left out. |
| `keywords` | no | Extra words, or an `@key`, that find the tab in the settings search. |

## Example

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.typing",
  "name": "Typing",
  "version": "0.1.0",
  "api": 1,
  "contributes": {
    "settingsTabs": [
      { "id": "stats", "name": "Typing stats", "icon": "󰌌", "file": "StatsTab.qml", "keywords": "keyboard speed" }
    ]
  }
}
```

`StatsTab.qml`:

```qml
import QtQuick
import QtQuick.Layouts
import qs.sdk
import qs.reusables

SettingsTab {
    id: root

    fillPage: true

    SettingsBlob {
        SettingsRow {
            title: "Daily goal"
            description: "Words per day"
            icon: "󰓾"

            PluginNumber {
                settingKey: "goal"
                from: 100
                to: 10000
                stepSize: 100
                defaultValue: 1000
            }
        }
    }

    PluginCard {
        Layout.fillWidth: true
        Layout.fillHeight: true

        PluginText {
            anchors.centerIn: parent
            text: "Goal: " + root.plugin.setting("goal", 1000)
        }
    }
}
```

`SettingsBlob` is the card the shell puts its [settings rows](./SDK.md#settings-rows) in.

## Try it

Save both files in an empty folder and run `serpantinum plugin link <folder>`. Then open the tab:

```sh
serpantinum settings open plugins yourname.typing/stats
```

The page reloads in place when you save a file.

## Reference

| Member | Meaning |
| --- | --- |
| `plugin` | The [plugin object](./Plugin-object.md). |
| `tabId` | The id from the manifest. |
| `active` | `true` while the tab is on screen. |
| `fillPage` | `false` by default. `true` makes the page at least as tall as the window, so an item with `Layout.fillHeight` takes the space that is left. |
| `spacing` | Space between the items. |

Items are placed below each other in a column, and the page scrolls when they do not fit. Give an item `Layout.fillWidth: true` to use the full width.

To open a tab from your code, for example from a button in a popup, call `plugin.settingsTabs.open("stats")`. It returns `false` if there is no such tab.

## Search

The settings search finds a tab by its name, its plugin's name and its `keywords`. It does not look at the rows inside.

## Common mistakes

- Keeping data in the tab. It is unloaded when the user opens another tab or closes the settings. Save it with `plugin.setSetting`, or keep it in [`PluginMain`](./IPC.md).
- A tab for two or three options. Use [plugin settings](./Settings.md).
- `Layout.fillHeight` without `fillPage: true`. The item then gets only its own height.
- Relying on the tab in older versions. Serpantinum 2.8.0 may not have tabs yet: it skips them, reports an unsupported contribution and loads the rest of the plugin.
