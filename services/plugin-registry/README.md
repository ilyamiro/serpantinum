# Serpantinum plugins

The plugins you see in [the marketplace](https://serpantinum.dev/marketplace). Each one was read by hand, and the shell installs exactly the commit that was read.

## Getting your plugin listed

1. Follow [the plugin guide](https://serpantinum.dev/plugins) and run `serpantinum plugin validate .`.
2. Put a preview image you made at the root of the repository: `preview.png` (or `.jpg`, `.jpeg`, `.webp`), at most 5 MiB, about 1280x800. It is required.
3. [Open a submission](../../issues/new?template=submit.yml).

A bot checks the manifest and points out places to read. It never runs the plugin. If something needs a fix, push it and edit the issue to check again.

To publish a new version, raise `version` in the manifest and push to the default branch. The bot looks for new versions once a day, and people keep the version they have until the new one is approved.

Something wrong with a listed plugin? [Report it](../../issues/new?template=report.yml).
