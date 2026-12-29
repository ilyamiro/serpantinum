---
sidebar_position: 11.7
title: Dock and desktop
sidebar_label: Dock and desktop
slug: /plugins/dock-and-desktop
---

# Dock and desktop

A plugin can put items on the dock, and entries in the menu of a dock app and in the right click menu of the desktop. They are [window additions](./Window-additions.md), which explains the manifest list and what all of them have in common.

| `place` | Is a | Where |
| --- | --- | --- |
| `dock.item` | part, `DockItem` | At the end of the dock, after a line |
| `dock.menu` | button | In the menu of an app on the dock, or on each of its windows |
| `desktop.menu` | button | In the desktop's right click menu, above **Settings** |

## Example

A trash bin on the dock that shows how full it is, an entry that remembers an app, a button that writes down the title of a window, and one in the desktop menu.

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.trash",
  "name": "Trash",
  "version": "0.1.0",
  "api": 1,
  "icon": "󰩹",
  "permissions": ["exec"],
  "programs": ["gio"],
  "main": "Main.qml",
  "contributes": {
    "additions": [
      { "id": "bin", "place": "dock.item", "name": "Trash", "icon": "󰩹", "file": "TrashItem.qml" },
      { "id": "about", "place": "dock.menu", "name": "Count windows", "icon": "󰋽", "action": { "ipc": "about" } },
      { "id": "title", "place": "dock.menu", "for": ["window"], "name": "Show the whole title", "icon": "󰗧", "action": { "ipc": "title" } },
      { "id": "refresh", "place": "desktop.menu", "name": "Check the trash", "icon": "󰑐", "action": { "ipc": "refresh" } }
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

    property int count: 0

    function countFiles() {
        plugin.exec(["gio", "list", "trash:///"], (code, out) => {
            if (code === 0) count = out.split("\n").filter(line => line !== "").length;
        });
    }

    onLoaded: countFiles()

    Ipc {
        function refresh(): string {
            root.countFiles();
            return "ok";
        }

        function about(item: var) {
            root.plugin.notify(item.name, item.windows.length + " open");
        }

        function title(item: var) {
            root.plugin.notify(item.appId, item.title);
        }
    }
}
```

`TrashItem.qml`:

```qml
import QtQuick
import qs.sdk

DockItem {
    icon: plugin.main.count > 0 ? "󰩹" : "󰩺"
    badge: plugin.main.count > 0 ? String(plugin.main.count) : ""
    onClicked: plugin.openUrl("trash:///")
    onRightClicked: plugin.main.countFiles()
}
```

## Try it

Save the files in an empty folder and run `serpantinum plugin link <folder>`. The dock has to be on, in **Settings → Dock**. Right click an app on it, and right click the desktop.

## Dock item

`DockItem` draws nothing itself. You set its properties, and the shell makes an item that looks and moves like the apps.

| Member | Meaning |
| --- | --- |
| `icon` | A Nerd Font glyph. The one from the manifest if empty. |
| `image` | A picture instead, such as `plugin.dir + "bin.svg"`. Goes before `icon`. |
| `color` | Colour of the glyph. |
| `badge` | A few characters in the corner. Empty for none. |
| `running` | Shows the dot of a running app. |
| `clicked()`, `rightClicked()`, `middleClicked()` | Signals. |

- `badge` gets as wide as the item at most. Three characters fit well.
- There is one copy per screen with a dock. Keep the state in [`PluginMain`](./IPC.md).
- `active` is `true` while the dock is there, also while it is hidden at the edge.
- The user cannot move the items. While they edit the dock, the items are hidden.
- A dock without apps stays hidden, also when a plugin adds an item.
- The dock module of the bar does not show them. Offer a [bar module](./Bar-modules.md) too if that matters.

A right click can open a [popup](./Popups.md) with `plugin.popups.toggle("menu")`. It opens next to the bar, not at the item.

## Dock app menu

A [button](./Window-additions.md#buttons) in the menu that opens with a right click on an app. What [`for`](./Window-additions.md#only-for-some-items) says decides where it goes:

| `for` | Where |
| --- | --- |
| left out, or `["app"]` | An entry at the end of the menu, with name and icon. Up to six. |
| `["window"]` | An icon on each open window of the app, shown while the mouse is over it. Up to three. |
| `["app", "window"]` | Both. |

An `ipc` action gets the app or the window as its last argument, and `kind` tells which:

| Field of an app | Meaning |
| --- | --- |
| `kind` | `app` |
| `desktopId` | Name of its desktop file, such as `org.gnome.Nautilus`. |
| `name`, `icon` | As on the dock. `icon` is an icon name or a path. |
| `pinned` | Whether it stays on the dock when it is closed. |
| `windows` | Its open windows, each as below. |

| Field of a window | Meaning |
| --- | --- |
| `kind` | `window` |
| `id` | The id the compositor uses. Pass it to `plugin.compositor.focusWindow`. |
| `title`, `appId`, `desktopId` | Which window it is. |
| `workspace`, `monitor` | Where it is. |
| `focused` | Whether it has the focus. |

The menu closes with the click.

## Desktop menu

A [button](./Window-additions.md#buttons) with your `name` and `icon`. Up to six are shown, for all plugins together. They are not there when the menu was opened on a desktop widget.

An `ipc` action gets where the user clicked as its last argument:

| Field | Meaning |
| --- | --- |
| `monitor` | Name of the screen, such as `DP-1`. |
| `x`, `y` | Position on that screen. |

## Common mistakes

- Asking for the state in `DockItem`, once per screen. Ask in `PluginMain`.
- `name` that is a whole sentence. The menus are narrow, two or three words fit.
- Expecting `workspace` or `monitor` everywhere. A compositor that does not tell them gives an empty text.
- An entry in the desktop menu for something that has nothing to do with the desktop. A [menu button](./Menu-buttons.md) or a keybinding is better.
