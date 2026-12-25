# Serpantinum plugins

The plugins you see in [the marketplace](https://serpantinum.dev/marketplace). Each one was read by hand, and the shell installs exactly the commit that was read.

## Getting your plugin listed

1. Follow [the plugin guide](https://serpantinum.dev/plugins) and run `serpantinum plugin validate .`.
2. Put a preview image you made at the root of the repository: `preview.png` (or `.jpg`, `.jpeg`, `.webp`), at most 5 MiB, about 1280x800. It is required.
3. [Open a submission](../../issues/new?template=submit.yml).

A bot checks the manifest and points out places to read. It never runs the plugin. If something needs a fix, push it and edit the issue to check again.

To publish a new version, raise `version` in the manifest and push to the default branch. The bot looks for new versions once a day, and people keep the version they have until the new one is approved.

Something wrong with a listed plugin? [Report it](../../issues/new?template=report.yml).

## Maintaining

Commands are comments from the owner of this repository, on any issue. Everything else is ignored.

| Command | What it does |
| --- | --- |
| `/approve owner/repo@<full commit>` | Checks that commit again, writes it to `registry.json` and closes the issue. The bot's comment has the exact line to copy. |
| `/approve owner/repo@<commit> owner/other@<commit>` | The same for several plugins at once. The ones that pass are listed; if one fails, the issue stays open and says why. |
| `/revoke <id> <reason>` | Removes the plugin and turns it off for everyone who has it. |
| `/revoke <id>@<full commit> <reason>` | The same for one version only. |

The commit is part of the command on purpose: an issue that is edited while you read it cannot change what you approve.

### Updates

Once a day the bot compares every listed plugin with its repository. When versions were raised, it opens one issue with the `updates` label that shows what changed in each, new permissions, places to read, and one `/approve` line for all of them. Remove the plugins you do not want from that line and reply with the rest. Nothing is approved without that reply. To look right away, run the "Look for plugin updates" workflow by hand.

Wait for the bot's answer before you send the next command. GitHub keeps only one command waiting and drops older ones.

To list a revoked plugin again, remove it from `revoked` in `registry.json` first.

Read a submission without opening an issue:

```sh
SERPANTINUM_CORE=serpantinum-core python3 -I registry.py preview owner/repo
```

`registry.json` is what the shell downloads. Its format is described in [the registry documentation](https://serpantinum.dev/plugins/registry).

## Setting it up

This folder is the source of the `ilyamiro/serpantinum-plugins` repository. A new repository needs the `submission`, `report` and `updates` labels, and "Read and write permissions" for workflows. `install-core.sh` names the serpantinum-core release the bot uses.
