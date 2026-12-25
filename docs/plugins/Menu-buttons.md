---
sidebar_position: 11
title: Menu buttons
sidebar_label: Menu buttons
slug: /plugins/menu-buttons
---

# Menu buttons

A button for the bar's menu module. It needs no QML of its own. Users add it like the built-in buttons: in **Settings → Bar → Modules**, on the menu module's card, drag it from **Available** to **Shown**.

## Manifest entry

```json
"menuItems": [
  { "id": "hello", "name": "Say hello", "icon": "󰙃", "action": { "ipc": "hello" } }
]
```

| Key | Required | Meaning |
| --- | --- | --- |
| `id` | yes | Lowercase letters, digits, `_` or `-`. |
| `action` | yes | What a click does. |
| `name`, `icon` | no | Label and glyph. |

`action` has exactly one of:

| Action | A click |
| --- | --- |
| `{ "ipc": "method", "args": [] }` | Calls that function of your [`Ipc`](./IPC.md) with those arguments. |
| `{ "window": "id" }` | Opens or closes that [window](./Windows.md). |
| `{ "popup": "id" }` | Opens or closes that [popup](./Popups.md). |

## Example

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.button",
  "name": "Button",
  "version": "0.1.0",
  "api": 1,
  "main": "Main.qml",
  "contributes": {
    "menuItems": [
      { "id": "hello", "name": "Say hello", "icon": "󰙃", "action": { "ipc": "hello" } }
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
        function hello() {
            root.plugin.notify("Hello", "");
        }
    }
}
```

## Try it

Save both files in an empty folder and run `serpantinum plugin link <folder>`. The menu module must be on your bar. Add **Say hello** to it and click it.

## Common mistakes

- Two actions in one button, or none. The button is skipped.
- An `ipc` action without `main`, or with a function outside `Ipc`.
