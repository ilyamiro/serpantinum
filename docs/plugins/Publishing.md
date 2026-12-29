---
sidebar_position: 19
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
- Use a screenshot, or a drawing that is close to how the plugin really looks. Do not show windows, options or buttons it does not have.
- Give it a look of its own. A picture with the same background and layout as the preview of another plugin is not accepted, because people could not tell them apart in the list.
- All text in it must be in English, so set the shell to English before you take it. The only exception is a plugin that needs another language to show what it does, such as a translator.

Without it a plugin cannot be submitted, installed or updated. While you develop, `serpantinum plugin validate` and `link` only warn.

## Before you submit

1. `serpantinum plugin validate .` passes.
2. You tried it with `serpantinum plugin link .`, and its details show no problems.
3. `version`, `description`, `authors` and `license` are filled in.
4. The [preview image](#preview-image) is in the repository and in English.
5. There is a `LICENSE` file, and the README and [`programs`](./Manifest.md#programs) in the manifest list the programs you need.
6. You read the [guidelines](./Guidelines.md) and tried the [common mistakes](./Guidelines.md#common-mistakes).

## Submit

Open the [submission form](https://github.com/ilyamiro/serpantinum-plugins/issues/new?template=submit.yml) and give:

- **Repository**: `owner/repo`.
- **Commit**: the full 40-character hash, or empty for the latest one.
- **Notes**: what it does and why it needs each permission.

## What the bot does

It usually answers within a few minutes. It downloads your plugin, checks it without running it, and comments on the issue.

If something is wrong, the comment starts with **This needs a fix before it can be reviewed** and lists each problem. Push the fix, then edit the issue: any edit starts the check again. If you gave a commit in the form, change it to the new one.

If all is well, it starts with **The manifest is valid** and shows the maintainer:

- The permissions and what the plugin adds.
- For an update: a link to what changed, whether the version was raised, and new permissions.
- Permissions that the code seems to need but the manifest does not list.
- That the issue was opened by someone other than the owner, if so.
- [Places to read](./Guidelines.md#what-the-review-looks-for).

The maintainer then reads the code and approves that exact commit with a comment. The bot checks it once more, lists it and closes the issue. It appears on the [marketplace](/marketplace) within about 5 minutes.

If you push while you wait, the review stays on the commit in the bot's last comment. Edit the issue to have the newer one checked.

## Updates

1. Change your plugin and raise `version` in `serpantinum-plugin.json`.
2. Push to the default branch.

Nothing else is needed. Once a day the bot compares every listed plugin with its repository. It shows the maintainer each one whose version was raised, with what changed, and the maintainer approves the ones that are fine.

- People keep the version they have until then, and see **Update** afterwards. Pushing alone changes nothing for them.
- If you added a permission, they are asked to accept it.
- Without a higher version the bot ignores your pushes, so you can push work that is not finished.
- `1.10.0` is higher than `1.9.0`, and `1.0.0` is higher than `1.0.0-beta.2`.
- If the new version breaks a rule, such as a missing file, it is not listed until you fix it and push again.
- If the maintainer did not list a version, push a fix. The next daily check shows it again. You can also open the [submission form](https://github.com/ilyamiro/serpantinum-plugins/issues/new?template=submit.yml) and say what changed.
- In a hurry, open the submission form for the new version instead of waiting for the daily check.

## Keep it installable

People download the listed commit from your repository, not from a copy.

- Do not delete or make the repository private. New installs would fail. Installed copies keep working.
- Do not rewrite the history of the default branch. The listed commit could disappear.
- Do not rename or move the repository. Your listing and everyone's updates follow its address. If you must, open a submission from the new address and say so.
- Do not change the `id`. It is a new plugin then, and people do not get it as an update.
- Do not use Git LFS or submodules. Their files are not downloaded.
- One plugin for each repository, with the manifest at the root.

To take your plugin out of the marketplace, [open a report](https://github.com/ilyamiro/serpantinum-plugins/issues/new?template=report.yml) for it.

## Revocation

The maintainer can revoke a plugin, or one commit of it, if it is harmful, broken or copied. It is removed from the list and stops loading for everyone who has it, with the reason shown to them. Anyone can [report a plugin](https://github.com/ilyamiro/serpantinum-plugins/issues/new?template=report.yml).

If only one version was revoked, publish a fixed one with a higher version.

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
