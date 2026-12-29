---
sidebar_position: 11.5
title: Music popup
sidebar_label: Music popup
slug: /plugins/music-popup
---

# Music popup

A plugin can add a tab next to **Equalizer**, **Audio** and **Lyrics**, presets for the equalizer, and new places to look for lyrics. They are [window additions](./Window-additions.md), which explains the manifest list and what all of them have in common.

| `place` | Is a | Where |
| --- | --- | --- |
| `music.tab` | part, `PanelTab` | A tab after the three built-in ones |
| `music.preset` | preset, `bands` | After the built-in presets |
| `music.lyrics` | part, `LyricsSource` | Everywhere the shell shows lyrics |

## Example

A preset, a tab with the current song in big letters, and lyrics read from a folder on your computer.

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.karaoke",
  "name": "Karaoke",
  "version": "0.1.0",
  "api": 1,
  "icon": "󰍬",
  "permissions": ["media", "exec"],
  "programs": ["cat"],
  "contributes": {
    "additions": [
      { "id": "stage", "place": "music.tab", "name": "Stage", "icon": "󰍬", "file": "StageTab.qml" },
      { "id": "vocals", "place": "music.preset", "name": "No vocals", "bands": [2, 2, 1, -2, -6, -8, -6, -2, 1, 2] },
      { "id": "folder", "place": "music.lyrics", "name": "Lyrics folder", "icon": "󰉋", "file": "FolderLyrics.qml" }
    ]
  }
}
```

`StageTab.qml`:

```qml
import QtQuick
import qs.sdk

PanelTab {
    id: root

    PluginCard {
        anchors.fill: parent

        PluginText {
            anchors.fill: parent
            anchors.margins: root.plugin.s(16)
            text: root.plugin.media && root.plugin.media.title !== "" ? root.plugin.media.title : "Nothing is playing"
            textFormat: Text.PlainText
            font.pixelSize: root.plugin.s(28)
            font.bold: true
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }
}
```

`FolderLyrics.qml`:

```qml
import QtQuick
import qs.sdk

LyricsSource {
    preferred: true

    function find(track, done) {
        const file = plugin.dataDir + "/" + (track.artist + " - " + track.title).replace(/\//g, "_") + ".lrc";
        const started = plugin.exec(["cat", file], (code, out) => done(code === 0 ? out : null));
        if (!started) done(null);
    }
}
```

## Try it

Save the files in an empty folder and run `serpantinum plugin link <folder>`. Play something and open the music popup from the bar, or with:

```sh
serpantinum msg toggle music
```

For the lyrics, save an `.lrc` file as `Artist - Title.lrc` in `~/.local/share/serpantinum/plugin-data/yourname.karaoke/`.

## Tab

`PanelTab` is an empty area below the player, about 580 wide and 235 high before scaling. It works as in the [volume popup](./Volume-popup.md#tab), with one difference: the switch always shows the `icon`, never the name. Pick one that is easy to understand.

## Equalizer preset

A preset is ten numbers and no file.

```json
{ "id": "night", "place": "music.preset", "name": "Night", "bands": [-6, -3, 0, 1, 2, 2, 1, 0, -2, -4] }
```

`bands` are the gains in dB from −12 to 12, for 31, 63, 125, 250, 500, 1000, 2000, 4000, 8000 and 16000 Hz. With another count or a number out of range the preset is skipped.

The user can change the sliders afterwards, as with the built-in presets. If the plugin is removed while its preset is on, the sound stays the same and the equalizer calls it **Custom**.

Keep the name to one or two words. When there are too many presets for the width, the rows scroll sideways.

## Lyrics source

`LyricsSource` has no looks. The shell calls `find` for a song it has no lyrics for, also for the one that is playing when your plugin is switched on, and shows what comes back in the music popup and everywhere else it shows lyrics.

| Member | Meaning |
| --- | --- |
| `find(track, done)` | Write this function. Call `done` once with the result. |
| `preferred` | `false` by default: ask only when the shell finds nothing itself. `true`: ask before the shell searches. |

`track` has `title`, `artist`, `album` and `length` in seconds. `album` can be empty and `length` can be `0`.

`done` takes one of:

| Result | Meaning |
| --- | --- |
| A string | The text of an `.lrc` file, with a time such as `[01:23.45]` before each line. |
| A list | Lines as `{ time, text }`, with `time` in seconds. A line can have `words`, a list of `{ time, text }`, to light up word by word. |
| `null`, `""` or `[]` | Nothing found. |

Text without times cannot be shown.

The order for every song:

1. Lyrics the shell saved before, or a file the user picked.
2. All sources with `preferred: true`, at the same time. The first one that finds something wins.
3. The shell's own search.
4. All other sources, at the same time.

What a source finds is saved like the shell's own results, and it is not asked again for that song. After 10 seconds without an answer the shell goes on without it, and a later answer is ignored.

Leave `preferred` at `false` unless your source is better than the usual ones, such as files the user made. With `true` every new song waits for you first.

### From the internet

```qml
LyricsSource {
    function find(track, done) {
        const url = "https://example.org/lyrics?title=" + encodeURIComponent(track.title) + "&artist=" + encodeURIComponent(track.artist);
        const started = plugin.fetch(url, {}, (status, text) => done(status === 200 ? text : null));
        if (!started) done(null);
    }
}
```

This needs the [`network` permission](./Permissions.md), and sends the name of the song to that website. Say so in the description.

## Common mistakes

- Not calling `done` when something fails. The user then waits 10 seconds.
- `preferred: true` on a source that is slow or rarely finds anything.
- Returning lyrics of another song when there is no exact match. Compare title, artist and length, or say that nothing was found.
