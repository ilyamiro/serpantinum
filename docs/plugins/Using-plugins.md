---
sidebar_position: 2
title: Using plugins
sidebar_label: Using plugins
slug: /plugins/using
---

# Using plugins

How to find, install, update, limit and remove plugins. For every command and its options, see [Commands](./Commands.md).

## What you need

- `git`. Plugins are downloaded with it.
- A running shell, for everything you do in Settings or on the website. The terminal also works while the shell is stopped, except for the commands that talk to a running plugin.

## Find one

The [marketplace](/marketplace) lists every plugin that was checked. Search by name, author or tag, and open one to see its picture, what it adds and what it asks for. **Browse plugins** in **Settings → Plugins** opens the same page.

In the terminal:

```sh
serpantinum plugin search          # all of them
serpantinum plugin search timer    # name, id, description or tag
```

## Install from the website

1. Open the plugin and press **Install**. Your browser may ask whether it can open the link: allow it.
2. The shell downloads the plugin and shows a window with its name, version, authors, what it adds, its [permissions](./Permissions.md) and the programs it needs, with the ones you do not have. Nothing is installed yet, and none of the plugin's code has run.
3. Switch off any permission you do not want to give. You can change this later.
4. Press **Install**. The shell reloads, a notification says **Plugin installed**, and the plugin is on.

Press **Cancel** or Escape at any point before step 4 and nothing changes.

The link on the page is `serpantinum://plugin/<id>`. It only carries the plugin's id, it can only open this window, and it only works for plugins in the marketplace. No website can install anything without your click.

