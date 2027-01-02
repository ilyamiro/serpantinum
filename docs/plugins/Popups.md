---
sidebar_position: 7
title: Popups
sidebar_label: Popups
slug: /plugins/popups
---

# Popups

A popup opens like the volume or network popup and closes when another one opens. Its root is a `Popup`.

## Manifest entry

```json
"popups": [
  { "id": "info", "file": "InfoPopup.qml", "width": 320, "height": 160, "anchor": "bar" }
]
```

| Key | Required | Meaning |
| --- | --- | --- |
| `id` | yes | Lowercase letters, digits, `_` or `-`. |
| `file` | yes | The QML file. |
| `width`, `height` | no | Size in pixels. Default 420 and 360. |
| `anchor` | no | `bar` (default) or `center`. |

With `bar`, the popup is centred on your bar module, however it is opened. If you have several modules, it is the one with the same `id` as the popup, or the one that called `togglePopup`. When none of them is on the bar, the popup sits in the corner next to the bar, like the built-in popups.

## Example

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.info",
  "name": "Info",
  "version": "0.1.0",
  "api": 1,
  "contributes": {
    "barModules": [
      { "id": "info", "name": "Info", "face": "BarInfo.qml" }
    ],
    "popups": [
      { "id": "info", "file": "InfoPopup.qml", "width": 320, "height": 160 }
    ]
  }
}
```

`BarInfo.qml`:

```qml
import QtQuick
import qs.sdk

BarFace {
    id: root

    onClicked: root.togglePopup("info")

    PluginIcon {
        text: "󰋽"
    }
}
```

`InfoPopup.qml`:

```qml
import QtQuick
import qs.sdk

Popup {
    id: root

    PluginCard {
        anchors.fill: parent
        baseColor: plugin.theme.base

        Column {
            anchors.centerIn: parent
            spacing: plugin.s(12)

            PluginText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Hello from a popup"
            }

            PluginButton {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Close"
                onClicked: root.close()
            }
        }
    }
}
```

## Try it

Save the three files in an empty folder, run `serpantinum plugin link <folder>`, drag **Info** onto the bar and click it.

## Reference

| Member of `Popup` | Meaning |
| --- | --- |
| `plugin` | The [plugin object](./Plugin-object.md). |
| `popupId` | The id from the manifest. |
| `shown` | `true` while the popup is visible. |
| `close()` | Closes this popup. |

To open a popup:

- `root.togglePopup("info")` in a `BarFace`.
- `plugin.popups.toggle("info")`, `open` or `close` anywhere else.
- `serpantinum plugin popup yourname.info info toggle` in the terminal or a keybinding.

## Common mistakes

- Using `plugin.popups.toggle` from a bar module. Use `togglePopup`, or the popup may be centred on another of your modules, or open on another screen.
- Doing work while the popup is closed. It can stay alive for a while after closing. Start timers and requests only when `shown` is `true`.
- Setting a size on the root. The manifest sets the size.
