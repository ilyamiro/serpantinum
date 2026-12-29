---
sidebar_position: 11.4
title: Network popup
sidebar_label: Network popup
slug: /plugins/network-popup
---

# Network popup

A plugin can add a tab next to Ethernet, Wi-Fi and Bluetooth, and bubbles with information around the connected network or device. They are [window additions](./Window-additions.md), which explains the manifest list and what all of them have in common.

| `place` | Root type | Where |
| --- | --- | --- |
| `network.tab` | `PanelTab` | A tab after the built-in ones |
| `network.info` | `NetworkInfo` | Around the circle of the connection |

## Example

Bubbles that show the answer time of a server and copy the address, and a tab with more room.

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.ping",
  "name": "Ping",
  "version": "0.1.0",
  "api": 1,
  "icon": "󰓅",
  "permissions": ["exec"],
  "programs": ["ping"],
  "main": "Main.qml",
  "contributes": {
    "additions": [
      { "id": "bubble", "place": "network.info", "name": "Answer time", "icon": "󰓅", "file": "PingInfo.qml" },
      { "id": "tab", "place": "network.tab", "name": "Ping", "icon": "󰓅", "file": "PingTab.qml" }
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

    property string time: "—"
    property bool busy: false

    function measure() {
        if (busy) return;
        busy = plugin.exec(["ping", "-c", "1", "-W", "2", "example.org"], (code, out) => {
            busy = false;
            const found = out.match(/time=([\d.]+)/);
            time = code === 0 && found ? Math.round(Number(found[1])) + " ms" : "—";
        });
    }
}
```

`PingInfo.qml`:

```qml
import QtQuick
import qs.sdk

NetworkInfo {
    id: root

    nodes: root.mode === "bluetooth" ? [] : [
        { id: "time", text: plugin.main.time, clickable: true },
        { id: "server", text: "example.org", icon: "󰒍", copy: "example.org" }
    ]

    onActiveChanged: if (active) plugin.main.measure()
    onClicked: id => plugin.main.measure()
}
```

`PingTab.qml`:

```qml
import QtQuick
import qs.sdk

PanelTab {
    id: root

    onActiveChanged: if (active) plugin.main.measure()

    PluginCard {
        anchors.fill: parent

        Column {
            anchors.centerIn: parent
            spacing: root.plugin.s(12)

            PluginText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.plugin.main.time
                font.pixelSize: root.plugin.s(40)
                font.bold: true
            }

            PluginButton {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Measure again"
                enabled: !root.plugin.main.busy
                onClicked: root.plugin.main.measure()
            }
        }
    }
}
```

## Try it

Save the files in an empty folder and run `serpantinum plugin link <folder>`. Open the network popup from the bar, or with:

```sh
serpantinum msg toggle network
```

The bubbles are only there while something is connected.

## Tab

`PanelTab` is an empty area above the switch, about 680 wide and 500 high before scaling. It works as in the [volume popup](./Volume-popup.md#tab), with these differences:

- The switch shows the icon and the name. It shows only the icon when the name has more than 14 characters, or when plugins add more than two tabs.
- A computer without Wi-Fi, Ethernet and Bluetooth still gets your tab.

## Info bubbles

`NetworkInfo` draws nothing itself. The shell tells it what is connected, and it answers with a list.

| Member | Meaning |
| --- | --- |
| `mode` | The open tab: `ethernet`, `wifi` or `bluetooth`. |
| `connections` | What is connected there. More than one only for Bluetooth. |
| `nodes` | Your bubbles. Set this. |
| `clicked(id)` | Signal, for a bubble with `clickable`. |
| `active` | `true` while the bubbles are on screen. |

Each connection has these fields. What is not known is empty, or `0` for a number:

| Field | Known for |
| --- | --- |
| `name` | All: the name of the network, the device or the network card. |
| `mac` | Ethernet and Bluetooth. |
| `ip` | Ethernet and Wi-Fi. |
| `security`, `frequency` | Wi-Fi. |
| `signal` | Wi-Fi, in percent. |
| `battery` | Bluetooth devices that tell it, in percent. |

Each bubble has these:

| Field | Required | Meaning |
| --- | --- | --- |
| `id` | yes | Tells your bubbles apart. Use each one once in the list, also when the bubbles belong to different devices. A second bubble with the same one is left out. Keep it the same when only the text changes, or the bubble is built anew. |
| `text` | yes | A few words. Longer text moves through the bubble. |
| `icon` | no | A glyph. The one from the manifest if left out. |
| `connection` | no | Which of `connections` it belongs to, counted from 0. The first if left out. |
| `copy` | no | A click copies this text. |
| `open` | no | A click opens this link. |
| `clickable` | no | `true` makes a click call `clicked(id)`. |

A bubble does one thing: `copy` goes before `open`, and `open` before `clickable`. Without any of them it is only information, and the ones that can be clicked are coloured. Like the shell's own, a click has to be held for a moment until the bubble is filled.

To show something for every Bluetooth device, go through the list:

```qml
nodes: connections.map((device, i) => ({
    id: "note-" + device.mac,
    text: plugin.setting("note-" + device.mac, "No note"),
    connection: i
}))
```

A connection shows at most three bubbles, for all plugins together. The shell has up to five of its own there already, so one or two look best.

## Common mistakes

- The same `id` for every Bluetooth device. Only the first one is shown.
- An `id` that changes with every value, such as `"ping-" + time`.
- Measuring all the time. Do it when `active` becomes `true`, or when the user asks.
- Bubbles that make no sense in every `mode`. Return `[]` for the others.
- A `connection` that does not exist. The bubble is left out.
