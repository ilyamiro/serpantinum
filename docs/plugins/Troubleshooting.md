---
sidebar_position: 22
title: Troubleshooting
sidebar_label: Troubleshooting
slug: /plugins/troubleshooting
---

# Troubleshooting

## Where to look

1. **Settings → Plugins**, open the plugin. **Problems** lists what the shell could not load, including files with errors in them.
2. The log:

```sh
serpantinum plugin logs <id> -f
```

It shows your `plugin.log` messages, files that could not be loaded, and errors that happen while your code runs, with the file and line:

```
2026-12-29T12:49:18.708Z WARN Popup.qml[6:-1]: TypeError: Cannot read property 'foo' of null
```

An error that repeats is shown once. **Open log** in the plugin's details shows the same. Your own messages start again when the plugin reloads, and everything is gone after a reboot. `console.log` is not in there, so use `plugin.log`.

3. `serpantinum plugin info <id>` shows the source, commit, permissions and manifest errors.
4. `serpantinum plugin validate <dir>` checks a folder.

## The Install button does nothing

The button on the website opens a `serpantinum://` link, which your browser hands to the shell.

- The shell must be running.
- Allow the link if the browser asks. If you once chose to block it, allow it again in the browser's site settings.
- Your Serpantinum may be older than plugins. Run the installer or `serpantinum update`, then restart the shell.
- Browsers from Flatpak or Snap may not pass the link on. Use the command shown under the button: `serpantinum plugin install <id>`.

## The install window shows an error

The red text is the reason, and it is the same as in the [terminal](#errors-in-the-terminal). Nothing was installed.

## An update does not appear

- Press **Check for updates**. Opening the page can show a list that is up to 6 hours old.
- Your plugin was approved a moment ago: GitHub may need up to 5 minutes to show the new list.
- The author raised the version, but it was not approved yet. Compare with the version on the [marketplace](/marketplace) page.
- Unchecked plugins are only updated by name: `serpantinum plugin update <id>`.

## My plugin does nothing

- Is it on? `serpantinum plugin list` shows the **Enabled** column.
- Are all plugins off? Check **Disable all plugins** and `SERPANTINUM_NO_PLUGINS`.
- A bar module or widget appears only after you add it.
- A window or popup appears only when opened.
- Does every entry have its `file` or `face`? See **Problems**.
- A [window addition](./Window-additions.md) can be switched off on its own, in the plugin's details under **In the shell's windows**. Some places also have a [limit](./Window-additions.md#places) for all plugins together.

## Changes do not show

Only linked plugins reload on their own. Check that `plugin list` shows the source `link`. If it was installed another way, remove it and run `serpantinum plugin link <dir>`. The **Reload** button in the plugin's details also loads it again.

## Warning about the preview image

`validate` and `link` warn when `preview.png` (or `.jpg`, `.jpeg`, `.webp`) is missing, is not a real image or is bigger than 5 MiB. The plugin still works on your computer. Add the [preview image](./Publishing.md#preview-image) before you publish.

## Problems shown in Settings

| Message | Fix |
| --- | --- |
| Manifest is missing, or is not valid | Check the file with `validate`. |
| Manifest id does not match the plugin folder | The `id` changed after linking. Unlink and link again. |
| Requires a newer Serpantinum | Lower `api` or update the shell. |
| Skipped invalid ... entry | The entry breaks a rule. Run `serpantinum plugin validate <dir>` to see which. For `additions`, compare it with the [table](./Window-additions.md#manifest-entry): the number is its position in the list, counted from 1. |
| Unsupported contribution | A spelling mistake under `contributes`, or a kind this version of the shell does not have yet. |
| `<program>` is not installed | Install that program. If the plugin works without it, its author can mark it as [optional](./Manifest.md#programs). |
| Main file failed to load | The log has the QML error. |
| `<file>` failed to load | That file has an error. The message names the line. |

## Errors in the terminal

| Message | Fix |
| --- | --- |
| `... is not in the marketplace` | Check the id, or install by `owner/repo`. |
| `the marketplace is unavailable: ...` | Check your connection and try again. |
| `repository not found or not public` | Check the name. The repository must be public. |
| `cannot run git` | Install `git`. |
| `validation failed: preview: ...` | The plugin has no usable [preview image](./Publishing.md#preview-image). Its author has to add one. |
| `validation failed: ...` | Fix the named fields. |
| `requires Serpantinum ...` | Update the shell, or change the requirement. |
| `... is already installed from ...` | `serpantinum plugin remove <id>` first. |
| `... exists without being installed` | Something else put a folder there. Delete it. |
| `ids starting with serpantinum. are reserved` | Pick another id. |
| `the manifest version is ..., but the marketplace lists ...` | The listing is wrong. [Report it](https://github.com/ilyamiro/serpantinum-plugins/issues/new?template=report.yml). |
| `... is revoked: ...` | It was pulled from the marketplace for that reason. Remove it. |
| `... has a newer checked version, try again` | A new version was approved while the question was open. Run the command again. |
| `... is not a commit of ...` | The author deleted that commit from the repository. Ask them, or wait for the next version. |
| `git ... timed out after 120 seconds` | Check your connection and try again. |
| `only GitHub repositories are accepted ...` | Plugins from other sites cannot be installed. Clone it and use `serpantinum plugin link <dir>`. |
| `... is managed by Nix` | Change your Nix configuration. |
| Unchecked install refused without a terminal | Run the command yourself in a terminal. |

## IPC answers

| Answer | Meaning |
| --- | --- |
| `error: plugin not loaded` | Off, broken or not installed. |
| `error: unknown method` | The function is not inside `Ipc`, or starts with `_`. |
| `error: unknown popup` | No popup with that id. |

## The shell started without plugins

It crashed twice in a row, so it left the plugins out. See [Safe mode](./Using-plugins.md#safe-mode).

## The shell is broken

Use [safe mode](./Using-plugins.md#safe-mode), then remove the plugin.
