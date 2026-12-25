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

You work with comments. Only comments from the owner of this repository count, and the command has to be at the start of the first line.

| Command | What it does |
| --- | --- |
| `/approve owner/repo@<full commit>` | Checks that commit again, writes it to `registry.json` and closes the issue. The bot's comment has the exact line to copy. |
| `/approve owner/repo@<commit> owner/other@<commit>` | The same for several plugins at once. The ones that pass are listed. If one fails, the issue stays open and the reply says why. |
| `/revoke <id> <reason>` | Removes the plugin and turns it off for everyone who has it. People see the reason. |
| `/revoke <id>@<full commit> <reason>` | The same for one version only. |

The commit is part of the command on purpose: an issue that is edited while you read it cannot change what you approve.

Wait for the bot's answer before you send the next command. GitHub keeps only one command waiting and drops older ones.

### New plugins

1. Someone opens a submission. The bot comments with the permissions, what the plugin adds, places to read and an `/approve` line.
2. Read the code at that commit. The list of places is a help, not a verdict: the bot cannot tell whether a plugin is safe.
3. Reply with the line, or say what has to change. If you do not want the plugin, close the issue.

### Updates

Once a day, at about 05:17 UTC, the bot looks at the default branch of every listed plugin. A plugin counts as updated when the `version` in its manifest is higher than the listed one. Other pushes are ignored.

If there are any, it opens one issue with the `updates` label. The issue has:

- one `/approve` line for all of them,
- for each plugin the old and new version, a link to what changed, its permissions, **new permissions** in bold, and places to read,
- a separate list of new versions that break a rule, with the reason. Those are not in the `/approve` line.

Then:

- **To take them all**, copy the line into a comment.
- **To leave some out**, remove them from the line first. The bot lists the rest, closes the issue and names what you left out.
- **To take none**, close the issue.

A version you left out or closed the issue on is not shown again until its author pushes something new. You can still approve it later, on any issue.

While the issue is open, the daily check updates it instead of opening another, and comments when something new was added. Copy the line again after that. If nothing is left to review, it closes the issue itself. `/revoke` works on this issue too and leaves it open.

Nothing is approved without your reply, and until then people keep the version they have.

To look right away, run the **Look for plugin updates** workflow from the Actions tab.

GitHub turns off scheduled workflows in a public repository after 60 days without activity. Every approval is a commit and counts as activity. If the daily check stopped, enable the workflow again in the Actions tab.

### Revoking

`/revoke` works on any issue, for example on the report about the plugin. Shells learn about it at their next start, within a day while running, or when someone installs, searches or checks for updates.

To list a revoked plugin again, remove it from `revoked` in `registry.json`, then approve it.

### Reading a plugin without an issue

```sh
SERPANTINUM_CORE=serpantinum-core python3 -I registry.py preview owner/repo
```

`registry.json` is what the shell and the website download. Its format is described in [the registry documentation](https://serpantinum.dev/plugins/registry).

## Files

| File | What it is |
| --- | --- |
| `registry.json` | The list of plugins and of revoked ones. |
| `registry.py` | The bot. |
| `test_registry.py` | Its tests: `python3 -m unittest test_registry`. |
| `install-core.sh` | Downloads the serpantinum-core release the bot checks plugins with. Raise the version there after a core release that changes the rules for plugins. |
| `.github/workflows/check.yml` | Runs when a submission is opened or edited. |
| `.github/workflows/command.yml` | Runs your commands. |
| `.github/workflows/updates.yml` | The daily check. |
| `.github/ISSUE_TEMPLATE` | The submission and report forms. |

## Setting it up

This folder is the source of the `ilyamiro/serpantinum-plugins` repository. A new repository needs:

- its files on the default branch, which must accept pushes from GitHub Actions, so no branch protection that blocks them,
- the labels `submission`, `report` and `updates`. Without `submission` the bot ignores submissions,
- the serpantinum-core release named in `install-core.sh`.

The workflows ask for the permissions they need, so the repository setting can stay on read-only.
