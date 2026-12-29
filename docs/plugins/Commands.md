---
sidebar_position: 3
title: Commands
sidebar_label: Commands
slug: /plugins/commands
---

# Commands

Everything `serpantinum plugin` can do. `serpantinum plugin --help` prints a short version in your language.

`<id>` is the plugin's id, such as `someone.pomodoro`. Commands exit with `0` when they worked and `1` when they did not, unless noted. Errors go to standard error.

## Manage

### `list`

```sh
serpantinum plugin list
```

Installed plugins with their version, source, whether they are on, and their status. Never uses the internet.

| Column | Values |
| --- | --- |
| Source | `github`, `link` (a local folder), `nix` or `bundled` |
| Status | `checked`, `unchecked`, `local`, `revoked: <reason>`, or `-` for Nix and bundled plugins |

`ls` is short for it.

### `info`

```sh
serpantinum plugin info <id>
```

One plugin in full: repository, commit, folder, what it adds, which permissions are on, which programs it uses and whether they are installed, and problems in its manifest.

### `search`

```sh
serpantinum plugin search [query]
```

Searches the marketplace by id, name, description and tag. Without a query it lists everything. When the list cannot be downloaded, the last saved one is shown with a note.

### `install`

```sh
serpantinum plugin install <id|owner/repo[@ref]|url> [--yes]
```

| You give | You get |
| --- | --- |
| `someone.pomodoro` | The marketplace plugin with that id. |
| `someone/pomodoro` | The checked commit if that repository is listed, else the newest commit, unchecked. |
| `someone/pomodoro@v1.2.0` | That tag, branch or full 40-character commit. Unchecked, unless it is the commit that was checked. |
| `https://github.com/someone/pomodoro` | The same as `someone/pomodoro`. |

It downloads and checks the plugin, prints what it is, and asks. Nothing is installed before you answer.

- A checked plugin asks once. `--yes` (`-y`) skips the question.
- An unchecked one needs a terminal and `yes` typed twice. `--yes` does not change that.

What you confirm is what you get: the commit that was shown is the one that is installed, even if the repository changed in between. Installing a plugin you already have from the same repository installs it again. If the id is installed from somewhere else, remove that one first.

A running shell reloads afterwards and the plugin is on.

### `update`

```sh
serpantinum plugin update [<id>...] [--check] [--yes]
```

| Command | What it does |
| --- | --- |
| `update` | Updates every plugin with a newer checked version. For unchecked plugins it only says that there is newer code. |
| `update <id>...` | Updates the named ones. An unchecked plugin asks for its two confirmations. |
| `update --check` | Only lists what is new. |

An update that asks for new permissions names them and asks `[y/N]`. `--yes` accepts. Without a terminal and without `--yes`, that plugin is skipped and the others are updated.

It exits with `1` when a plugin could not be updated or checked. The others are still updated.

### `remove`

```sh
serpantinum plugin remove <id> [--purge]
```

Deletes the plugin, its cache, its settings and your permission choices. `--purge` also deletes the files it saved. For a linked plugin only the link goes, never your folder. `rm` is short for it.

### `enable`, `disable`

```sh
serpantinum plugin disable <id>
serpantinum plugin enable <id>
```

Turns a plugin off or on at once. Its settings are kept.

### `permissions`

```sh
serpantinum plugin permissions <id>
serpantinum plugin permissions <id> revoke clipboard
serpantinum plugin permissions <id> grant clipboard
```

Shows the [permissions](./Permissions.md) a plugin asks for, or switches one off or on. It works on a running plugin, without a reload.

## Control

These talk to the running shell. The plugin must be on. They print `ok` or the plugin's answer. An answer that starts with `error:` goes to the error output and gives exit code `1`.

### `ipc`

```sh
serpantinum plugin ipc <id>                       # list its methods
serpantinum plugin ipc <id> <method> [args...]    # call one
```

See [Background code and IPC](./IPC.md#calling-a-method) for arguments and answers.

### `window`

```sh
serpantinum plugin window <id> <window> <open|close|toggle>
```

### `popup`

```sh
serpantinum plugin popup <id> <popup> <open|close|toggle>
```

The names of windows and popups are in `serpantinum plugin info <id>`. All three commands fit well in a keybinding of your compositor.

## Develop

### `new`

```sh
serpantinum plugin new <id> [dir]
```

Copies a small working plugin with your id into `dir`, or into `./<id>`. The folder must be new or empty.

### `link`, `unlink`

```sh
serpantinum plugin link <dir>
serpantinum plugin unlink <id>
```

`link` loads your folder without installing it and loads it again each time you save a file. Your folder is never changed. If the same id is installed, remove that one first. Linking the same id from another folder replaces the link.

`unlink` stops loading it and forgets its settings.

### `validate`

```sh
serpantinum plugin validate <dir>
```

Checks the manifest and the files it names, as the marketplace does. Errors must be fixed and give exit code `1`. Warnings do not. See [what it checks](./Manifest.md#what-validate-checks).

### `logs`

```sh
serpantinum plugin logs <id> [-f]
```

What the plugin wrote with `plugin.log` since it was last loaded, up to 500 messages, and the errors in its files since the shell started. `-f` keeps following them. New lines appear after about a second. While the shell is stopped, only the plugin's own messages are there.

## Environment

| Variable | Effect |
| --- | --- |
| `SERPANTINUM_NO_PLUGINS=1` | Set for the shell: load no plugins. See [Safe mode](./Using-plugins.md#safe-mode). |
| `SERPANTINUM_PLUGIN_REGISTRY` | Use another marketplace list. See [Testing with your own registry](./Registry.md#testing-with-your-own-registry). |