If nothing happens, see [The Install button does nothing](./Troubleshooting.md#the-install-button-does-nothing).

## Install from the terminal

```sh
serpantinum plugin install someone.pomodoro          # by marketplace id
serpantinum plugin install someone/pomodoro          # by GitHub repository
serpantinum plugin install someone/pomodoro@v1.2.0   # a tag, a branch or a full commit
```

It prints the same details and asks `[y/N]`. `--yes` skips that question for a checked plugin.

A repository that is in the marketplace installs the checked commit, exactly as if you had used its id. Anything else is an **unchecked** plugin: another repository, or a listed one at a tag, branch or commit that was not checked. For those the shell warns you and you have to type `yes` twice. `--yes` does not skip this, and it does not work from a script.

## After installing

Some additions are there at once, others wait until you place them:

| Addition | Where to find it |
| --- | --- |
| Bar module | **Settings → Bar → General**. Drag it from **Available** to a side of the bar. It is named after the plugin and the module, for example **Cat: Whiskas**. |
| Desktop widget | Right click the desktop, then add it in the widget editor. It can go on the lock screen too, with the lock screen editor. |
| Menu button | **Settings → Bar → Modules**, on the menu module's card. |
| Launcher tab, quick action tab | Already there. |
| Launcher results | Type the plugin's prefix in the launcher. |
| Popup, window | Opened by the plugin itself, or with [`plugin popup`](./Commands.md#popup) and [`plugin window`](./Commands.md#window). |
| Its settings | **Settings → Plugins**, on the plugin's details. |
| Settings tab | In the sidebar of the settings, under **Plugins**. |
| Settings card | On one of the pages of the settings. Its README says which one. |
| Addition to a window, such as a quick toggle or a tab in the volume popup | Already there. **Settings → Plugins** lists them on the plugin's details, with a switch for each. |
| Wallpaper search | **Settings → Theme → Wallpapers → Wallpaper search provider**. |

## What the badges mean

**Settings → Plugins** and `serpantinum plugin list` show where each plugin comes from:

| Badge | Meaning |
| --- | --- |
| **Checked** | This exact commit was read before it was listed. |
| **Unchecked** | Installed from a repository nobody checked, or from a commit that was not checked. |
| **Update** | A newer checked version is ready. |
| **Local** | A folder on your computer, loaded with `plugin link`. |
| **Nix** | Comes from your Home Manager configuration. |
| **Revoked** | Pulled from the marketplace. It does not load. Open it to see why. |
| **Problems** | Part of it could not be loaded. Open it to see what. |

An unchecked plugin turns into a checked one when its repository is listed and you update it.

## Update

Plugins never update by themselves. The shell looks for updates when you open **Settings → Plugins**, and you decide when to install them.

| What | In Settings → Plugins | In the terminal |
| --- | --- | --- |
| Look for updates now | **Check for updates** | `serpantinum plugin update --check` |
| Update one | **Update** on the plugin | `serpantinum plugin update <id>` |
| Update all checked ones | **Update all** | `serpantinum plugin update` |

The shell reloads once at the end, however many were updated. Your settings, the plugin's data, its place on the bar and the permissions you switched off are kept.

### When an update wants more

If a new version asks for a permission the old one did not have, it is never installed silently:

- **Update** opens the install window again, with the new permissions marked **New**.
- **Update all** lists the plugins and their new permissions first. **Update the others** updates only those that ask for nothing new.
- The terminal names them and asks `[y/N]`. Without a terminal such a plugin is skipped. `--yes` accepts.

### Unchecked plugins

**Update all** and `plugin update` without an id skip them, and only tell you there is newer code. To update one, name it: `serpantinum plugin update <id>`. It shows the old and new commit and asks for both confirmations again.

- Installed without `@`: follows the repository's default branch.
- Installed with `@branch` or `@tag`: follows that branch or tag.
- Installed with `@<full commit>`: never changes.

## Turn off, limit, remove

| What | In Settings → Plugins | In the terminal |
| --- | --- | --- |
| Turn off or on | The switch on the plugin | `serpantinum plugin disable <id>`, `enable <id>` |
| Switch off a permission | The switch next to it | `serpantinum plugin permissions <id> revoke <permission>` |
| Hide one thing it adds to a window | The switch next to it, under **In the shell's windows** | - |
| Remove | **Remove** | `serpantinum plugin remove <id>` |
| Remove with its data | **Remove with data** | `serpantinum plugin remove <id> --purge` |

These work at once, without a reload.

**Remove** deletes the plugin, its cache, its settings and your permission choices. Files it saved for itself stay, so that a later install finds them. **Remove with data** deletes those too. Its bar modules, menu buttons and widgets leave your layout at once, and nothing of them stays in **Settings → Bar**. The shell remembers where they were, and puts them back there if you install the plugin again. Switching a plugin off and on works the same way.

A plugin from Nix is removed in your Nix configuration.

## Plugins and presets

- **Your own presets** remember which plugins were on, their settings, and where their bar modules, menu buttons and widgets were. Applying one brings that back for every plugin you still have. Permissions stay as they are now, and so do plugins you installed after saving the preset.
- **A plugin you removed since** is not installed again. Nothing of it is put on the bar or the desktop, and the shell names it before and after applying. Install it and apply the preset again to get everything back, settings included.
- **A preset you share** never contains a plugin's code, its settings from **Settings → Plugins** or its permissions. It lists the marketplace plugins its look needs, and where their parts go. Plugins that are not in the marketplace are left out, and the shell tells you which. The preview picture is a photo of your setup, so they can still be visible in it.
- **A preset from someone else** says on its page, and again when you click **Install**, which plugins it was made with. Install those first. When you open the preset in the shell, it names the ones you do not have or have turned off, with a button to install each. If you apply it anyway, their parts are simply not there. Apply it again after installing them.
- **Export** to a JSON file leaves out everything that belongs to a plugin.

## When a plugin is revoked

If a listed plugin turns out to be harmful or broken, the maintainer revokes it, or only one version of it. It then:

- disappears from the marketplace,
- cannot be installed or updated to any more,
- stops loading for everyone who has it, with the reason shown in Settings and in `plugin list`.

Your shell learns about it at its next start, once a day while it runs, when the computer gets back online, and whenever you install, search or check for updates. The list is saved, so a revoked plugin also stays off without internet. It is not deleted: that is up to you.

## Without internet

Installed plugins keep working. `plugin list`, turning plugins on and off, permissions, removing and linking need no connection. Searching shows the last saved list and says so.

## Where files live

| What | Where |
| --- | --- |
| Installed plugins | `~/.local/share/serpantinum/plugins/<id>` |
| What was installed from where | `~/.local/state/serpantinum/plugins.lock.json` |
| A plugin's data | `~/.local/share/serpantinum/plugin-data/<id>` |
| A plugin's cache | `~/.cache/serpantinum/plugins/<id>` |
| Downloads waiting to be installed | `~/.cache/serpantinum/plugin-staging` |
| The saved marketplace list | `~/.cache/serpantinum/plugin-registries` |
| Settings, on or off, and permissions | `plugins` in `~/.config/serpantinum/settings.json` |
| Plugins from Nix | `~/.config/serpantinum/plugins.nix.json` |
| Logs | `$XDG_RUNTIME_DIR/serpantinum/logs/plugins/<id>.log` |

The paths follow `XDG_DATA_HOME`, `XDG_STATE_HOME`, `XDG_CACHE_HOME` and `XDG_CONFIG_HOME` when you set them. Do not edit an installed plugin in place: an update replaces the whole folder. To change one, [link your own copy](./Getting-started.md#2-link-it).

## Safe mode

If the shell crashes twice in a row, each time within a minute of loading the plugins, it starts without them. It opens **Settings → Plugins** and says so there. Switch off the plugin you suspect, such as the one you installed or updated last, then press **Re-enable**. Restarting the shell brings the plugins back too.

You can also start the shell with `SERPANTINUM_NO_PLUGINS=1` in its environment. No plugin is loaded then.

To turn all plugins off until you turn them on again, use **Disable all plugins** in Settings, or:

```sh
serpantinum config set plugins.disabled true
```

Then remove or disable the plugin that caused it, and set it back to `false`.
