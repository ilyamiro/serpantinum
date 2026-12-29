---
sidebar_position: 11.2
title: System panel
sidebar_label: System panel
slug: /plugins/system-panel
---

# System panel

The panel with the volume, the quick toggles and the notifications takes sections, quick toggles, sliders and header buttons. They are [window additions](./Window-additions.md), which explains the manifest list and what all of them have in common.

| `place` | Root type | Where |
| --- | --- | --- |
| `system.section` | `PanelSection` | Between the quick toggles and the notifications |
| `system.toggle` | `QuickToggle` | In rows below the built-in toggles |
| `system.slider` | `PanelSlider` | Below volume and brightness |
| `system.header` | a button, no file | Left of **Logout** |

## Example

A keyboard light with a toggle and a slider, a section that sums it up, and a button that opens a website.

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.keylight",
  "name": "Keyboard light",
  "version": "0.1.0",
  "api": 1,
  "icon": "󰌌",
  "main": "Main.qml",
  "contributes": {
    "additions": [
      { "id": "light", "place": "system.toggle", "name": "Keyboard light", "icon": "󰌌", "file": "LightToggle.qml" },
      { "id": "level", "place": "system.slider", "name": "Keyboard brightness", "icon": "󰌌", "file": "LevelSlider.qml" },
      { "id": "summary", "place": "system.section", "name": "Keyboard summary", "icon": "󰌌", "file": "Summary.qml" },
      { "id": "manual", "place": "system.header", "name": "Keyboard manual", "icon": "󰋖", "action": { "ipc": "manual" } }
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

    property bool on: true
    property int level: 60

    Ipc {
        function manual() {
            root.plugin.openUrl("https://example.org/keyboard");
        }
    }
}
```

`LightToggle.qml`:

```qml
import QtQuick
import qs.sdk

QuickToggle {
    checked: plugin.main.on
    text: checked ? plugin.main.level + "%" : "Off"
    color: plugin.theme.peach
    onClicked: plugin.main.on = !plugin.main.on
}
```

`LevelSlider.qml`:

```qml
import QtQuick
import qs.sdk

PanelSlider {
    value: plugin.main.level
    muted: !plugin.main.on
    color: plugin.theme.peach
    format: value => value + "%"
    onMoved: value => plugin.main.level = value
    onReleased: plugin.log.info("Set to " + plugin.main.level)
    onIconClicked: plugin.main.on = !plugin.main.on
}
```

`Summary.qml`:

```qml
import QtQuick
import QtQuick.Layouts
import qs.sdk

PanelSection {
    id: root

    RowLayout {
        Layout.fillWidth: true
        spacing: root.plugin.s(8)

        PluginIcon {
            text: "󰌌"
        }

        PluginText {
            Layout.fillWidth: true
            text: "Keyboard"
            font.bold: true
        }

        PluginText {
            text: root.plugin.main.on ? root.plugin.main.level + "%" : "Off"
        }
    }

    PluginButton {
        Layout.fillWidth: true
        text: "Full brightness"
        onClicked: {
            root.plugin.main.on = true;
            root.plugin.main.level = 100;
        }
    }
}
```

## Try it

Save the files in an empty folder and run `serpantinum plugin link <folder>`. Open the system panel from the bar, or with:

```sh
serpantinum msg toggle system
```

## Section

`PanelSection` is a column inside a box the shell draws. Items are placed below each other. Give one `Layout.fillWidth: true` to use the full width.

| Member | Meaning |
| --- | --- |
| `plugin`, `additionId`, `active` | See [Parts](./Window-additions.md#parts). |
| `spacing` | Space between the items. |

- Do not draw a card around your content, the box is one. Put a `PluginCard` with `baseColor: plugin.theme.surface1` in it only for something nested.
- The section is as tall as its content. With nothing visible in it the box disappears, so hide the content when there is nothing to say.
- All sections together take at most two fifths of the panel. More than that scrolls, and takes room from the notifications. Two or three rows are plenty.

## Quick toggle

`QuickToggle` draws nothing itself. You set its properties, and the shell makes a button that looks and moves like the others.

| Member | Meaning |
| --- | --- |
| `checked` | Whether it is on. The button is filled with `color` then. |
| `icon` | The glyph. The one from the manifest if empty, so set it only when it changes. |
| `text` | Short text shown instead of the icon while the mouse is over it, such as the name of the network. |
| `color` | Fill when it is on. `mauve` by default. |
| `clicked()`, `rightClicked()` | Signals. |

- A click does not change `checked` by itself. Change your own state, and let `checked` follow it. The button then never shows something that is not true.
- Five fit in a row, more start a new one. One or two in a row also show their `name`, three or more only the icon.
- A right click is the place for more: open a [popup](./Popups.md) with `plugin.popups.toggle("servers")`. The panel closes when it opens.

## Slider

`PanelSlider` draws nothing itself either.

| Member | Meaning |
| --- | --- |
| `value` | The current value, bound to your own state. The slider shows it again when the user lets go. |
| `from`, `to`, `stepSize` | 0, 100 and 1 by default. |
| `icon` | The glyph. The one from the manifest if empty. |
| `muted` | Greys it out, for something that is off but keeps its value. |
| `color` | Colour of the icon and the fill. `mauve` by default. |
| `format` | A function that turns the value into the text of the bubble shown while dragging. |
| `moved(value)` | Signal, many times while dragging, and for every step of the mouse wheel or an arrow key. |
| `released()` | Signal, once when the user lets go, and after every step of the mouse wheel or an arrow key. |
| `iconClicked()` | Signal. Use it to turn the thing off and on. |

If setting the value is slow, such as a program that has to run, only store it in `moved` and do the work in `released`. To limit a value, store the limit instead. The slider then moves there when the user lets go.

## Header button

A [button](./Window-additions.md#buttons) with your `icon`. It gets no item. Up to four are shown, for all plugins together, and they take room from the user name next to them.

## Common mistakes

- Setting `checked` or `value` from the click handler. That breaks the binding, and the button no longer follows your state.
- A toggle for something that is not on or off. Use a header button or a section.
- `text` that is long. The button can be a fifth of the panel wide.
- A section that is always there and mostly empty.
