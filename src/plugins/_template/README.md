# Serpantinum plugin template

A working plugin that uses only `import qs.sdk`. Copy it to start your own.

## Start a plugin

```
serpantinum plugin new yourname.yourplugin ./yourplugin
serpantinum plugin link ./yourplugin
serpantinum plugin validate ./yourplugin
```

`new` copies this template and sets the manifest id. `link` makes the shell load your folder in place,
so edits show up after `Reload` in Settings, Plugins.

## What is inside

| File | Purpose |
|---|---|
| `serpantinum-plugin.json` | Manifest: id, permissions and everything the plugin contributes |
| `i18n/en.json` | Strings. Use `plugin.t("key", "Fallback")`; `@key` in the manifest resolves the same way |
| `Main.qml` | `PluginMain`: long-lived state, a timer and an `Ipc` object |
| `BarClock.qml` | `BarFace`: a bar module |
| `WidgetStats.qml` | `Widget`: a desktop widget that reads `plugin.system` |
| `Panel.qml` | `PluginWindow`: a layer-shell window, toggled from the bar module |
| `StatsPopup.qml` | `Popup`: a bar-anchored popup, opened with `plugin.popups.toggle("stats")` |
| `TemplateProvider.qml` | `LauncherProvider`: answers launcher queries that start with `t ` |
| `CounterTab.qml` | `QuickActionTab`: a tab in the quick actions panel |
| `Settings.qml` | `SettingsPage`: shown in Settings, Plugins. `PluginSwitch` with `settingKey` saves itself |

## Things to know

- Every root type gets the `plugin` object. It carries settings, `t()`, theme helpers, `s()` and the
  APIs you asked for in `permissions`.
- An API you did not request, or the user revoked, is `null`. Guard for it, as `WidgetStats.qml` does.
- Methods declared inside `Ipc` are callable with
  `serpantinum plugin ipc yourname.yourplugin <method> [args...]`.
- Left click on the bar clock toggles the panel, right click toggles the stats popup.
- The manifest also adds a menu item that opens the panel. It shows in the bar menu module once you add it in the bar menu editor.
- Open the panel from the terminal with `serpantinum plugin window yourname.yourplugin panel toggle`.
- The content of a `BarFace` is sized automatically, with `padding` around it. Set `implicitWidth` or `targetLength` only to override that.
