---
sidebar_position: 1
title: Plugins
sidebar_label: Overview
slug: /plugins
---

# Plugins

Plugins add things to the shell that it does not ship with: bar modules, widgets, windows and popups, launcher providers, quick actions tabs and bar menu items. A plugin is a folder of QML and JavaScript files with a `serpantinum-plugin.json` manifest, usually kept in a GitHub repository.

## What a plugin can do

| Contribution | What it adds |
| --- | --- |
| Bar modules | A module for the bar, with optional variants. |
| Widgets | A desktop widget with optional variants. |
| Windows | A panel or overlay on its own layer, on one screen or on every screen. |
| Popups | A popup that opens next to the bar or in the centre of the screen. |
| Launcher providers | Results in the launcher, for a prefix or for every query. |
| Quick actions | A tab in the floating quick actions panel. |
| Menu items | A button for the bar's menu module. |
| Settings page | A page shown in the plugin's details in the settings. |
| Main | A background component that runs while the plugin is loaded. |
| IPC | Methods that `serpantinum plugin ipc` and keybindings can call. |

Each of them is described in the [manifest](./Manifest.md). The QML types plugins are written with are in the [SDK reference](./SDK.md), and the commands are in [IPC](./IPC.md).

## Plugins are plain code

:::warning[Plugins are not sandboxed]
A plugin runs inside the shell with your user rights. [Permissions](./Permissions.md) decide which parts of the shell's API the plugin gets, so that you can see what it touches and switch parts off, but nothing stops a plugin from importing Quickshell directly or running programs. Install plugins from people you trust, and read the code of the ones you do not know.
:::

## Where things live

| What | Where |
| --- | --- |
| Installed plugins | `$XDG_DATA_HOME/serpantinum/plugins/<id>` |
| What was installed from where | `$XDG_STATE_HOME/serpantinum/plugins.lock.json` |
| Plugin data | `$XDG_DATA_HOME/serpantinum/plugin-data/<id>` |
| Plugin cache | `$XDG_CACHE_HOME/serpantinum/plugins/<id>` |
| Plugins installed by Nix | `$XDG_CONFIG_HOME/serpantinum/plugins.nix.json` |
| Per-plugin state | `plugins` in `settings.json` |
| Logs | `plugins/<id>.log` in the shell's log directory |

The defaults of the XDG variables are `~/.local/share`, `~/.local/state`, `~/.cache` and `~/.config`. Plugin ids always contain a dot, such as `someone.pomodoro`, so they cannot collide with the other keys under `plugins` in `settings.json`.

## Managing plugins

- In the settings, the **Plugins** tab has an **Installed** page and a **Browse** page for the [registry](./Registry.md). It installs plugins, shows their permissions, and enables, disables, updates and removes them.
- On the command line, `serpantinum plugin` does the same, and also helps with development. See [the client reference](/cli/client#plugin).
- On NixOS, plugins can be declared in the [Home Manager module](/installation/nixos/home-manager#plugins). They show as managed by Nix and cannot be removed from the shell.

Installing needs `git`. Plugins are fetched with it, over HTTPS, and nothing is run from them while they are fetched.

## Safe mode

If a plugin breaks the shell, turn plugins off for one start with `SERPANTINUM_NO_PLUGINS=1`, or for good with `"plugins": { "disabled": true }` in `settings.json`. The **Disable all plugins** switch in the settings does the same. Then remove or disable the plugin that caused it.

## Next steps

1. [Getting started](./Getting-started.md) to write your first plugin.
2. [Manifest](./Manifest.md) and [SDK](./SDK.md) while you build it.
3. [Publishing](./Publishing.md) to share it.
