---
sidebar_position: 6
title: Desktop widgets
sidebar_label: Desktop widgets
slug: /plugins/desktop-widgets
---

# Desktop widgets

A widget that users place and resize on the desktop with the widget editor, or on the [lock screen](#on-the-lock-screen) with the lock screen editor. Its root is a `Widget`, which fills the space the user gives it.

## Manifest entry

```json
"widgets": [
  {
    "id": "clock",
    "name": "Big clock",
    "file": "ClockWidget.qml",
    "category": "time",
    "defaultWidth": 260,
    "defaultHeight": 120,
    "settings": []
  }
]
```

| Key | Required | Meaning |
| --- | --- | --- |
| `id` | yes | Lowercase letters, digits, `_` or `-`. |
| `file` | yes, unless `variants` is given | The QML file. |
| `variants` | no | Looks to choose from: `{ "id": { "file", "label", "icon" } }`. Used instead of `file`. |
| `defaultVariant` | no | The look a new widget starts with. |
| `name` | no | Text or `@key`. |
| `icon` | no | A Nerd Font glyph. |
| `category` | no | `time`, `media`, `system` or `info`. Anything else puts it under **Plugins**. |
| `defaultWidth`, `defaultHeight` | no | Size of a new widget in pixels. Default 250 and 120. |
| `settings` | no | Options of one widget, shown in the widget editor. |

## Example

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.clock",
  "name": "Big clock",
  "version": "0.1.0",
  "api": 1,
  "contributes": {
    "widgets": [
      {
        "id": "clock",
        "name": "Big clock",
        "category": "time",
        "file": "ClockWidget.qml",
        "defaultWidth": 260,
        "defaultHeight": 120,
        "settings": [
          { "key": "showSeconds", "type": "switch", "label": "Seconds", "default": false }
        ]
      }
    ]
  }
}
```

`ClockWidget.qml`:

```qml
import QtQuick
import qs.sdk

Widget {
    id: root

    property bool showSeconds: false
    property date now: new Date()

    minWidth: 140
    minHeight: 60

    Timer {
        interval: root.showSeconds ? 1000 : 5000
        running: root.visible && !root.previewMode
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    PluginCard {
        anchors.fill: parent

        PluginText {
            anchors.centerIn: parent
            text: Qt.formatTime(root.now, root.showSeconds ? "hh:mm:ss" : "hh:mm")
            font.pixelSize: Math.max(10, Math.min(root.height * 0.45, root.width * 0.2))
            font.bold: true
        }
    }
}
```

## Try it

Save both files in an empty folder and run `serpantinum plugin link <folder>`. Right click the desktop to open the widget editor, and add **Big clock**.

## Settings of one widget

Each widget on the desktop keeps its own values. They reach the face as **properties with the same name as the key**. Declare each one with a default, as `showSeconds` above. A key with no matching property does nothing.

The four types and their fields are the same as for [plugin settings](./Settings.md#the-four-types). `label`, `description` and option labels may be `@key`. Widget settings have no `showIf`. Instead, `"variants": ["ring"]` shows a setting only for those variants.

The widget editor shows each setting with its label. A `select` with [`"swatches": true`](./Settings.md#the-four-types) shows its color squares in a row of their own, without the label.

Some keys are taken by the shell, and `validate` rejects them. Among them are `id`, `type`, `variant`, `x`, `y`, `z`, `w`, `h`, `width`, `height`, `opacity`, `rotation`, `scale`, `visible`, `enabled`, `parent`, `data`, `path`, `imagePath`, `anchor`, `anchors`, `state`, `clip`, `focus`, `editing`, `lockScreen` and `previewMode`. It also rejects a key that starts with `on`, ends with `Changed` or starts with a capital letter.

`plugin.setting()` is different: it is one value for the whole plugin, shared by all its widgets.

## Sizes

| Property | Default | Meaning |
| --- | --- | --- |
| `minWidth`, `minHeight` | 60, 30 | Smallest size. |
| `maxWidth`, `maxHeight` | 2000, 800 | Largest size. |
| `minAspect`, `maxAspect` | 0.2, 20 | Smallest and largest width divided by height. |

Draw from `root.width` and `root.height` so the widget looks right at any size.

## Other properties

| Property | Meaning |
| --- | --- |
| `variant` | Id of this widget's look. |
| `previewMode` | `true` when drawn as a small preview. Do not animate or fetch then. |
| `lockScreen` | `true` on the lock screen and in its editor. |
| `editing` | `true` while the widget editor is open. Use it to ignore clicks or to show a sample. |

Declare `property string widgetId: ""` to get an id that is different for every widget on the desktop. A widget on the lock screen can have the same id as one on the desktop, so that both show the same thing. People can add your widget more than once, so if it saves something, put this id in the file name. Declare `property bool wantsKeyboardFocus: true` if the widget has a text field.

Left clicks reach your widget. A right click opens the desktop menu.

## On the lock screen

Every widget can be placed on the lock screen too. You do not have to do anything for it, and the manifest has no key for it. What is different there:

- **It is only looked at.** A click on it opens the password field, like a click next to it. The user can turn on **Allow clicks** for a widget in the lock screen editor, for example to pause music.
- **It never gets the keyboard.** Every key goes to the password field, also when your widget asks for the focus or has a `Shortcut`.
- **It appears just after the screen is locked**, so a slow widget never delays locking. If the shell crashes while the screen is locked and locks again when it starts, plugin widgets are left out until the next unlock.
- **Your plugin keeps running.** `plugin.shell.locked` stays `false` while one of your widgets is on the lock screen.

Anyone who walks past can read the lock screen, and with **Allow clicks** anyone can press your buttons. Hide private details there, and do not offer anything that opens an app or deletes something:

```qml
PluginText {
    text: root.lockScreen ? root.plugin.t("newMessages") : root.lastMessage
}
```

`lockScreen` needs a Serpantinum newer than 2.8.3. In older versions it is `undefined`, which counts as false, and widgets cannot be placed on the lock screen.

## Common mistakes

- A setting with no property of the same name on the face.
- A fast timer that runs when the widget is hidden.
- Fixed pixel sizes that do not follow the widget's size.
