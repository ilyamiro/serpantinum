---
sidebar_position: 11.6
title: Wallpaper picker
sidebar_label: Wallpaper picker
slug: /plugins/wallpaper-picker
---

# Wallpaper picker

A plugin can add a website to search, filters for the wallpapers the user has, and buttons on the selected wallpaper. They are [window additions](./Window-additions.md), which explains the manifest list and what all of them have in common. They work in all three picker styles.

| `place` | Is a | Where |
| --- | --- | --- |
| `wallpaper.source` | part, `WallpaperSource` | In **Settings → Theme → Wallpapers → Wallpaper search provider** |
| `wallpaper.filter` | part, `WallpaperFilter` | In the filter bar, after **Video** |
| `wallpaper.item` | button | On the selected wallpaper, beside the star |

## Example

A search that returns pictures from [picsum.photos](https://picsum.photos), a filter for dark wallpapers, and a button that sends the path to the clipboard.

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.walls",
  "name": "Walls",
  "version": "0.1.0",
  "api": 1,
  "icon": "󰸉",
  "permissions": ["network", "clipboard"],
  "main": "Main.qml",
  "contributes": {
    "additions": [
      { "id": "picsum", "place": "wallpaper.source", "name": "Picsum", "file": "Picsum.qml" },
      { "id": "dark", "place": "wallpaper.filter", "name": "Dark", "icon": "󰖔", "file": "DarkFilter.qml" },
      { "id": "copy", "place": "wallpaper.item", "name": "Copy the path", "icon": "󰆏", "action": { "ipc": "copyPath" } }
    ]
  }
}
```

`Main.qml`:

```qml
import QtQuick
import qs.sdk

PluginMain {
    id: root

    Ipc {
        function copyPath(item: var) {
            if (root.plugin.clipboard) root.plugin.clipboard.copy(item.path);
        }
    }
}
```

`Picsum.qml`:

```qml
import QtQuick
import qs.sdk

WallpaperSource {
    function search(query, page, done) {
        const started = plugin.fetch("https://picsum.photos/v2/list?limit=30&page=" + page, {}, (status, text, json) => {
            if (status !== 200 || !json) {
                done(null);
                return;
            }
            done(json.map(photo => ({
                image: photo.download_url,
                thumb: "https://picsum.photos/id/" + photo.id + "/480/270",
                width: photo.width,
                height: photo.height,
                title: photo.author
            })));
        });
        if (!started) done(null);
    }
}
```

`DarkFilter.qml`:

```qml
import QtQuick
import qs.sdk

WallpaperFilter {
    names: wallpapers.filter(item => item.color !== "" && Qt.color(item.color).hslLightness < 0.35).map(item => item.name)
}
```

## Try it

Save the files in an empty folder and run `serpantinum plugin link <folder>`. Pick **Picsum** in **Settings → Theme → Wallpapers → Wallpaper search provider**, then open the picker from the bar, or with:

```sh
serpantinum msg toggle wallpaper
```

Press the magnifying glass, type something and press Enter.

## Search source

`WallpaperSource` has no looks. The picker calls `search` when the user searches, and again with the next `page` when they scroll on.

| Member | Meaning |
| --- | --- |
| `search(query, page, done)` | Write this function. `page` starts at 1. Call `done` once with the result. |

`done` takes a list, or `null` when something failed. A picture in the list has:

| Field | Required | Meaning |
| --- | --- | --- |
| `image` | yes | Address of the full picture. Only `http` and `https`. |
| `thumb` | no | Address of a small one for the picker. `image` if left out, which is slow for large pictures. |
| `width`, `height` | no | Size of the full picture, for the badge that shows it. |
| `title` | no | A name for it. |
| `referer` | no | The page it comes from, for websites that ask for it. |

- An empty list means there is nothing more. So does a page with only pictures that were there before.
- `null` on the first page shows **Search failed**. On a later page it ends the search.
- After 30 seconds without an answer the page counts as failed.
- Pictures without `image`, or with another kind of address, are left out.
- The shell downloads the thumbnails, and the full picture when the user picks one. It goes to their wallpaper folder.

The user picks one source at a time, and yours is not used until they do. Say so in the README. When the plugin is removed or turned off, the picker goes back to the default search.

## Filter

`WallpaperFilter` has no looks either. It gets all wallpapers of the user, and says which to show.

| Member | Meaning |
| --- | --- |
| `wallpapers` | All pictures and videos in the wallpaper folder. Set by the shell. |
| `names` | The `name` of each one to show, in that order. Set this. |

Each entry of `wallpapers` has:

| Field | Meaning |
| --- | --- |
| `name` | File name, such as `forest.jpg`. |
| `path` | The whole path. |
| `video` | Whether it is a video. |
| `color` | Its main colour, such as `#8d2613`. Empty until the shell has looked at the file. |
| `group` | The colour filter it is in, such as `Red` or `Monochrome`. Empty like `color`. |

- The list is empty while the picker loads, and changes several times until all colours are known. A binding, as in the example, keeps up with that by itself.
- A filter can also sort: `names` can hold all wallpapers in another order.
- If you need a program or the internet to decide, do it in [`PluginMain`](./IPC.md), remember the answer for each `name`, and let `names` depend on that.
- Names that do not exist are ignored.

At most four filters are shown, for all plugins together. The one that is open shows its `name` at the start of the bar.

## Button on a wallpaper

A [button](./Window-additions.md#buttons) beside the star. An `ipc` action gets the wallpaper as its last argument, with the fields from the [table above](#filter).

Set [`for`](./Window-additions.md#only-for-some-items) to `["image"]` if videos make no sense. Up to three buttons are shown.

The picker stays open after a click. In the online search there are no buttons, as those pictures are not on the computer yet.

## Common mistakes

- Not calling `done`. The picker shows that it is searching for 30 seconds.
- Ignoring `page`. The second page then brings the same pictures, and the search ends there.
- Large pictures as `thumb`.
- Leaving out the source's limits, such as requests per hour. Return `null` when you hit one, and write it to the log.
