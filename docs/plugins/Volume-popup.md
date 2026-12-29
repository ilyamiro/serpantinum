---
sidebar_position: 11.3
title: Volume popup
sidebar_label: Volume popup
slug: /plugins/volume-popup
---

# Volume popup

A plugin can add a tab next to **Outputs**, **Inputs** and **Streams**, and buttons to the devices and apps. They are [window additions](./Window-additions.md), which explains the manifest list and what all of them have in common.

| `place` | Is a | Where |
| --- | --- | --- |
| `volume.tab` | part, `PanelTab` | A tab after the three built-in ones |
| `volume.header` | button | By the name at the top, for the device or app shown there |
| `volume.item` | button | At the right of every row in the lists |

## Example

A button that shows the details of a device, one that hides itself in the **Streams** tab, and a tab that lists the last devices you looked at.

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.devices",
  "name": "Devices",
  "version": "0.1.0",
  "api": 1,
  "icon": "󰓃",
  "main": "Main.qml",
  "contributes": {
    "additions": [
      { "id": "history", "place": "volume.tab", "name": "History", "icon": "󰋚", "file": "HistoryTab.qml" },
      { "id": "look", "place": "volume.item", "name": "Remember", "icon": "󰐃", "action": { "ipc": "remember" } },
      { "id": "top", "place": "volume.header", "for": ["output", "input"], "name": "Show the technical name", "icon": "󰋽", "action": { "ipc": "tell" } }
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

    property var seen: []

    Ipc {
        function remember(item: var) {
            root.seen = [item.label].concat(root.seen.filter(name => name !== item.label)).slice(0, 5);
        }

        function tell(item: var) {
            root.plugin.notify(item.label, item.name);
        }
    }
}
```

`HistoryTab.qml`:

```qml
import QtQuick
import qs.sdk

PanelTab {
    id: root

    Column {
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: root.plugin.s(8)

        Repeater {
            model: root.plugin.main.seen

            PluginCard {
                required property string modelData

                width: parent.width
                height: root.plugin.s(44)

                PluginText {
                    anchors.left: parent.left
                    anchors.leftMargin: root.plugin.s(12)
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData
                    textFormat: Text.PlainText
                }
            }
        }
    }

    PluginText {
        anchors.centerIn: parent
        visible: root.plugin.main.seen.length === 0
        text: "Press the pin on a device"
        color: root.plugin.theme.subtext0
    }
}
```

## Try it

Save the files in an empty folder and run `serpantinum plugin link <folder>`. Open the volume popup from the bar, or with:

```sh
serpantinum msg toggle volume
```

## Tab

`PanelTab` is an empty area in place of the device list, about 370 wide and 370 high before scaling. The size is given, so anchor your content to it, and put long content in a `Flickable` or `ListView`.

| Member | Meaning |
| --- | --- |
| `plugin`, `additionId`, `active` | See [Parts](./Window-additions.md#parts). `active` is `true` while your tab is the open one. |

- The area has no background of its own. It lies on `base`, so cards in it are `surface0`, as `PluginCard` is by default.
- The tab is loaded when the user opens it for the first time, and kept while the popup is.
- The switch shows your `name`. It shows the `icon` instead when the name has more than 14 characters, or when plugins add more than one tab.
- The <kbd>Tab</kbd> key goes through all tabs. Do not use it for something else.
- The part above the tabs keeps showing the last device or app.

## Buttons

`volume.header` and `volume.item` are [buttons](./Window-additions.md#buttons). An `ipc` action gets this item as its last argument:

| Field | Meaning |
| --- | --- |
| `kind` | `output`, `input` or `app`. |
| `id` | The number of the PipeWire node, as `wpctl` uses it. It changes when the device is plugged in again. |
| `name` | The technical name. The same one after a restart, so save this one. For an app it is not unique. |
| `label` | The name the popup shows. |
| `detail` | The second line of the popup. For an app often what it plays. |
| `volume` | 0 to 150, in percent. |
| `muted` | Whether it is muted. |
| `isDefault` | Whether it is the output or input in use. Always `false` for apps. |

Use [`for`](./Window-additions.md#only-for-some-items) to show a button only on outputs, inputs or apps. Up to three buttons are shown in each place. They take room from the name, so one is best.

To change the volume of a node, run `wpctl` with `item.id` through [`plugin.exec`](./Plugin-object.md#exec-exec), or use [`plugin.audio`](./Plugin-object.md#audio-audio) for the default output.

## Common mistakes

- Saving `id` to find a device later. Save `name`.
- Buttons on `app` that only make sense for devices. Set `for`.
- Showing `label` or `detail` with `Text` that reads HTML. They come from other programs, so set `textFormat: Text.PlainText`.
