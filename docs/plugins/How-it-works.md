---
sidebar_position: 20
title: How it works
sidebar_label: How it works
slug: /plugins/how-it-works
---

# How it works

The whole way of a plugin, from its author's repository to your screen. You do not need this to use or write one.

## The parts

| Part | What it does |
| --- | --- |
| The author's repository | Holds the plugin's code. One repository for each plugin. |
| [ilyamiro/serpantinum-plugins](https://github.com/ilyamiro/serpantinum-plugins) | Holds the list, `registry.json`. Submissions and updates are reviewed in its issues. It holds no plugin code. |
| The [marketplace](/marketplace) | Shows that list. |
| `serpantinum-core` | Downloads, checks and places plugins on your computer. |
| The shell | Asks you, loads the plugins and gives them the [SDK](./SDK.md). |

## 1. From the author to the list

1. The author opens a [submission](./Publishing.md#submit) with their repository.
2. A bot downloads the commit, checks the manifest and files with the same `serpantinum-core` your computer uses, and points out places to read. It never runs the plugin.
3. The maintainer reads the code and replies with `/approve owner/repo@<full commit>`. Only the maintainer's replies count.
4. The bot downloads and checks that commit once more, and writes it to `registry.json`.

The list names a **commit**, not a branch or a tag. A commit's hash is calculated from its content, so an author cannot change what was approved. Whatever they push later is a different commit, and nobody gets it before it is approved too.

Once a day the bot compares every listed plugin with its repository and shows raised versions to the maintainer. See [Updates](./Publishing.md#updates).

## 2. From the website to your computer

1. **Install** opens `serpantinum://plugin/<id>`. The shell takes the id from it and ignores everything else.
2. `serpantinum-core` downloads a fresh `registry.json` and looks the id up. If the plugin is revoked or not listed, it stops here.
3. It fetches exactly the listed commit from GitHub, into `plugin-staging` in the cache. Git runs without hooks, submodules, stored passwords or prompts, and has 120 seconds.
4. It checks that commit: the [manifest rules](./Manifest.md), the files it names, the size, links that lead outside, the preview image, the shell version it needs, and that the id and version are those in the list.
5. The shell shows you the result.
6. When you confirm, the same downloaded files are moved into place. The old version, if there is one, is put aside first and comes back if the last step fails.
7. The [lock file](#the-lock-file) records the repository, the commit and whether it was checked.
8. For a marketplace plugin, its id is sent once to add to the [install count](/telemetry#install-counts) on its page.

The terminal takes the same steps. An unchecked plugin skips the list, not the checks in step 4.

## 3. Loading

After an install or an update the shell reloads itself, the way your reload shortcut does, so that no old code stays in memory. Your settings are saved first. The notification after it says what was installed or updated. If the screen is locked, the reload waits until you unlock it.

At every start the shell reads the lock file and the manifests, and loads each plugin that:

- is turned on,
- is not revoked,
- has a manifest it understands, with an `api` it supports.

It then creates `main`, adds the bar modules, widgets, tabs and other contributions, and compiles the plugin's files. One that fails is reported under **Problems**. The rest of the plugin and all other plugins still load.

Turning off, removing and changing permissions work without a reload. A [linked](./Commands.md#link-unlink) plugin is copied and loaded again whenever you save one of its files.

## 4. Updates

The shell compares the commit in the lock file with the one in the list. If they differ, there is an update, and its new permissions are the ones in the list that your installed version does not ask for. Nothing is downloaded until you say so. Then it is the same as an install, except that a plugin whose id changed is refused.

An unchecked plugin has no entry in the list, so its commit is compared with its branch or tag on GitHub instead.

## 5. Revoking

`registry.json` also has a `revoked` list. The shell saves it, checks every plugin against it, and stops the ones that match. See [When a plugin is revoked](./Using-plugins.md#when-a-plugin-is-revoked).

## The lock file

`~/.local/state/serpantinum/plugins.lock.json` is written by `serpantinum-core`. Do not edit it by hand.

```json
{
  "schema": 1,
  "plugins": {
    "someone.pomodoro": {
      "source": "github",
      "repo": "someone/pomodoro",
      "url": "https://github.com/someone/pomodoro",
      "ref": null,
      "commit": "0f3c0a2b5d1e4f7a8b9c0d1e2f3a4b5c6d7e8f90",
      "version": "1.2.0",
      "approved": true,
      "installedAt": "2026-12-24T00:00:00Z",
      "updatedAt": "2026-12-24T00:00:00Z"
    }
  }
}
```

| Field | Meaning |
| --- | --- |
| `source` | `github`, or `link` for a local folder. |
| `ref` | The tag, branch or commit you named, or `null` for the default branch. |
| `commit` | What is installed. |
| `approved` | Whether this commit was in the marketplace list when it was installed. |

## What protects you, and what does not

- A person read every marketplace plugin, and you get exactly what was read.
- Updates are read again, and new permissions are shown to you.
- A bad plugin can be stopped on every computer that has it.
- **Nothing stops a running plugin.** It has the same rights as you. A review can miss something, and permissions only switch off the shell's helpers. Install what you trust.
