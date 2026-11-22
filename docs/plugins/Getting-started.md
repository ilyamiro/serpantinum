---
sidebar_position: 2
title: Getting started
sidebar_label: Getting started
slug: /plugins/getting-started
---

# Getting started

This page creates a plugin from the template, loads it into the running shell, and edits it with live reload.

## Create a plugin

```sh
serpantinum plugin new yourname.hello
```

This copies the bundled template to `./yourname.hello` and sets its manifest `id`. Pass a second argument to use another folder:

```sh
serpantinum plugin new yourname.hello ~/dev/hello
```

The id is lowercase words joined by dots, such as `yourname.hello`. It must be unique, so start it with your own name.

The template is a complete plugin with one of everything: a bar module, a widget, a window, a popup, a launcher provider, a quick actions tab, a menu item, a settings page and a main component. Delete what you do not need, both the files and their entries in the manifest.

```text
yourname.hello/
├── serpantinum-plugin.json
├── Main.qml
├── BarClock.qml
├── WidgetStats.qml
├── Panel.qml
├── StatsPopup.qml
├── TemplateProvider.qml
├── CounterTab.qml
├── Settings.qml
├── i18n/en.json
└── README.md
```

## Link it

```sh
serpantinum plugin link ~/dev/hello
```

Linking checks the manifest, then points the plugins folder at yours with a symlink, so the shell loads the plugin from where you edit it. Nothing is copied. The plugin appears in **Settings → Plugins → Installed** with the source `link`.

Add its bar module in the bar settings, or its widget from the widget picker, to see it. Its window opens with `serpantinum plugin window yourname.hello panel toggle`.

## Live reload

For linked plugins, the shell watches the folder and reloads the plugin when a file changes, within about two seconds. It loads each revision from a fresh copy, because Qt caches compiled QML by file name and would otherwise show the old code. The log says "Reloaded after file change" each time.

Reloading restarts the plugin, so state kept in memory is lost. Data saved with `plugin.setSetting` and the files in `plugin.dataDir` stay.

## Look at the log

```sh
serpantinum plugin logs yourname.hello -f
```

`plugin.log.info`, `plugin.log.warn` and `plugin.log.error` write there. Problems with the manifest show in the plugin's details in the settings.

## Check before you publish

```sh
serpantinum plugin validate ~/dev/hello
```

It prints the errors and warnings of the manifest and exits with 1 when there are errors. It checks the generic rules: the required fields, the id and version formats, that every file the manifest names exists inside the folder, that there are no links leading out of it, and that the folder is smaller than 50 MB.

## Unlink

```sh
serpantinum plugin unlink yourname.hello
```

This removes the symlink and the lock entry. Your folder is not touched.

## Next steps

- [Manifest](./Manifest.md) for every field and contribution.
- [SDK](./SDK.md) for the QML types and what `plugin` gives you.
- [IPC](./IPC.md) to control a plugin from a keybinding or a script.
- [Publishing](./Publishing.md) to share it.
