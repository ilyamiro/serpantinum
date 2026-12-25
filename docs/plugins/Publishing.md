---
sidebar_position: 17
title: Publishing
sidebar_label: Publishing
slug: /plugins/publishing
---

# Publishing

Publishing gets your plugin into the marketplace, where people install it from the [website](/marketplace).

## Repository

A public GitHub repository with the plugin at its root:

```text
serpantinum-plugin.json
preview.png
README.md
LICENSE
BarHello.qml
i18n/en.json
```

## Preview image

Every published plugin needs a preview image that you made yourself. It is shown in the marketplace, in **Settings → Plugins** and in the install popup.

- Name it `preview.png`, `preview.jpg`, `preview.jpeg` or `preview.webp`, and put it at the root of the plugin.
- It must be a real PNG, JPEG or WebP image, at most 5 MiB.
- About 1280x800 looks best.

Without it a plugin cannot be submitted, installed or updated. While you develop, `serpantinum plugin validate` and `link` only warn.

## Before you submit

1. `serpantinum plugin validate .` passes.
2. You tried it with `serpantinum plugin link .`, and its details show no problems.
3. `version`, `description`, `authors` and `license` are filled in.
4. The [preview image](#preview-image) is in the repository.
5. You read the [guidelines](./Guidelines.md).

## Submit

Open the [submission form](https://github.com/ilyamiro/serpantinum-plugins/issues/new?template=submit.yml) and give:

- **Repository**: `owner/repo`.
- **Commit**: the full 40-character hash, or empty for the latest one.
- **Notes**: what it does and why it needs each permission.

## What the bot does

It reads your plugin without running it and comments on the issue:

- Whether the manifest is valid, and if not, what to fix.
- Whether there is a usable [preview image](#preview-image).
- The permissions and what the plugin adds.
- For an update: what changed, whether the version was raised, and new permissions.
- An issue opened by someone other than the owner.
- Places the reviewer should look at.

To run the check again, push a fix and edit the issue.

The maintainer then reads the code and approves that exact commit with a comment. That commit is listed and the issue is closed.

## Updates

Raise `version` and push to the default branch. Nothing else is needed: once a day the bot looks for raised versions and shows them to the maintainer, who reads what changed and approves them. People keep the version they have until then, and see **Update** in Settings afterwards. If you added a permission, they are asked to accept it. Pushing to your repository alone changes nothing for them.

Raise the version only when the new one is ready, because that is what asks for a review. If the update was not listed, fix it and raise the version again, or open the submission form for it.

## Revocation

The maintainer can revoke a plugin, or one commit of it, if it is harmful, broken or copied. It is removed from the list and stops loading for everyone who has it. Anyone can [report a plugin](https://github.com/ilyamiro/serpantinum-plugins/issues/new?template=report.yml).

## Compatibility

- `api` is the SDK version you wrote for. It is `1`.
- `serpantinum` limits the shell versions, such as `">=2.8.0"`. Set it when you use something added in a certain version.

## Sharing without the marketplace

People can install any public repository from the terminal:

```sh
serpantinum plugin install someone/pomodoro
serpantinum plugin install someone/pomodoro@v1.0.0
```

It is marked **Unchecked**, and they confirm twice. An install from a branch or tag follows it on `serpantinum plugin update <id>`. An install from a commit hash never changes.
