---
sidebar_position: 3
title: Manifest
sidebar_label: Manifest
slug: /plugins/manifest
---

# Manifest

Every plugin has a `serpantinum-plugin.json` at its root. It names the plugin, says what it needs and lists what it contributes.

```json
{
  "schema": 1,
  "id": "someone.pomodoro",
  "name": "@name",
  "version": "1.2.0",
  "description": "Focus timer with a bar module, a widget and a panel",
  "authors": ["someone"],
  "license": "MIT",
  "homepage": "https://github.com/someone/pomodoro",
  "serpantinum": ">=2.6.0",
  "api": 1,
  "icon": "󰔟",
  "i18n": "i18n",
  "permissions": ["media", "notifications"],
  "main": "Main.qml",
  "contributes": {
    "barModules": [{ "id": "timer", "name": "@bar_name", "icon": "󰔟", "face": "BarTimer.qml" }],
    "settings": "Settings.qml"
  }
}
```

## Fields

| Field | Required | Meaning |
| --- | --- | --- |
| `schema` | yes | The manifest format. Always `1`. |
| `id` | yes | Lowercase letters, digits and hyphens in words joined by dots, with at least two words and 3 to 64 characters: `someone.pomodoro`. |
| `name` | yes | The display name. A non-empty string, or an `@key` from the plugin's catalogue. |
| `version` | yes | A [semantic version](https://semver.org), such as `1.2.0`. |
| `api` | yes | The SDK version the plugin is written for, a positive integer. Currently `1`. The shell refuses plugins that ask for a newer one. |
| `description` | no | One sentence. A string or an `@key`. |
| `authors` | no | An array of names. |
| `license` | no | A license name, such as `MIT`. |
| `homepage` | no | A URL. |
| `serpantinum` | no | The Serpantinum versions it works with, as a [semver requirement](https://docs.rs/semver/latest/semver/struct.VersionReq.html): `>=2.6.0`, `^2.6`. Installing fails on other versions with "requires Serpantinum …". |
| `icon` | no | A Nerd Font glyph, or a relative path to an image. |
| `i18n` | no | A folder of translations. It must hold a valid `en.json`, and may hold `<language>.json` files. |
| `permissions` | no | An array of [permission ids](./Permissions.md). |
| `main` | no | A QML file whose root is a `PluginMain`. It is created when the plugin loads. |
| `contributes` | no | What the plugin adds. See below. |

Other top-level keys are allowed and only produce a warning.

### Files

Everything that names a file must name one inside the plugin folder: `main`, the `i18n` folder, `icon` when it contains a dot, and every string under `contributes` that ends in `.qml`, `.js`, `.svg`, `.png`, `.jpg`, `.jpeg` or `.webp`. Paths are relative, contain no `..`, point at existing files, and may not leave the folder through a link. The folder as a whole may not contain links that leave it, a `.gitmodules` file, or more than 50 MB.

### Translations

A value that starts with `@` is a key in the plugin's catalogue: `"name": "@bar_name"` shows `bar_name` from `i18n/<language>.json`, then from `i18n/en.json`. A plain string is shown as it is. In QML, `plugin.t("key", "Fallback")` reads the same catalogue.

```json
{
  "name": "Pomodoro",
  "bar_name": "Timer"
}
```

## Contributions

Core checks only the generic rules above and the files named under `contributes`. The shell reads `contributes` itself, skipping with a warning what it does not know, so a plugin written for a newer `api` still loads on an older shell. Contribution ids are local to the plugin: the shell registers them as `p:<plugin id>/<local id>`.

### Bar modules

```json
"barModules": [
  {
    "id": "timer",
    "name": "@bar_name",
    "icon": "󰔟",
    "face": "BarTimer.qml",
    "variants": { "pill": { "name": "@bar_pill", "face": "BarTimerPill.qml" } },
    "defaultVariant": "pill"
  }
]
```

The face's root is a `BarFace`. Users add the module in the bar settings.

### Widgets

```json
"widgets": [
  {
    "id": "timer",
    "name": "@widget_name",
    "icon": "󰔟",
    "category": "time",
    "defaultWidth": 260,
    "defaultHeight": 120,
    "variants": { "ring": { "file": "WidgetRing.qml", "label": "@widget_ring" } },
    "defaultVariant": "ring"
  }
]
```

Each variant's file has a `Widget` as its root. Sizes are unscaled pixels.

### Windows

```json
"windows": [{ "id": "panel", "file": "Panel.qml", "autostart": false, "perScreen": false }]
```

The root is a `PluginWindow`. `autostart` opens it when the plugin loads, and `perScreen` creates one for every screen. Open it from QML with `plugin.windows.toggle("panel")`, or from a shell with `serpantinum plugin window <id> panel toggle`.

### Popups

```json
"popups": [{ "id": "stats", "file": "StatsPopup.qml", "width": 420, "height": 360, "anchor": "bar" }]
```

The root is a `Popup`. `anchor` is `bar` (the default, next to the bar like the network and volume popups) or `center`. `width` and `height` are unscaled pixels and default to 420 and 360.

### Launcher providers

```json
"launcher": [
  { "id": "notes", "name": "@launcher_name", "icon": "󰎞", "prefix": "n ", "file": "NotesProvider.qml", "global": false }
]
```

The root is a `LauncherProvider`. With a `prefix`, typing it in the launcher shows only this provider's results, and the prefix is removed before the query reaches the provider. With `global: true` the provider also answers queries without its prefix, with at most 5 results after the apps.

### Quick actions

```json
"quickActions": [{ "id": "counter", "name": "@qa_name", "icon": "󰐕", "file": "CounterTab.qml" }]
```

The root is a `QuickActionTab`. It becomes a tab of the floating quick actions panel.

### Menu items

```json
"menuItems": [{ "id": "panel", "name": "@menu_name", "icon": "󰍜", "action": { "window": "panel" } }]
```

A button for the bar's menu module. It shows up in the bar menu editor, and appears in the bar once the user adds it, like the built-in items. The `action` has exactly one of:

| Action | Does |
| --- | --- |
| `{ "ipc": "method", "args": [] }` | Calls a method of the plugin's `Ipc`. |
| `{ "window": "id" }` | Toggles one of its windows. |
| `{ "popup": "id" }` | Toggles one of its popups. |

### Settings page

```json
"settings": "Settings.qml"
```

The root is a `SettingsPage`. It is shown in the plugin's details in the settings while the plugin is loaded.

## Versions

Bump `version` for every release and tag it, as described in [Publishing](./Publishing.md). Updates compare commits, not versions, but the version is what people see.
