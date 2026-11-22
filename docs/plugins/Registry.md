---
sidebar_position: 7
title: Registry
sidebar_label: Registry
slug: /plugins/registry
---

# Registry

A registry is a list of plugins that people can browse and install from. It is plain metadata for display: it names where a plugin lives, and the install itself still goes through the usual inspect, confirm and install steps, with the plugin's own manifest as the source of truth.

## Browsing

**Settings → Plugins → Browse** lists the plugins of every registry, with a search box, tag filters, and an **Install**, **Installed** or **Update** button on each card. **Refresh** fetches the registries again.

On the command line:

```sh
serpantinum plugin search pomodoro
serpantinum plugin install someone/pomodoro
```

`plugin search` filters by id, name, description and tags, and marks what is installed.

## Sources

| Source | Notes |
| --- | --- |
| Built-in | The `registry.json` bundled with the shell. Always first. |
| Local file | An absolute path to a JSON file. |
| Git repository | `owner/repo`, `owner/repo@ref` or an `https://` URL whose root holds a `registry.json`. |

Your own sources are kept in `settings.json`:

```json
"plugins": {
  "registries": ["someone/serpantinum-plugins", "/home/me/my-registry.json"]
}
```

Manage them in the **Registry sources** section of the Browse page, or with:

```sh
serpantinum plugin registry list
serpantinum plugin registry add someone/serpantinum-plugins
serpantinum plugin registry remove someone/serpantinum-plugins
```

The order is the priority. When two registries list the same id, the first one wins.

Git sources are cloned shallowly into `$XDG_CACHE_HOME/serpantinum/plugin-registries`, keeping only `registry.json`. They are fetched again after 6 hours, or when you press **Refresh**. If a fetch fails, the cached copy is used and the source is marked stale. A source that fails and was never cached shows its error and the others still work.

## File format

```json
{
  "schema": 1,
  "plugins": [
    {
      "id": "someone.pomodoro",
      "repo": "someone/pomodoro",
      "ref": "v1.2.0",
      "name": "Pomodoro",
      "description": "Focus timer with a bar module and a widget",
      "authors": ["someone"],
      "icon": "󰔟",
      "tags": ["productivity", "timer"],
      "permissions": ["notifications"],
      "homepage": "https://github.com/someone/pomodoro",
      "screenshot": "https://raw.githubusercontent.com/someone/pomodoro/main/screenshot.png",
      "version": "1.2.0"
    }
  ]
}
```

| Field | Required | Meaning |
| --- | --- | --- |
| `id` | yes | The plugin's id, as in its manifest. |
| `repo` | yes | `owner/repo`, or an `https://` git URL. |
| `name` | yes | A non-empty display name. |
| `ref` | no | The tag, branch or commit to install. Without it, the default branch. |
| `description`, `icon`, `homepage`, `screenshot`, `version` | no | Strings, shown on the card. |
| `authors`, `tags`, `permissions` | no | Arrays of strings. `permissions` is shown as badges before installing. |

The shell shows entries in the order the file lists them. An entry that breaks these rules is skipped and reported for its source, and the rest of the file still loads. The permissions listed here are only a hint: what counts is the plugin's own manifest, which is shown again before the install.

## Updates

A card shows **Update** when the registry's `version` differs from the installed one. Updating follows the ref the plugin was installed from, as for every plugin. See [Publishing](./Publishing.md#getting-into-a-registry) for how to get a plugin listed.
