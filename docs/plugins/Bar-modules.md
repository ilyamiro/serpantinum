---
sidebar_position: 5
title: Bar modules
sidebar_label: Bar modules
slug: /plugins/bar-modules
---

# Bar modules

A module that users add to their bar in **Settings → Bar → General**. Its root is a `BarFace`.

## Manifest entry

```json
"barModules": [
  { "id": "timer", "name": "Timer", "icon": "󰔟", "face": "BarTimer.qml" }
]
```

| Key | Required | Meaning |
| --- | --- | --- |
| `id` | yes | Lowercase letters, digits, `_` or `-`. |
| `face` | yes, unless every look comes from `variants` | The QML file. |
| `name` | no | Shown in the bar settings. Text or `@key`. |
| `icon` | no | A Nerd Font glyph. Defaults to the plugin's icon. |
| `variants` | no | Other looks the user can pick. See [below](#variants). |
| `defaultVariant` | no | The look used before the user picks one. |

## Example

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.tally",
  "name": "Tally",
  "version": "0.1.0",
  "api": 1,
  "contributes": {
    "barModules": [
      { "id": "tally", "name": "Tally", "icon": "󰐕", "face": "BarTally.qml" }
    ]
  }
}
```

`BarTally.qml`:

```qml
import QtQuick
import qs.sdk

BarFace {
    id: root

    readonly property int count: plugin.setting("count", 0)

    tooltip: "Scroll to count, middle click to reset"

    onScrolled: function(delta) {
        if (!root.isPreview) plugin.setSetting("count", root.count + (delta > 0 ? 1 : -1));
    }
    onMiddleClicked: plugin.setSetting("count", 0)

    Grid {
        columns: root.isVertical ? 1 : 2
        spacing: root.s(6)
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter

        PluginIcon {
            text: "󰐕"
            font.pixelSize: root.s(14)
        }

        PluginText {
            text: root.count
            font.pixelSize: root.s(13)
            font.bold: true
        }
    }
}
```

## Try it

Save both files in an empty folder and run `serpantinum plugin link <folder>`. Then drag **Tally** onto the bar in **Settings → Bar → General**.

## Reference

| Member | Meaning |
| --- | --- |
| `plugin` | The [plugin object](./Plugin-object.md). |
| `clicked(mouse)` | Left button. |
| `rightClicked(mouse)` | Right button. |
| `middleClicked(mouse)` | Middle button. |
| `scrolled(delta)` | Mouse wheel. Positive is up. |
| `tooltip` | Text shown on hover, hidden after a click. Empty means no tooltip. |
| `togglePopup(id)` | Opens or closes one of your [popups](./Popups.md), centred on this module. |
| `toggleWindow(id)` | Opens or closes one of your [windows](./Windows.md). |
| `isVertical` | `true` on a left or right bar. |
| `isPreview` | `true` when the module is drawn as a preview in Settings. |
| `isCompact` | `true` when the bar asks for the compact look. |
| `barHeight` | Thickness of the bar. |
| `variant` | Id of the picked look. |
| `padding` | Space around the content. Default `s(12)`. |
| `s(value)` | Scales a size the way the bar does. |

To hide the module when it has nothing to show, declare `property bool isFaceVisible` on the root and set it to `false`.

## Vertical bars

On a left or right bar the module is as wide as the bar and as tall as its content. Test both. Put items in a `Grid` whose `columns` depends on `isVertical`, as above, and keep texts short.

## Variants

```json
"barModules": [
  {
    "id": "tally",
    "name": "Tally",
    "variants": {
      "number": { "name": "Number", "face": "BarTally.qml" },
      "dot": { "name": "Dot", "face": "BarTallyDot.qml" }
    },
    "defaultVariant": "number"
  }
]
```

With two or more variants, the module's card in **Settings → Bar → Modules** gets a **Style** picker. Each variant file has a `BarFace` as its root. Variant ids follow the same rule as other ids. A variant may also have an `icon`.

`BarTallyDot.qml`:

```qml
import QtQuick
import qs.sdk

BarFace {
    id: root

    Rectangle {
        width: root.s(10)
        height: width
        radius: width / 2
        color: plugin.theme.mauve
    }
}
```

## Common mistakes

- Setting `implicitWidth`. The content sizes the module for you.
- Anchoring the content to the root, such as `anchors.fill: parent`. The box sizes itself from the content, so the content needs its own size.
- A `MouseArea` over the whole content. It takes the clicks away from `clicked` and `scrolled`.
- Forgetting that there is one face per screen. Shared state belongs in [`PluginMain`](./IPC.md).
- Changing things while `isPreview` is `true`.
