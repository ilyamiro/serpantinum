---
sidebar_position: 13
title: Background code and IPC
sidebar_label: Background code and IPC
slug: /plugins/ipc
---

# Background code and IPC

`main` names a file that is created once when the plugin loads, and lives until it is unloaded. Put shared state there. Functions inside its `Ipc` object can be called from the terminal, a keybinding or a script.

## Manifest entry

```json
"main": "Main.qml"
```

This is a top-level key, not part of `contributes`.

## Example

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.counter",
  "name": "Counter",
  "version": "0.1.0",
  "api": 1,
  "main": "Main.qml",
  "contributes": {
    "barModules": [
      { "id": "counter", "name": "Counter", "face": "BarCounter.qml" }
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

    Ipc {
        function add(by: int) {
            root.count += by;
        }

        function status(): string {
            return "Count: " + root.count;
        }
    }
}
```

`BarCounter.qml`:

```qml
import QtQuick
import qs.sdk

BarFace {
    id: root

    onClicked: if (plugin.main) plugin.main.count++

    PluginText {
        text: plugin.main ? plugin.main.count : 0
        font.pixelSize: root.s(13)
    }
}
```

All other files reach the instance as `plugin.main`. It is `null` when there is no `main` or it failed to load.

## Try it

Save the three files in an empty folder, run `serpantinum plugin link <folder>`, and use the commands [below](#calling-a-method).

## PluginMain

| Member | Meaning |
| --- | --- |
| `plugin` | The [plugin object](./Plugin-object.md). |
| `loaded()` | Signal. The plugin is set up. |
| `unloading()` | Signal. The plugin is about to stop: it was turned off, removed or updated, or the shell reloads. Save things here. |

## Calling a method

```sh
serpantinum plugin ipc yourname.counter              # list methods
serpantinum plugin ipc yourname.counter status
serpantinum plugin ipc yourname.counter add 5
```

The plugin must be loaded. Otherwise the answer is `error: plugin not loaded`.

The same calls through the shell's `plugins` IPC target:

```sh
serpantinum ipc call plugins call yourname.counter add '{"args":[5]}'
serpantinum ipc call plugins list yourname.counter
```

With `serpantinum ipc call`, pass the arguments as `{"args":[...]}`, or pass one plain value.

## Arguments and return values

Each argument is read as JSON if it can be, otherwise as a string. `5` is a number, `true` is a boolean, `hello` is a string. To send the string `5`, quote it as JSON: `'"5"'`.

| You return | The caller sees |
| --- | --- |
| A string | The string |
| Nothing or `null` | Nothing |
| Anything else | JSON |

Keep arguments under 16 KB and answers under 64 KB. Larger ones can hang or fail. For more data, pass the path of a file.

An exception prints `error: <message>`. A missing method prints `error: unknown method`. From `serpantinum plugin ipc`, any answer that starts with `error:` gives exit code `1`, so a method of yours can report a failure the same way.

Only functions declared inside an `Ipc` object can be called. Names that start with `_` or `on`, or end in `Changed`, are not listed. With several `Ipc` objects, the first one that has the function answers.

## Windows and popups

No code is needed to control them from outside:

```sh
serpantinum plugin window <id> <window> open|close|toggle
serpantinum plugin popup <id> <popup> open|close|toggle
```

## Calling the shell from a plugin

With the `ipc` [permission](./Permissions.md), `plugin.ipcCall(target, method, args, callback)` calls any IPC target, including other plugins:

```qml
plugin.ipcCall("plugins", "call", ["other.plugin", "status", ""], function(ok, output) {
    plugin.log.info(output);
});
```

## Common mistakes

- Using `plugin.main` without checking it for `null` in code that must not fail.
- Putting functions on `PluginMain` itself and expecting to call them from the terminal. They go inside `Ipc`.
- Timers that run all day for nothing. See [Guidelines](./Guidelines.md#performance).
