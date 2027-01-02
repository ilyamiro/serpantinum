---
sidebar_position: 11.8
title: Screenshot buttons
sidebar_label: Screenshot buttons
slug: /plugins/screenshot-buttons
---

# Screenshot buttons

A plugin can do something with the area the user selected for a screenshot, or with the text of a scanned QR code. Both are [window additions](./Window-additions.md), which explains the manifest list and what all of them have in common.

| `place` | Is a | Where |
| --- | --- | --- |
| `screenshot.tool` | button | Behind **…** in the toolbar, after the QR code, text and colour tools |
| `screenshot.qr` | button | Next to the text of a QR code that was scanned |

## Example

A tool that keeps small copies of a selection, and a button that shows the text of a QR code in a notification.

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.snips",
  "name": "Snips",
  "version": "0.1.0",
  "api": 1,
  "icon": "󰆐",
  "permissions": ["exec"],
  "programs": ["cp"],
  "main": "Main.qml",
  "contributes": {
    "additions": [
      { "id": "keep", "place": "screenshot.tool", "name": "Keep the snip", "icon": "󰆐", "action": { "ipc": "keep" } },
      { "id": "tell", "place": "screenshot.qr", "name": "Show in a notification", "icon": "󰂚", "action": { "ipc": "tell" } }
    ]
  }
}
```

`Main.qml`:

```qml
import QtQuick
import qs.sdk

PluginMain {
    id: root

    Ipc {
        function keep(item: var) {
            const target = root.plugin.dataDir + "/snip-" + Date.now() + ".png";
            root.plugin.exec(["cp", item.image, target], code => {
                root.plugin.osd.show({
                    icon: "󰆐",
                    title: code === 0 ? "Snip kept" : "Could not keep the snip",
                    text: item.width + "×" + item.height,
                    active: code === 0
                });
            });
        }

        function tell(item: var) {
            root.plugin.notify("QR code", item.text);
        }
    }
}
```

## Try it

Save both files in an empty folder and run `serpantinum plugin link <folder>`. Open the screenshot tool as you always do, select an area, press **…** and then your button. For the other one, select a QR code and press the QR tool.

## Tool

A [button](./Window-additions.md#buttons) with your `icon` only, so pick one that is easy to understand. Up to six are shown, for all plugins together.

The screenshot tool closes, and an `ipc` action gets this item as its last argument:

| Field | Meaning |
| --- | --- |
| `image` | Path to a PNG with the selected area, including everything the user drew on it. |
| `width`, `height` | Size of the area on the screen. The picture has more pixels on a scaled screen. |
| `geometry` | The area as `x,y widthxheight`, the way `grim -g` and `slurp` write it. |
| `monitor` | Name of the screen, such as `DP-1`. |

The picture is temporary, and only for you. The shell can delete it after an hour, so copy it if you want to keep it. It is not saved to the user's screenshots, and not copied to the clipboard.

If your tool takes longer than a moment, tell the user that it started and how it ended, with [`plugin.osd`](./On-screen-display.md) or `plugin.notify`.

## QR code button

A [button](./Window-additions.md#buttons) after **Copy** and **Open**. Up to three are shown, and only for a code that was read.

The screenshot tool closes, and an `ipc` action gets this item as its last argument:

| Field | Meaning |
| --- | --- |
| `text` | What the code says. |
| `monitor` | Name of the screen. |

The text comes from whoever made the code. Do not run it, and look at it before you open it.

## Common mistakes

- Sending a picture to a website without saying so. A selection can show anything. Name the service in the description, and let the click be the only thing that starts it.
- Keeping `image` as the path for later. The file goes away.
- Passing `text` to a shell. Use a list with [`plugin.exec`](./Plugin-object.md#exec-exec).
