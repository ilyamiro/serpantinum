---
sidebar_position: 12.7
title: Settings cards
sidebar_label: Settings cards
slug: /plugins/settings-cards
---

# Settings cards

A card on one of the shell's own settings pages, such as **General** or **Launcher**, between the cards that are already there. The root is a `SettingsCard`.

Use one when people would look for your options on that page. Options that are only about your plugin belong in [plugin settings](./Settings.md), and a whole page in a [settings tab](./Settings-tabs.md).

## Manifest entry

```json
"settingsCards": [
  { "id": "sounds", "page": "notifications", "file": "SoundsCard.qml" }
]
```

| Key | Required | Meaning |
| --- | --- | --- |
| `id` | yes | Lowercase letters, digits, `_` or `-`. |
| `page` | yes | One of the [pages](#pages) below. |
| `file` | yes | The QML file. |
| `barModule` | no | Only for the page `bar-modules`: the `id` of one of your [bar modules](./Bar-modules.md#settings). The card is then on that module only. |
| `name` | no | Text or `@key`, shown in the list of what the plugin adds. The plugin's name if left out. |

## Pages

| `page` | In Settings |
| --- | --- |
| `general` | General → General, before the time format |
| `weather` | General → Weather |
| `display` | Display → General |
| `lockscreen` | Display → Lock screen |
| `appearance` | Theme → Appearance |
| `wallpapers` | Theme → Wallpapers |
| `bar` | Bar → General |
| `dock` | Dock |
| `launcher` | Launcher |
| `osd` | On-screen display |
| `notifications` | Notifications → Notifications |
| `idle` | Idle |
| `presets` | General → Presets → Personal |
| `widgets` | Display → Widgets |
| `app-themes` | Theme → App theming |
| `bar-modules` | Bar → Modules, below the module that is open, whichever it is, unless the card has a `barModule` |
| `screenshot` | Screenshot, before the languages for reading text |
| `notification-styles` | Notifications → Styles |
| `wellbeing` | Wellbeing, in the view of a day |
| `about` | About |

The card is at the end of the page unless the table says otherwise. The shell chooses the place, so it stays right when a page changes.

## Example

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.sounds",
  "name": "Sounds",
  "version": "0.1.0",
  "api": 1,
  "contributes": {
    "settingsCards": [
      { "id": "sounds", "page": "notifications", "file": "SoundsCard.qml" }
    ]
  }
}
```

`SoundsCard.qml`:

```qml
import QtQuick
import qs.sdk
import qs.reusables

SettingsCard {
    SettingsRow {
        settingId: "sounds_quiet"
        title: "Quiet at night"
        description: "Play no sounds after 22:00"
        icon: "󰖔"

        PluginSwitch {
            settingKey: "quiet"
            defaultValue: false
        }
    }
}
```

The rows are [settings rows](./SDK.md#settings-rows). The settings search finds them like the shell's own, so leave out `searchable: false`.

## Try it

Save both files in an empty folder and run `serpantinum plugin link <folder>`. Then open the page:

```sh
serpantinum settings open notifications
```

## Reference

| Member | Meaning |
| --- | --- |
| `plugin` | The [plugin object](./Plugin-object.md). |
| `cardId` | The id from the manifest. |
| `active` | `true` while the page is on screen. |
| `rootObj` | The settings window. Pass it to parts of `qs.reusables` that ask for it, such as `GuideModal`. |

Items are placed below each other. Give one that is not a settings row `Layout.fillWidth: true` to use the full width.

## Common mistakes

- Working while nobody looks. The settings search loads every page once in the background, so start programs and requests when `active` becomes `true`, not in `Component.onCompleted`.
- Keeping data in the card. It is unloaded when the user opens another page. Save it with `plugin.setSetting`, or keep it in [`PluginMain`](./IPC.md).
- A card with many rows. It pushes the shell's own options down the page. Open a dialog, or use a [settings tab](./Settings-tabs.md).
- A `page` that is not in the table. The card is skipped and the plugin's details show a problem.
- Relying on the newer pages, from `presets` down, in older versions. Serpantinum 2.8.2 may not have them yet and skips the card.
- Relying on the card in older versions. Up to Serpantinum 2.8.1 it is skipped, reported as an unsupported contribution, and the rest of the plugin loads. If the plugin is nothing without it, say so in the README.
