---
sidebar_position: 10
title: Quick action tabs
sidebar_label: Quick action tabs
slug: /plugins/quick-actions
---

# Quick action tabs

A tab in the floating quick actions panel, next to notes, timer and calculator. The root is a `QuickActionTab`.

## Manifest entry

```json
"quickActions": [
  { "id": "dice", "name": "Dice", "icon": "󰝮", "file": "DiceTab.qml" }
]
```

| Key | Required | Meaning |
| --- | --- | --- |
| `id` | yes | Lowercase letters, digits, `_` or `-`. |
| `file` | yes | The QML file. |
| `name`, `icon` | no | Label and glyph of the tab. |

## Example

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.dice",
  "name": "Dice",
  "version": "0.1.0",
  "api": 1,
  "contributes": {
    "quickActions": [
      { "id": "dice", "name": "Dice", "icon": "󰝮", "file": "DiceTab.qml" }
    ]
  }
}
```

`DiceTab.qml`:

```qml
import QtQuick
import qs.sdk

QuickActionTab {
    id: root

    property int value: 1

    Column {
        anchors.centerIn: parent
        spacing: plugin.s(12)

        PluginText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.value
            font.pixelSize: plugin.s(40)
            font.bold: true
        }

        PluginButton {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Roll"
            onClicked: root.value = 1 + Math.floor(Math.random() * 6)
        }
    }
}
```

## Try it

Save both files in an empty folder and run `serpantinum plugin link <folder>`. Open the panel and pick the **Dice** tab:

```sh
serpantinum ipc call floating toggle
```

## Reference

| Member | Meaning |
| --- | --- |
| `plugin` | The [plugin object](./Plugin-object.md). |
| `tabId` | The id from the manifest. |
| `active` | `true` while the tab is on screen. |

To ask for more room, declare `property real preferredWidth` or `property real preferredExtraLength` on the root.

## Common mistakes

- Timers that run when `active` is `false`. A tab can stay loaded while hidden.
- Keeping important data in the tab. It can be unloaded. Save it with `plugin.setSetting`.
