---
sidebar_position: 9
title: Launcher results
sidebar_label: Launcher results
slug: /plugins/launcher
---

# Launcher results

Your plugin can answer what the user types in the launcher, or add a tab of its own next to Applications, Files, Emojis and Windows. The root is a `LauncherProvider`.

## Manifest entry

```json
"launcher": [
  { "id": "greet", "name": "Greetings", "file": "Greetings.qml", "prefix": "hi ", "global": false }
]
```

| Key | Required | Meaning |
| --- | --- | --- |
| `id` | yes | Lowercase letters, digits, `_` or `-`. |
| `file` | yes | The QML file. |
| `prefix` | no | Typing it in the Applications tab shows only your results. |
| `global` | no | Also answer searches without the prefix. |
| `tab` | no | `true` adds a tab named `name` that shows only your results. |
| `placeholder` | no | The hint in the empty search field while your tab is open. |
| `name`, `icon` | no | The icon is used for items that have none. |

Set at least one of `prefix`, `global` and `tab`. With none of them, the provider is never asked. `name` and `placeholder` can be [translated](./Manifest.md) like other texts.

## Example

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.greet",
  "name": "Greetings",
  "version": "0.1.0",
  "api": 1,
  "contributes": {
    "launcher": [
      { "id": "greet", "name": "Greetings", "icon": "󰙃", "prefix": "hi ", "file": "Greetings.qml" }
    ]
  }
}
```

`Greetings.qml`:

```qml
import QtQuick
import qs.sdk

LauncherProvider {
    readonly property var names: ["Ada", "Grace", "Linus"]

    function query(text) {
        const needle = text.trim().toLowerCase();
        return names
            .filter(name => name.toLowerCase().indexOf(needle) >= 0)
            .map(name => ({ id: name, title: "Say hi to " + name, subtitle: "Sends a notification" }));
    }

    function activate(item) {
        plugin.notify("Hi " + item.id, "");
        return true;
    }
}
```

## Try it

Save both files in an empty folder and run `serpantinum plugin link <folder>`. Open the launcher, type `hi ` and press Enter on a name.

## Reference

| Member | Meaning |
| --- | --- |
| `plugin` | The [plugin object](./Plugin-object.md). |
| `providerId` | The id from the manifest. |
| `query(text)` | Return a list of items. With a prefix, `text` is what follows it. |
| `publish(text, items)` | Send results later, for slow sources. |
| `activate(item)` | The user picked an item. Return `false` to keep the launcher open. |

Item fields:

| Field | Meaning |
| --- | --- |
| `id` | Tells items apart. |
| `title`, `subtitle` | The two lines shown. |
| `icon` | A Nerd Font glyph, or an icon name such as `firefox`. |
| `iconPath` | Path to an image. Wins over `icon`. |

A tab shows up to 200 results. With the prefix you get up to 50. Without it, a `global` provider adds up to 5 after the built-in ones, and is not asked for an empty search or one starting with `>` or `?`.

## A tab of your own

A tab is a list the user can open and search. This one keeps snippets:

```json
"launcher": [
  { "id": "snippets", "name": "Snippets", "icon": "󰅌", "file": "Snippets.qml", "tab": true, "placeholder": "Search your snippets..." }
]
```

```qml
import QtQuick
import qs.sdk

LauncherProvider {
    readonly property var snippets: [
        { id: "mail", title: "Work email", subtitle: "me@example.com", icon: "󰇮" },
        { id: "address", title: "Address", subtitle: "Example street 4", icon: "󰋜" }
    ]

    function query(text) {
        const needle = text.trim().toLowerCase();
        return snippets.filter(item => item.title.toLowerCase().indexOf(needle) >= 0);
    }

    function activate(item) {
        plugin.log.info("Picked " + item.id);
        return true;
    }
}
```

`query` gets an empty `text` when the tab opens, so return the whole list then. A plugin can add several tabs, one for each entry.

## Slow results

Return nothing from `query` and call `publish` when the answer arrives, with the same `text` you were given. Late answers for older text are ignored.

```qml
import QtQuick
import qs.sdk

LauncherProvider {
    id: root

    function query(text) {
        plugin.fetch("https://api.github.com/search/repositories?per_page=5&q=" + encodeURIComponent(text), {}, function(status, body, json) {
            if (status === 200 && json) root.publish(text, json.items.map(repo => ({ id: repo.html_url, title: repo.full_name })));
        });
        return [];
    }

    function activate(item) {
        plugin.openUrl(item.id);
        return true;
    }
}
```

This needs `"permissions": ["network"]` and a prefix or a tab.

## Common mistakes

- Slow work inside `query`. It runs on every key press and blocks the shell.
- A request per key press from a `global` provider. Use a prefix or a tab for anything online.
- Publishing with a different `text` than the one received.
