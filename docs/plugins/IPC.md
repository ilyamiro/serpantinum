---
sidebar_position: 6
title: IPC
sidebar_label: IPC
slug: /plugins/ipc
---

# IPC

Plugins can expose methods that you call from the terminal, from a keybinding or from a script. Methods are plain QML functions inside an [`Ipc`](./SDK.md#ipc) object.

```qml
PluginMain {
    id: root

    property int count: 0

    Ipc {
        function increment(by: int) { root.count += by; }
        function status(): string { return "Count: " + root.count; }
    }
}
```

## Calling a method

```sh
serpantinum plugin ipc example.template                       # list methods
serpantinum plugin ipc example.template status
serpantinum plugin ipc example.template increment 5
```

The plugin must be loaded. A disabled plugin, or one that failed to load, answers `error: plugin not loaded`.

Under the hood the client calls the shell's `plugins` IPC target:

```sh
serpantinum ipc plugins call example.template increment '{"args":[5]}'
serpantinum ipc plugins list example.template
```

## Arguments

The command line parser of the shell mangles values that start with `[`, so arguments travel in one of two forms:

- An object with an `args` array: `{"args":["a",1,true]}`. This is what `serpantinum plugin ipc` sends.
- A single plain argument: `5`, `hello`.

Each element that is a string is parsed as JSON when possible, otherwise it stays a string. So `"25"` becomes the number 25, `"true"` becomes `true`, and `"hello"` stays `"hello"`. To pass the string `"25"`, quote it as JSON: `'"25"'`.

```sh
serpantinum plugin ipc example.template increment 5
serpantinum plugin ipc example.template greet "Ada Lovelace" '{"loud":true}'
```

Objects and arrays arrive as JavaScript values.

## Return values

A method returns a value to the caller:

| Returned value | Printed output |
| --- | --- |
| A string | The string as is |
| `undefined` or `null` | Nothing |
| Anything else | JSON, for example `42`, `true` or `{"a":1}` |

Errors, including an exception inside your function, print `error: <message>`. Unknown method names print `error: unknown method`.

## Which functions count

Only functions you declare inside an `Ipc` object are callable. The helpers of the type itself are hidden, and so are names that start with an underscore. Use an underscore for functions that are internal to the object.

When a plugin has several `Ipc` objects, the first one that has a function with the requested name handles the call.

## Windows and popups

The shell can open the plugin's windows and popups too:

```sh
serpantinum plugin window example.template panel toggle
serpantinum plugin popup example.template stats open
```

The actions are `open`, `close` and `toggle`. Both commands print `ok`, or `error: ...` when the plugin is not loaded or the action is unknown. The same calls exist on the IPC target:

```sh
serpantinum ipc plugins window example.template panel toggle
serpantinum ipc plugins popup example.template stats toggle
```

From plugin code, use `plugin.windows` and `plugin.popups` instead. Menu items in the bar can run an IPC method, open a window or open a popup with no code. See the `menuItems` section of the [manifest](./Manifest.md).

## Calling other targets from a plugin

A plugin with the `ipc` [permission](./Permissions.md) can call any IPC target of the shell, including other plugins:

```qml
plugin.ipcCall("plugins", "call", ["other.plugin", "status", ""], function(ok, output) {
    plugin.log.info(output);
});
```

## Rescanning

After installing, updating or removing a plugin outside the shell, the CLI tells the running shell to look again. You can do the same yourself:

```sh
serpantinum ipc plugins rescan
```
