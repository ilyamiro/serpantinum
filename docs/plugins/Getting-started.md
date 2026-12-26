---
sidebar_position: 4
title: Getting started
sidebar_label: Getting started
slug: /plugins/getting-started
---

# Getting started

You will make a bar module that says hello, make it react to a click, give it a setting, and publish it.

You need:

- Serpantinum running, and a terminal and a text editor.
- A little QML: items, properties and signal handlers such as `onClicked`. Qt's [introduction to QML](https://doc.qt.io/qt-6/qmlapplications.html) covers this.
- A GitHub account, for the last step.

## 1. Create the folder

```sh
serpantinum plugin new yourname.hello ./hello
cd hello
rm BarCounter.qml CounterPopup.qml CounterWidget.qml Main.qml
```

`plugin new` copies a template to `./hello` and sets the plugin's id. We removed its files to start small. Keep them if you would rather read a finished example.

The id is two or more words joined by dots, using lowercase letters, digits and hyphens. Start it with your own name so nobody else has the same one.

Replace `serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.hello",
  "name": "Hello",
  "version": "0.1.0",
  "description": "Says hello on the bar",
  "api": 1,
  "contributes": {
    "barModules": [
      { "id": "hello", "name": "Hello", "icon": "󰙃", "face": "BarHello.qml" }
    ]
  }
}
```

The `icon` is a single character from a [Nerd Font](https://www.nerdfonts.com/cheat-sheet). Find one there and copy it.

Create `BarHello.qml`:

```qml
import QtQuick
import qs.sdk

BarFace {
    id: root

    PluginText {
        text: "Hello"
        font.pixelSize: root.s(13)
    }
}
```

`BarFace` is the box on the bar. It grows to fit what you put inside it. `PluginText` is a `Text` in the shell's font and colour, and `root.s(13)` scales the size 13 to match the bar.

## 2. Link it

```sh
serpantinum plugin link .
```

The shell now loads the plugin from your folder. Nothing is copied into place, so you keep editing here.

Open **Settings → Bar → General**. Under **Bar configuration**, drag **Hello** from **Available** to **Left**, **Center** or **Right**.

## 3. Edit and watch it reload

Change the text and save. The bar updates by itself.

```qml
import QtQuick
import qs.sdk

BarFace {
    id: root

    PluginText {
        text: "Hello there"
        font.pixelSize: root.s(13)
    }
}
```

A reload starts the plugin again, so values held in memory are lost. If nothing changes, see [Troubleshooting](./Troubleshooting.md).

## 4. Add a click

```qml
import QtQuick
import qs.sdk

BarFace {
    id: root

    property int clicks: 0

    tooltip: "Click me"
    onClicked: clicks++

    PluginText {
        text: root.clicks === 0 ? "Hello there" : "Hello x" + root.clicks
        font.pixelSize: root.s(13)
    }
}
```

## 5. Add a setting

List the setting in the manifest and the shell builds the settings page for you.

`serpantinum-plugin.json`:

```json
{
  "schema": 1,
  "id": "yourname.hello",
  "name": "Hello",
  "version": "0.1.0",
  "description": "Says hello on the bar",
  "api": 1,
  "contributes": {
    "barModules": [
      { "id": "hello", "name": "Hello", "icon": "󰙃", "face": "BarHello.qml" }
    ],
    "settings": [
      { "key": "who", "type": "text", "label": "Who to greet", "default": "there" }
    ]
  }
}
```

`BarHello.qml`:

```qml
import QtQuick
import qs.sdk

BarFace {
    id: root

    property int clicks: 0

    tooltip: "Click me"
    onClicked: clicks++

    PluginText {
        text: "Hello " + root.plugin.setting("who") + (root.clicks > 0 ? " x" + root.clicks : "")
        font.pixelSize: root.s(13)
    }
}
```

`plugin` is the [object](./Plugin-object.md) the shell gives every plugin file. `plugin.setting("who")` returns what the user typed, or the default from the manifest. Open **Settings → Plugins**, pick your plugin and change the name.

## 6. Check it

```sh
serpantinum plugin validate .
```

It prints errors and warnings. Fix all errors before you publish. A warning about the preview image is normal for now: you add the image when you publish. Also look at the log:

```sh
serpantinum plugin logs yourname.hello -f
```

`plugin.log.info("text")` writes there. The file appears after the first message.

## 7. Publish

1. Take a picture of your plugin and save it as `preview.png` in the folder. It is required: see [Preview image](./Publishing.md#preview-image).
2. Put the folder in a public GitHub repository, with `serpantinum-plugin.json` at its root.
3. Open a [submission](https://github.com/ilyamiro/serpantinum-plugins/issues/new?template=submit.yml) with your `owner/repo`.

A bot checks it, then the maintainer reads it. Once approved it is listed in the marketplace. See [Publishing](./Publishing.md).

When you are done working on it locally:

```sh
serpantinum plugin unlink yourname.hello
```

Your folder is not touched.

## Next

- [Bar modules](./Bar-modules.md) and the other pages under **Building**.
- [Guidelines](./Guidelines.md) before you publish.
