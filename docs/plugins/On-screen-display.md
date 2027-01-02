---
sidebar_position: 11.9
title: On-screen display
sidebar_label: On-screen display
slug: /plugins/on-screen-display
---

# On-screen display

The small box that shows the volume or the brightness for a moment can show something of yours. Call `plugin.osd.show` from anywhere in your plugin. It needs no manifest entry and no permission.

```qml
plugin.osd.show({ icon: "󰌌", title: "Keyboard light", text: "On" })
```

It is for the direct answer to something the user just did, such as pressing a key. Everything else is a notification: `plugin.notify`.

## Two looks

**A state**, when there is no `value`: the icon, the title and a short text at the end.

```qml
plugin.osd.show({ icon: "󰦝", title: "VPN", text: "Off", active: false })
```

**A level**, when there is a `value`: the icon and a bar with the number.

```qml
plugin.osd.show({ icon: "󰌌", title: "Keyboard light", value: 60 })
```

## Example

A keyboard light that can be changed from a keybinding, and with the mouse in the box.

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.backlight",
  "name": "Backlight",
  "version": "0.1.0",
  "api": 1,
  "icon": "󰌌",
  "main": "Main.qml"
}
```

`Main.qml`:

```qml
import QtQuick
import qs.sdk

PluginMain {
    id: root

    property int level: 50
    property bool on: true

    function set(value) {
        level = Math.max(0, Math.min(100, value));
        on = level > 0;
    }

    function show() {
        plugin.osd.show({
            icon: "󰌌",
            title: "Keyboard light",
            value: level,
            muted: !on,
            color: plugin.theme.peach,
            onMoved: value => root.set(value),
            onClicked: () => {
                root.on = !root.on;
                root.show();
            }
        });
    }

    Ipc {
        function change(by: int) {
            root.set(root.level + by);
            root.show();
        }
    }
}
```

## Try it

Save both files in an empty folder, run `serpantinum plugin link <folder>`, and then:

```sh
serpantinum plugin ipc yourname.backlight change 10
```

Bind that to a key in your compositor. While the box is there, drag the bar or click the icon.

## Reference

`plugin.osd.show(options)` shows the box, or changes it if it is there already. It goes away on its own after about two seconds, but not while the mouse is on it.

| Option | Meaning |
| --- | --- |
| `icon` | A glyph. The plugin's icon if left out. |
| `title` | The plugin's name if left out. Not shown with a `value`. |
| `text` | Short text after the title, for a state. |
| `value` | 0 to 100. Makes it a level. |
| `active` | For a state: `false` greys it out. `true` by default. |
| `muted` | For a level: `true` greys it out. |
| `color` | Colour of the icon and the bar. `mauve` by default. |
| `onMoved(value)` | The user dragged the bar. Without it the bar cannot be dragged. |
| `onClicked()` | The user clicked the icon, or the text of a state. |

`plugin.osd.hide()` hides the box if it is showing something from your plugin. It leaves the shell's own and those of other plugins alone.

Where the box is, and whether it is horizontal or vertical, is up to the user, in **Settings → On-screen display**. A vertical one has no room for the title, and shows the text only if it has up to three characters. Longer text becomes a switch that is on when `active` is. So the `icon` has to be clear on its own.

## Common mistakes

- Showing it at the start, on a timer, or for something the user did not do.
- More than one box after another. Only the last one is seen.
- A long `title` or `text`. Two or three words fit.
- Starting a program in `onMoved`. It comes many times while the user drags.
