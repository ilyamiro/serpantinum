---
sidebar_position: 8
title: Publishing
sidebar_label: Publishing
slug: /plugins/publishing
---

# Publishing

A plugin is published by pushing it to a git repository. Nothing else is required to install it.

## Repository layout

The manifest sits at the root of the repository, next to the files it names:

```text
pomodoro/
├── serpantinum-plugin.json
├── Main.qml
├── BarTimer.qml
├── i18n/en.json
├── README.md
├── LICENSE
└── screenshot.png
```

Rules to keep in mind:

- The repository is fetched shallowly, without its history, and without `.git`. A `.gitmodules` file is refused, so do not use submodules.
- The whole plugin must be under 50 MB, and links must not leave the repository.
- Check it with `serpantinum plugin validate .` before every release.

## Releases

Bump `version` in the manifest, commit, and tag:

```sh
git tag v1.0.0
git push origin v1.0.0
```

People install a tag, a branch or a commit:

```sh
serpantinum plugin install someone/pomodoro            # default branch
serpantinum plugin install someone/pomodoro@v1.0.0     # a tag
serpantinum plugin install someone/pomodoro@main       # a branch
serpantinum plugin install someone/pomodoro@0f3c0a2b5d1e4f7a8b9c0d1e2f3a4b5c6d7e8f90   # a commit
```

The full `https://github.com/someone/pomodoro` URL works too. Other hosts need a registry or a local clone that is [linked](./Getting-started.md#link-it).

What the install records decides how updates work:

| Installed from | `plugin update` |
| --- | --- |
| The default branch or a branch | Takes the branch's new commits. |
| A tag | Follows the tag, so it changes only if the tag is moved. Publish a new tag and install it to move on. |
| A commit | Never updates. |

The settings install the exact commit that was shown in the confirmation, so what you were asked about is what you get.

## Compatibility

- Set `api` to the SDK version you wrote against.
- Set `serpantinum` to the versions you tested, such as `>=2.6.0`. People on older versions are refused with a clear message, instead of getting a broken plugin.
- Ask for the fewest [permissions](./Permissions.md) you can, and say in the README why each one is needed. People read the list before they install.

## Getting into a registry

The built-in registry is curated by hand. To be listed, open a pull request to [the Serpantinum repository](https://github.com/ilyamiro/serpantinum) adding an entry to `src/plugins/registry.json`:

```json
{
  "id": "someone.pomodoro",
  "repo": "someone/pomodoro",
  "ref": "v1.0.0",
  "name": "Pomodoro",
  "description": "Focus timer with a bar module and a widget",
  "tags": ["productivity"]
}
```

Or keep your own registry: a repository with a `registry.json` at its root, in the [registry format](./Registry.md#file-format). Anyone adds it with `serpantinum plugin registry add owner/repo`, so you can list your own plugins, or a whole collection, without asking anyone.
