---
sidebar_position: 14
title: Manifest
sidebar_label: Manifest
slug: /plugins/manifest
---

# Manifest

`serpantinum-plugin.json` sits at the root of the plugin. It names the plugin and lists what it adds.

```json
{
  "schema": 1,
  "id": "someone.pomodoro",
  "name": "@name",
  "version": "1.2.0",
  "description": "@description",
  "authors": ["someone"],
  "license": "MIT",
  "homepage": "https://github.com/someone/pomodoro",
  "tags": ["productivity"],
  "serpantinum": ">=2.8.0",
  "api": 1,
  "icon": "󰔟",
  "i18n": "i18n",
  "permissions": ["notifications"],
  "main": "Main.qml",
  "contributes": {
    "barModules": [{ "id": "timer", "name": "@bar_name", "face": "BarTimer.qml" }]
  }
}
```

## Fields

| Field | Required | Rule |
| --- | --- | --- |
| `schema` | yes | The number `1`. |
| `id` | yes | 3 to 64 characters: lowercase letters, digits and hyphens in words joined by dots, at least two words. |
| `name` | yes | A string that is not empty, or an `@key`. |
| `version` | yes | A [semantic version](https://semver.org), such as `1.2.0`. |
| `api` | yes | A positive integer: the SDK version you wrote for. It is `1`. A shell with an older SDK will not load the plugin. |
| `description` | no | String. |
| `authors` | no | Array of strings. |
| `license` | no | String. |
| `homepage` | no | String. |
| `tags` | no | Array of strings. Copied to the marketplace, where search looks at them. |
| `serpantinum` | no | A [version requirement](https://docs.rs/semver/latest/semver/struct.VersionReq.html) such as `>=2.8.0`. Installing on another version fails. |
| `icon` | no | A Nerd Font glyph, or a path to an image. A value with a dot is read as a path. |
| `i18n` | no | A folder with a valid `en.json`, and optionally `<language>.json` files. |
| `permissions` | no | Array of [permission ids](./Permissions.md). |
| `main` | no | A QML file whose root is a [`PluginMain`](./IPC.md). |
| `contributes` | no | Object: what the plugin adds. |

Other top-level keys give a warning.

Ids starting with `serpantinum.` are reserved. Installing one from someone else's repository fails.

## Contributions

| Key | Value | Page |
| --- | --- | --- |
| `barModules` | array | [Bar modules](./Bar-modules.md) |
| `widgets` | array | [Desktop widgets](./Desktop-widgets.md) |
| `popups` | array | [Popups](./Popups.md) |
| `windows` | array | [Windows](./Windows.md) |
| `launcher` | array | [Launcher results](./Launcher.md) |
| `quickActions` | array | [Quick action tabs](./Quick-actions.md) |
| `menuItems` | array | [Menu buttons](./Menu-buttons.md) |
| `settings` | a `.qml` path or an array | [Settings](./Settings.md) |
| `settingsTabs` | array | [Settings tabs](./Settings-tabs.md) |
| `settingsCards` | array | [Settings cards](./Settings-cards.md) |
| `additions` | array | [Window additions](./Window-additions.md) |

Every entry in the arrays needs an `id` made of lowercase letters, digits, `_` and `-`, used once per array. Use the same rule for variant ids. Capital letters are not allowed.

A key the shell does not know is skipped and reported as a problem of the plugin.

## Settings entries

For `contributes.settings` and for `widgets[].settings`:

| Field | Rule |
| --- | --- |
| `key` | Required. Starts with a letter, then letters, digits and `_`. Used once. |
| `type` | Required. `switch`, `number`, `text` or `select`. |
| `label` | Required string. |
| `default` | Required. A boolean, number or string to match the type, or one of the option values. |
| `min`, `max` | Required numbers for `number`. |
| `options` | Required for `select`: a list that is not empty, each with a `value` (string, number or boolean) and a string `label`. |

## Files

`main`, `i18n`, an `icon` with a dot, and every string under `contributes` ending in `.qml`, `.js`, `.svg`, `.png`, `.jpg`, `.jpeg` or `.webp` must name something that exists inside the plugin. Paths are relative and have no `..`.

The folder must be smaller than 50 MB, have no `.gitmodules` file, and have no links that point outside it or nowhere.

## Translated values

A value starting with `@` is a key in the `i18n` folder. `"name": "@name"` shows the `name` entry of the user's language, or the one from `en.json`.

## What validate checks

```sh
serpantinum plugin validate .
```

It checks the rules on this page, except the reserved prefix. Among them:

- Every bar module has a `face`, and every widget a `file`, on the entry or in its `variants`. Popups, windows, launcher providers, quick action tabs and settings tabs have a `file`.
- A menu button's `action` has exactly one of `ipc`, `window` or `popup`.
- Every `.qml` file named in `additions` exists. It does not know their other rules, such as the places. The shell checks those when it loads the plugin, and lists what it skipped under **Problems** in **Settings → Plugins**.
- Variant ids follow the id rule above.
- Widget setting keys are not [names the shell uses](./Desktop-widgets.md#settings-of-one-widget).

It also warns when there is no usable [preview image](./Publishing.md#preview-image). You can develop without one, but you cannot publish.

It does not run your QML, so still try the plugin before you publish.
