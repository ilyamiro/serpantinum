---
sidebar_position: 12
title: Plugin settings
sidebar_label: Settings
slug: /plugins/settings
---

# Plugin settings

Options for your plugin, shown at the top of its details in **Settings → Plugins**. There are two ways: list them in the manifest, or write your own page.

Settings about a [bar module](./Bar-modules.md#settings) can be on the page of that module instead. If you need a whole page in the settings window, add a [settings tab](./Settings-tabs.md). To add to a page the shell already has, such as **General**, use a [settings card](./Settings-cards.md).

## From the manifest

```json
"settings": [
  { "key": "name", "type": "text", "label": "Name", "default": "" }
]
```

`contributes.settings` is this list. The shell builds the page from it.

### Example

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.greeting",
  "name": "Greeting",
  "version": "0.1.0",
  "api": 1,
  "contributes": {
    "barModules": [
      { "id": "greeting", "name": "Greeting", "face": "BarGreeting.qml" }
    ],
    "settings": [
      { "key": "name", "type": "text", "label": "Your name", "default": "friend" },
      { "key": "loud", "type": "switch", "label": "Shout", "default": false },
      { "key": "marks", "type": "number", "label": "Exclamation marks", "default": 1, "min": 1, "max": 5, "showIf": { "loud": true } },
      {
        "key": "word",
        "type": "select",
        "label": "Greeting",
        "default": "hi",
        "options": [
          { "value": "hi", "label": "Hi" },
          { "value": "hello", "label": "Hello" }
        ]
      }
    ]
  }
}
```

`BarGreeting.qml`:

```qml
import QtQuick
import qs.sdk

BarFace {
    id: root

    readonly property string line: {
        const base = (plugin.setting("word") === "hi" ? "Hi " : "Hello ") + plugin.setting("name");
        return plugin.setting("loud") ? base.toUpperCase() + "!".repeat(plugin.setting("marks")) : base;
    }

    PluginText {
        text: root.line
        font.pixelSize: root.s(13)
    }
}
```

Read values with `plugin.setting(key)`. It returns the manifest's `default` until the user changes the value. Bindings update on their own.

To try it, save both files in an empty folder, run `serpantinum plugin link <folder>` and drag **Greeting** onto the bar. Then open the plugin in **Settings → Plugins**.

### The four types

| Type | Control | `default` | Extra fields |
| --- | --- | --- | --- |
| `switch` | On and off | `true` or `false` | |
| `number` | Stepper | a number | `min` and `max` (required), `step`, `decimals`, `suffix` |
| `text` | Text field | a string | |
| `select` | List | one of the values | `options`: `[{ "value", "label" }]`, `swatches` |

Every setting needs `key`, `type`, `label` and `default`. `description` adds a line under the label. A key starts with a letter and has letters, digits and `_`.

`"swatches": true` shows a `select` as a row of color squares, like the accent color of a bar module. Every option's value must be the name of a theme color, such as `mauve`, `teal` or `text`. Keep the labels: a shell that does not know `swatches` yet shows the normal list.

`label`, `description`, `suffix` and option labels may be `@key` for [translation](./Guidelines.md#translations).

### showIf

`"showIf": { "loud": true }` shows the setting only while `loud` is `true`. With several keys, all must match. The value must be the same type: `true`, not `"true"`.

## Your own page

Set `contributes.settings` to a QML file instead of a list. Its root is a `SettingsPage`, a column layout. Use this when you need more than the four types.

In the manifest:

```json
"contributes": {
  "settings": "MySettings.qml"
}
```

`MySettings.qml`:

```qml
import QtQuick
import QtQuick.Layouts
import qs.sdk

SettingsPage {
    RowLayout {
        Layout.fillWidth: true

        PluginText {
            Layout.fillWidth: true
            text: "Shout"
        }

        PluginSwitch {
            settingKey: "loud"
            defaultValue: false
        }
    }

    PluginInput {
        Layout.fillWidth: true
        settingKey: "name"
        defaultValue: "friend"
        placeholderText: "Your name"
    }
}
```

A control with a `settingKey` loads and saves by itself. See the [SDK controls](./SDK.md#controls), and put them in [settings rows](./SDK.md#settings-rows) so the page looks like the shell's own. With your own page there are no manifest defaults, so pass the same default everywhere you call `plugin.setting(key, default)`.

## Common mistakes

- Reading `plugin.settings.name` and expecting the default. Only `plugin.setting("name")` applies it.
- A `number` without `min` and `max`.
- Expecting the page to show while the plugin is off. It shows only while the plugin is loaded.
- Using these for one desktop widget. See [widget settings](./Desktop-widgets.md#settings-of-one-widget).
