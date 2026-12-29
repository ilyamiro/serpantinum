---
sidebar_position: 8
title: Windows
sidebar_label: Windows
slug: /plugins/windows
---

# Windows

A window of your own on the desktop: a side panel, a floating card, or something that covers the whole screen. Its root is a `PluginWindow`, which is a Quickshell `PanelWindow` with a transparent background.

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
        baseColor: plugin.theme.base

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

## Over the whole screen

A cat that walks along the bottom of every screen, over the bar, the popups and your apps. The window is transparent, and only the cat takes clicks. Everything around it works as if the window was not there.

```json
"windows": [
  { "id": "cat", "file": "Walk.qml", "autostart": true, "perScreen": true }
]
```

`Walk.qml`, with your own `cat.gif` next to it:

```qml
import QtQuick
import Quickshell
import qs.sdk

PluginWindow {
    id: root

    layer: "overlay"
    exclusiveZone: -1
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    mask: Region { item: cat }

    MouseArea {
        id: cat
        width: plugin.s(140)
        height: plugin.s(90)
        y: root.height - height
        onClicked: root.close()

        AnimatedImage {
            anchors.fill: parent
            source: "cat.gif"
        }

        NumberAnimation on x {
            loops: Animation.Infinite
            from: -cat.width
            to: root.width
            duration: 20000
        }
    }
}
```

- `exclusiveZone: -1` lets the window cover the bar instead of stopping at it.
- `layer: "overlay"` puts it above the bar and other windows. Use `"bottom"` to keep it behind your apps.
- `mask` is the part that takes clicks. Use `mask: Region {}` to let every click through. Without a `mask`, the window takes every click on the screen.

## Keyboard

With `keyboardFocus: true` the window gets the keyboard when it is clicked. On Sway, what people type before that goes to the app below. If they should be able to type at once, take the keyboard while it is needed:

```qml
import Quickshell.Wayland

PluginWindow {
    id: root

    property bool typing: false

    WlrLayershell.keyboardFocus: typing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
}
```

With `Exclusive`, a click outside of the `mask` reaches the app below, but the typing still goes to your window. Leave out the `mask` meanwhile, let the window cover the screen, and close it when the empty part is clicked.

That covers one screen. With two, a click on the other one has the same problem, so cover the rest too. Put this into the window:

```qml
Variants {
    model: root.typing ? Quickshell.screens.filter(s => s !== root.screen) : []

    PanelWindow {
        required property var modelData

        screen: modelData
        color: "transparent"
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Overlay
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }
    }
}
```

`Variants`, `PanelWindow` and `Quickshell.screens` come from `import Quickshell`.

No other app gets any keys while it is `Exclusive`, so let Escape end it.

## Reference

| Member | Meaning |
| --- | --- |
| `plugin` | The [plugin object](./Plugin-object.md). |
| `windowId` | The id from the manifest. |
| `layer` | `"background"`, `"bottom"`, `"top"` (default) or `"overlay"`. |
| `keyboardFocus` | `true` lets the window take the keyboard when clicked. |
| `close()` | Closes the window, on all screens. |

`anchors`, `margins`, `implicitWidth`, `implicitHeight`, `screen`, `mask` and `exclusiveZone` work as on any `PanelWindow`. `exclusiveZone` is 0. `Region` comes from `import Quickshell`.

From QML use `plugin.windows.open`, `close`, `toggle` and `isOpen`.

## Common mistakes

- Expecting the window to remember things. It is destroyed when closed. Keep state in [`PluginMain`](./IPC.md) or in settings.
- Forgetting a way to close it. A hint such as "Super + I to close" is only true for people who set up that shortcut.
- A `ToolTip` in a small window. It cannot leave the window, so it covers the buttons and takes their clicks.
- A window that covers the screen without a [`mask`](#over-the-whole-screen). It takes every click from other apps.
- An animation that never stops. The screen is redrawn for it all the time, so keep it small and give people a way to turn it off.
