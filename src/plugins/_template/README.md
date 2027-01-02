# Serpantinum plugin template

A small counter: a bar module, a popup, a desktop widget, settings and terminal commands. It asks
for no permissions and imports only `qs.sdk`.

## Start a plugin

```sh
serpantinum plugin new yourname.counter ./counter
serpantinum plugin link ./counter
serpantinum plugin validate ./counter
```

`new` copies this template and sets the id in the manifest. `link` makes the shell load your folder
in place. It reloads by itself when you save a file.

## What is inside

| File | What it is |
| --- | --- |
| `serpantinum-plugin.json` | The manifest: id, what the plugin adds and its settings |
| `i18n/en.json` | The texts. `plugin.t("key", "Fallback")` in QML, `@key` in the manifest |
| `Main.qml` | `PluginMain`: the count, and `Ipc` methods for the terminal |
| `BarCounter.qml` | `BarFace`: the bar module, with a tooltip. Click opens the popup |
| `CounterPopup.qml` | `Popup`: the popup |
| `CounterWidget.qml` | `Widget`: the desktop widget, with its own "Show title" option |

## Try it

- Add the module in Settings, Bar. Add the widget in the widget editor.
- `serpantinum plugin ipc yourname.counter add`
- `serpantinum plugin popup yourname.counter counter toggle`

Before you publish, change the name, description and author, and add a `preview.png`
(or `.jpg`, `.jpeg`, `.webp`) that you made, at most 5 MiB and about 1280x800. Without it the plugin
cannot be published. Until then `validate` and `link` warn about it.

The full guide is at https://serpantinum.dev/plugins
