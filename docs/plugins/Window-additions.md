---
sidebar_position: 11.1
title: Window additions
sidebar_label: Overview
slug: /plugins/window-additions
---

# Window additions

An addition is something your plugin puts into one of the shell's own windows: a section in the system panel, a tab in the volume popup, a button in the screenshot toolbar. They all go in one list in the manifest, and `place` says where each one belongs.

Additions only add. A plugin cannot remove, replace or rearrange what the shell already shows there.

## Manifest entry

```json
"additions": [
  { "id": "vpn", "place": "system.toggle", "name": "VPN", "icon": "󰦝", "file": "VpnToggle.qml" },
  { "id": "edit", "place": "wallpaper.item", "name": "Edit", "icon": "󰏫", "action": { "ipc": "edit" } }
]
```

| Key | Required | Meaning |
| --- | --- | --- |
| `id` | yes | Lowercase letters, digits, `_` or `-`. Used once in the list, also across different places. |
| `place` | yes | One of the [places](#places) below. |
| `file` | for parts | The QML file. |
| `action` | for buttons | What a click does. See [Buttons](#buttons). |
| `bands` | for presets | Ten numbers. See [Equalizer presets](./Music-popup.md#equalizer-preset). |
| `for` | no | Limits a button to some items. See [Only for some items](#only-for-some-items). |
| `name` | no | Text or `@key`. The plugin's name if left out. |
| `icon` | no | A Nerd Font glyph. The plugin's icon if left out. |

Always give a `name` and an `icon`. They label the tab or button, and the user sees them in the list where additions are switched off.

## Places

| `place` | Adds | Is a | At most | Page |
| --- | --- | --- | --- | --- |
| `system.section` | A box above the notifications | part | - | [System panel](./System-panel.md#section) |
| `system.toggle` | A quick toggle | part | - | [System panel](./System-panel.md#quick-toggle) |
| `system.slider` | A slider below volume and brightness | part | - | [System panel](./System-panel.md#slider) |
| `system.header` | An icon next to **Logout** | button | 4 | [System panel](./System-panel.md#header-button) |
| `volume.tab` | A tab | part | - | [Volume popup](./Volume-popup.md#tab) |
| `volume.header` | A button by the name at the top | button | 3 | [Volume popup](./Volume-popup.md#buttons) |
| `volume.item` | A button on each device and app | button | 3 | [Volume popup](./Volume-popup.md#buttons) |
| `network.tab` | A tab | part | - | [Network popup](./Network-popup.md#tab) |
| `network.info` | Bubbles around the connection | part | 3 per connection | [Network popup](./Network-popup.md#info-bubbles) |
| `music.tab` | A tab | part | - | [Music popup](./Music-popup.md#tab) |
| `music.preset` | An equalizer preset | preset | - | [Music popup](./Music-popup.md#equalizer-preset) |
| `music.lyrics` | A source of lyrics | part | - | [Music popup](./Music-popup.md#lyrics-source) |
| `wallpaper.source` | An online search | part | - | [Wallpaper picker](./Wallpaper-picker.md#search-source) |
| `wallpaper.filter` | A filter | part | 4 | [Wallpaper picker](./Wallpaper-picker.md#filter) |
| `wallpaper.item` | A button on the selected wallpaper | button | 3 | [Wallpaper picker](./Wallpaper-picker.md#button-on-a-wallpaper) |
| `dock.item` | An item at the end of the dock | part | - | [Dock and desktop](./Dock-and-desktop.md#dock-item) |
| `dock.menu` | An entry in the menu of a dock app | button | 6, and 3 per window | [Dock and desktop](./Dock-and-desktop.md#dock-app-menu) |
| `desktop.menu` | An entry in the desktop's right click menu | button | 6 | [Dock and desktop](./Dock-and-desktop.md#desktop-menu) |
| `screenshot.tool` | A button for the selected area | button | 6 | [Screenshots](./Screenshot-buttons.md#tool) |
| `screenshot.qr` | A button next to a scanned QR code | button | 3 | [Screenshots](./Screenshot-buttons.md#qr-code-button) |

The limits count all plugins together, in the order of the plugin ids. What does not fit is not shown, so do not spread one feature over several buttons.

These windows have entries of their own instead: [launcher](./Launcher.md), [quick actions](./Quick-actions.md), [bar menu](./Menu-buttons.md), [settings pages](./Settings-cards.md). A short message over the screen is [`plugin.osd`](./On-screen-display.md) and needs no entry at all. Nothing can be added to the notifications, the clipboard, the calendar or the power buttons. On the lock screen, people can place your [desktop widgets](./Desktop-widgets.md#on-the-lock-screen).

## Parts

A part is a QML file. Its root is the type named on the page of that place, such as `QuickToggle` or `PanelTab`. All of them have:

| Member | Meaning |
| --- | --- |
| `plugin` | The [plugin object](./Plugin-object.md). |
| `additionId` | The id from the manifest. One file can serve several additions and tell them apart by it. |
| `active` | `true` while the user can see it. |

A window and everything in it is thrown away some time after it closes, and built again when it opens. Keep what has to last in [`PluginMain`](./IPC.md) and read it from there:

```qml
QuickToggle {
    checked: plugin.main ? plugin.main.connected : false
    onClicked: if (plugin.main) plugin.main.toggle()
}
```

That also keeps two copies of a part the same, such as a dock item on two screens.

## Buttons

A button needs no QML of its own. `action` has exactly one of:

| Action | A click |
| --- | --- |
| `{ "ipc": "method", "args": [] }` | Calls that function of your [`Ipc`](./IPC.md). |
| `{ "window": "id" }` | Opens or closes that [window](./Windows.md). |
| `{ "popup": "id" }` | Opens or closes that [popup](./Popups.md). |

Most buttons belong to something: a device, an app, a wallpaper, a picture. With `ipc`, that item is passed as the **last argument**, after your `args`. What is in it is on the page of the place.

```json
{ "id": "edit", "place": "wallpaper.item", "name": "Edit", "icon": "󰏫", "action": { "ipc": "edit", "args": ["gimp"] } }
```

```qml
Ipc {
    function edit(program: string, item: var) {
        root.plugin.log.info("Edit " + item.path + " with " + program);
    }
}
```

Give the item the type `var`. `window` and `popup` do not pass it. If your popup has to know the item, use `ipc`, store the item in `PluginMain` and open the popup from there:

```qml
PluginMain {
    id: root

    property var device: null

    Ipc {
        function details(item: var) {
            root.device = item;
            root.plugin.popups.open("details");
        }
    }
}
```

The item is a snapshot from the moment of the click. It does not change afterwards.

### Only for some items

Buttons on `volume.header`, `volume.item`, `wallpaper.item` and `dock.menu` can say what they are for. Without `for` they are shown on everything, except in the dock menu, where they are only shown for the app.

| `place` | `for` can list |
| --- | --- |
| `volume.header`, `volume.item` | `output`, `input`, `app` |
| `wallpaper.item` | `image`, `video` |
| `dock.menu` | `app`, `window` |

```json
{ "id": "test", "place": "volume.item", "for": ["output"], "name": "Play a test sound", "icon": "󰓃", "action": { "ipc": "test" } }
```

## Example

A note that shows up in two places: a section in the system panel, and an entry in the desktop menu that clears it.

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.note",
  "name": "Note",
  "version": "0.1.0",
  "api": 1,
  "icon": "󰎞",
  "main": "Main.qml",
  "contributes": {
    "additions": [
      { "id": "note", "place": "system.section", "name": "Note", "file": "NoteSection.qml" },
      { "id": "clear", "place": "desktop.menu", "name": "Clear the note", "icon": "󰎟", "action": { "ipc": "clear" } }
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
        function clear() {
            root.plugin.setSetting("note", "");
        }
    }
}
```

`NoteSection.qml`:

```qml
import QtQuick
import QtQuick.Layouts
import qs.sdk

PanelSection {
    PluginInput {
        Layout.fillWidth: true
        settingKey: "note"
        placeholderText: "Write something down"
    }
}
```

## Try it

Save the files in an empty folder and run `serpantinum plugin link <folder>`. Open the system panel and type a note, then right click the desktop and pick **Clear the note**. Saving a file reloads the plugin.

## What the user sees

- The install window says **Additions to windows** in the list of what the plugin adds.
- The additions are there as soon as the plugin is on. Nothing has to be placed.
- **Settings → Plugins** lists them on the plugin's details, under **In the shell's windows**, each with a switch. One that is switched off is not loaded at all.
- Say in your README where to look.

## When something goes wrong

- An entry that breaks a rule is skipped, and the plugin's details show **Skipped invalid additions entry**.
- A file with an error is listed there too, with the line. A tab then says that it could not be loaded. Everything else is just not shown, and the window works as before.
- Errors in a running part go to the shell's output, see [Troubleshooting](./Troubleshooting.md#where-to-look).

## Common mistakes

- Two additions with the same `id`, in different places. The second one is skipped.
- Keeping data in a part. It is gone the next time the window opens.
- Working while `active` is `false`. A window stays loaded for a while after it closes.
- Setting a size on the root of a part. The window decides the width, and for tabs also the height.
- Asking the internet when the window opens and showing nothing until it answers. Ask in `PluginMain`, keep the last answer and show that first.
- Relying on additions in older versions. Serpantinum 2.8.2 may not have them yet: it skips them, reports an unsupported contribution and loads the rest of the plugin. If the plugin is nothing without them, say so in the README.
