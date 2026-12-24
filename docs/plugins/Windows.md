---
sidebar_position: 6
title: Windows
sidebar_label: Windows
slug: /plugins/windows
---

# Windows

A window of your own on the desktop: a side panel, an overlay, a floating card. Its root is a `PluginWindow`, which is a Quickshell `PanelWindow` with a transparent background.

## Manifest entry

```json
"windows": [
  { "id": "panel", "file": "Panel.qml", "autostart": false, "perScreen": false }
]
```

| Key | Required | Meaning |
| --- | --- | --- |
| `id` | yes | Lowercase letters, digits, `_` or `-`. |
| `file` | yes | The QML file. |
| `autostart` | no | Open the window when the plugin loads. |
| `perScreen` | no | One window on every screen. |

## Example

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.panel",
  "name": "Panel",
  "version": "0.1.0",
  "api": 1,
  "contributes": {
    "windows": [
      { "id": "panel", "file": "Panel.qml" }
    ]
  }
}
```

`Panel.qml`:

```qml
import QtQuick
import qs.sdk

PluginWindow {
    id: root

    anchors {
        top: true
        right: true
    }
    margins {
        top: plugin.s(60)
        right: plugin.s(12)
    }
    implicitWidth: plugin.s(300)
    implicitHeight: plugin.s(140)

    PluginCard {
        anchors.fill: parent

        PluginButton {
            anchors.centerIn: parent
            text: "Close"
            onClicked: root.close()
        }
    }
}
```

Open it:

```sh
serpantinum plugin window yourname.panel panel toggle
```

## Try it

Save both files in an empty folder, run `serpantinum plugin link <folder>`, then run the command above.

## Reference

| Member | Meaning |
| --- | --- |
| `plugin` | The [plugin object](./Plugin-object.md). |
| `windowId` | The id from the manifest. |
| `layer` | `"background"`, `"bottom"`, `"top"` (default) or `"overlay"`. |
| `keyboardFocus` | `true` lets the window take the keyboard when clicked. |
| `close()` | Closes the window, on all screens. |

`anchors`, `margins`, `implicitWidth`, `implicitHeight`, `screen` and `exclusiveZone` work as on any `PanelWindow`. `exclusiveZone` is 0.

From QML use `plugin.windows.open`, `close`, `toggle` and `isOpen`.

## Common mistakes

- Expecting the window to remember things. It is destroyed when closed. Keep state in [`PluginMain`](./IPC.md) or in settings.
- Forgetting a way to close it.
- An `autostart` window that covers the screen and takes clicks from other apps.
