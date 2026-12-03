import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../"
import "../reusables"

Item {
    id: root

    property bool dryRun: false
    property bool applied: false
    property var preset: null
    signal accepted()

    readonly property real u: Scaler.s(1)
    readonly property string assetsDir: Caching.serpantinumDir + "/assets"

    implicitHeight: content.implicitHeight

    FileView {
        path: root.assetsDir + "/presets/christmas.json"
        printErrors: false
        onLoaded: {
            try { root.preset = JSON.parse(text()); } catch (e) { root.preset = null; }
        }
    }

    function mergeSettings(base, patch) {
        let result = JSON.parse(JSON.stringify(base));
        for (let key in patch) {
            let value = patch[key];
            let current = result[key];
            let bothObjects = value && typeof value === "object" && !Array.isArray(value) && current && typeof current === "object" && !Array.isArray(current);
            result[key] = bothObjects ? mergeSettings(current, value) : JSON.parse(JSON.stringify(value));
        }
        return result;
    }

    function applyPreset() {
        if (!root.preset || !root.preset.settings) return;
        Config.replaceSettings(root.mergeSettings(Config.rawSettings || {}, root.preset.settings));
        if (root.preset.wallpaper) {
            let wall = root.assetsDir + "/" + root.preset.wallpaper;
            Quickshell.screens.forEach(s => {
                if (Wallpaper.getWallpaperPath(s.name) !== wall) Wallpaper.setWallpaper(s.name, wall, "fade");
            });
        }
    }

    function accept() {
        if (root.applied) return;
        root.applied = true;
        if (!root.dryRun) root.applyPreset();
        root.accepted();
    }

    Column {
        id: content
        width: parent.width
        spacing: 0

        Item {
            id: preview
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width
            height: width * 9 / 16 * 0.6

            Item {
                id: previewInner
                anchors.fill: parent
                visible: false
                layer.enabled: true

                Image {
                    anchors.fill: parent
                    source: "file://" + root.assetsDir + "/wallpapers/christmas.jpg"
                    sourceSize.width: 720 * root.u
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
                Image {
                    anchors.top: parent.top
                    width: parent.width
                    height: width * 52 / 1920
                    source: "file://" + root.assetsDir + "/presets/christmas_bar.png"
                    mipmap: true
                    asynchronous: true
                }
                Image {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: width * 100 / 1920
                    source: "file://" + root.assetsDir + "/presets/christmas_dock.png"
                    mipmap: true
                    asynchronous: true
                }
            }

            Rectangle {
                id: previewMask
                anchors.fill: parent
                radius: ThemeBackend.clampedBorderRadius
                visible: false
                layer.enabled: true
            }

            MultiEffect {
                anchors.fill: parent
                source: previewInner
                maskEnabled: true
                maskSource: previewMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }
        }

        Item { width: 1; height: 20 * root.u }

        Text {
            width: parent.width
            text: I18n.t("whatsnew.christmas.question", "Apply the Christmas preset?")
            color: ThemeBackend.text
            font.family: ThemeBackend.fontFamily
            font.pixelSize: 20 * root.u
            font.bold: true
            horizontalAlignment: Text.AlignHCenter
        }

        Item { width: 1; height: 6 * root.u }

        Text {
            width: parent.width
            text: I18n.t("whatsnew.christmas.description", "Festive colors, a snowy wallpaper and decorations across the whole shell. You can switch back anytime in Settings.")
            color: ThemeBackend.subtext0
            font.family: ThemeBackend.fontFamily
            font.pixelSize: 13 * root.u
            wrapMode: Text.WordWrap
            horizontalAlignment: Text.AlignHCenter
        }

        Item { width: 1; height: 22 * root.u }

        ClickButton {
            id: yesButton
            anchors.horizontalCenter: parent.horizontalCenter
            width: 300 * root.u
            implicitHeight: 54 * root.u
            cornerRadius: ThemeBackend.clampedBorderRadius
            buttonText: root.applied
                ? I18n.t("whatsnew.christmas.applied", "Merry Christmas!")
                : I18n.t("whatsnew.christmas.yes", "Yes, make it festive")
            textFontSize: 17 * root.u
            accentColor: root.applied ? Festive.green : Festive.red
            textColor: "#fdf8ee"
            focus: true
            onClicked: root.accept()
        }

        Item { width: 1; height: 6 * root.u }
    }
}
