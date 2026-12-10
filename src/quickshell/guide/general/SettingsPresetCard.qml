import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import "../../"
import "../../reusables"
import "../display"

Rectangle {
    id: presetCard
    required property var tab
    required property real tileWidth
    property var modelData: ({})
    property int index: 0
    readonly property var rootObj: tab.rootObj

    property color accentColor: ThemeBackend.surface0
    property real popScale: 1.0
    property real flashOpacity: 0.0

    readonly property var settings: modelData.settings || {}
    readonly property var snapshot: modelData.snapshot || null
    readonly property var themeSettings: settings.theme || {}
    readonly property var presetPalette: modelData.palette || themeSettings.colors || {}

    function paletteColor(key, fallback) {
        return presetPalette[key] ? presetPalette[key] : fallback;
    }

    readonly property string rawWallpaper: {
        let walls = modelData.wallpapers || {};
        return String(modelData.wallpaperFile || walls[previewScreen] || walls[Object.keys(walls)[0]] || "");
    }
    readonly property bool wallpaperIsVideo: /\.(mp4|mkv|mov|webm)$/i.test(rawWallpaper)
    property string videoFrame: ""
    readonly property string wallpaperPath: {
        let p = rawWallpaper;
        if (!p) return "";
        if (wallpaperIsVideo) return videoFrame;
        return p.indexOf("://") !== -1 ? p : ("file://" + p);
    }

    function loadVideoFrame() {
        videoFrame = "";
        frameProc.running = false;
        if (!wallpaperIsVideo) return;
        let path = rawWallpaper.indexOf("file://") === 0 ? decodeURIComponent(rawWallpaper.slice(7)) : rawWallpaper;
        if (path.charAt(0) !== "/") return;
        frameProc.target = Caching.getCacheDir("preset-frames") + "/" + Qt.md5(path) + ".jpg";
        frameProc.command = ["bash", "-c",
            "[ -s \"$2\" ] && [ \"$2\" -nt \"$1\" ] && exit 0\n"
            + "ffmpeg -y -hide_banner -loglevel error -ss 0.5 -i \"$1\" -frames:v 1 -vf scale=960:-2 -q:v 3 \"$2\" 2>/dev/null\n"
            + "[ -s \"$2\" ] || ffmpeg -y -hide_banner -loglevel error -i \"$1\" -frames:v 1 -vf scale=960:-2 -q:v 3 \"$2\" 2>/dev/null\n"
            + "[ -s \"$2\" ]",
            "_", path, frameProc.target];
        frameProc.running = true;
    }

    onRawWallpaperChanged: loadVideoFrame()
    Component.onCompleted: loadVideoFrame()

    Process {
        id: frameProc
        property string target: ""
        onExited: function(exitCode) {
            if (exitCode === 0) presetCard.videoFrame = "file://" + frameProc.target;
        }
    }

    readonly property var snapshotLayers: snapshot ? [snapshot.dock, snapshot.bar].filter(l => l && l.file) : []
    readonly property var widgetsLayer: (snapshot && snapshot.widgets) ? snapshot.widgets : (modelData.isSystem ? null : (tab.capturedWidgets[modelData.id] || null))
    readonly property bool widgetsCapturing: !modelData.isSystem && !!modelData.id && !!tab.capturingWidgets[modelData.id]

    function layerSource(layer) {
        return layer ? ("file://" + tab.presetDir(modelData) + "/" + layer.file + "?v=" + (modelData.created || 0)) : "";
    }

    readonly property var primaryScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    readonly property string previewScreen: snapshot ? snapshot.screen : (primaryScreen ? primaryScreen.name : "")
    readonly property real previewWidth: snapshot ? snapshot.width : (primaryScreen ? primaryScreen.width : 1920)
    readonly property real previewHeight: snapshot ? snapshot.height : (primaryScreen ? primaryScreen.height : 1080)
    readonly property var previewWidgets: {
        let widgets = modelData.widgets || {};
        let list = widgets[previewScreen.replace(/[^a-zA-Z0-9_-]/g, "_")] || widgets[previewScreen];
        let result = [];
        for (let i = 0; list && i < list.length; i++) result.push(list[i]);
        return result;
    }

    readonly property string createdText: {
        if (!modelData.created) return "";
        return new Date(modelData.created).toLocaleDateString(Qt.locale(I18n.qtLocaleName), Locale.ShortFormat);
    }

    width: presetCard.tileWidth
    height: previewBox.height + rootObj.s(52)
    radius: ThemeBackend.borderRadius
    clip: true

    color: presetGlass.active ? "transparent" : (presetMouse.pressed ? Qt.darker(presetCard.accentColor, 1.28) : (presetHover.hovered ? Qt.darker(presetCard.accentColor, 1.14) : presetCard.accentColor))
    Behavior on color { ColorAnimation { duration: 150 } }

    GlassFill {
        id: presetGlass
        anchors.fill: parent
        radius: parent.radius
        tintColor: presetCard.accentColor
        tintAmount: presetMouse.pressed ? 0.55 : (presetHover.hovered ? 0.42 : 0.3)
        press: presetMouse.pressed ? 1 : (presetHover.hovered ? 0.25 : 0)
        pulse: Math.min(1, presetCard.flashOpacity * 2.5)
        Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
        Behavior on tintAmount { NumberAnimation { duration: 150 } }
    }

    scale: (presetMouse.pressed ? 0.993 : (presetHover.hovered ? 1.007 : 1.0)) * presetCard.popScale
    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

    HoverHandler {
        id: presetHover
    }

    Rectangle {
        anchors.fill: parent
        radius: ThemeBackend.borderRadius
        color: "#ffffff"
        opacity: presetCard.flashOpacity
        visible: !presetGlass.active && presetCard.flashOpacity > 0.001
    }

    NumberAnimation {
        id: flashAnim
        target: presetCard
        property: "flashOpacity"
        to: 0
        duration: 400
        easing.type: Easing.OutExpo
    }

    SequentialAnimation {
        id: popAnim
        NumberAnimation { target: presetCard; property: "popScale"; to: 1.015; duration: 100; easing.type: Easing.OutQuad }
        NumberAnimation { target: presetCard; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
    }

    MouseArea {
        id: presetMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            popAnim.start();
            presetCard.flashOpacity = 0.15;
            flashAnim.start();
            if (typeof Sounds !== "undefined") {
                Sounds.playSfx("reusables/clickbutton/click.wav");
            }
            presetCard.tab.requestApply(presetCard.modelData);
        }
    }

    Rectangle {
        id: previewBox
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Math.round(width * presetCard.previewHeight / presetCard.previewWidth)
        color: presetCard.modelData.isSystem ? "#404040" : presetCard.paletteColor("mantle", Qt.darker(presetCard.accentColor, 1.15))

        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: previewMask
        }

        Item {
            id: previewMask
            anchors.fill: parent
            visible: false
            layer.enabled: true

            Rectangle {
                width: parent.width
                height: parent.height + ThemeBackend.borderRadius * 2
                radius: ThemeBackend.borderRadius
                color: "white"
            }
        }

        BoundedImage {
            anchors.fill: parent
            source: presetCard.wallpaperPath
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }

        Item {
            id: virtualScreen
            width: presetCard.previewWidth
            height: presetCard.previewHeight
            transformOrigin: Item.TopLeft
            scale: previewBox.width / width
            enabled: false

            Repeater {
                model: (presetCard.widgetsCapturing || (presetCard.widgetsLayer && widgetsImage.status !== Image.Error)) ? [] : presetCard.previewWidgets
                delegate: WidgetPresetMiniWidget {
                    tab: presetCard.tab
                    monName: presetCard.previewScreen
                    previewWidth: presetCard.previewWidth
                    previewHeight: presetCard.previewHeight
                }
            }

            Image {
                id: widgetsImage
                x: presetCard.widgetsLayer ? presetCard.widgetsLayer.x : 0
                y: presetCard.widgetsLayer ? presetCard.widgetsLayer.y : 0
                width: presetCard.widgetsLayer ? presetCard.widgetsLayer.w : 0
                height: presetCard.widgetsLayer ? presetCard.widgetsLayer.h : 0
                source: presetCard.layerSource(presetCard.widgetsLayer)
                sourceSize: Qt.size(Math.max(64, Math.ceil(previewBox.width * Screen.devicePixelRatio)), Math.max(64, Math.ceil(previewBox.height * Screen.devicePixelRatio)))
                fillMode: Image.Stretch
                asynchronous: true
                smooth: true
            }

            Repeater {
                model: presetCard.snapshotLayers
                delegate: Image {
                    required property var modelData
                    x: modelData.x
                    y: modelData.y
                    width: modelData.w
                    height: modelData.h
                    source: presetCard.layerSource(modelData)
                    sourceSize: Qt.size(Math.max(64, Math.ceil(previewBox.width * Screen.devicePixelRatio)), Math.max(64, Math.ceil(previewBox.height * Screen.devicePixelRatio)))
                    fillMode: Image.Stretch
                    asynchronous: true
                    smooth: true
                }
            }
        }
    }

    Item {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.top: previewBox.bottom

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: rootObj.s(10)
            anchors.rightMargin: rootObj.s(8)
            spacing: rootObj.s(6)

            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter
                Layout.fillWidth: false
                Layout.minimumWidth: rootObj.s(24)
                Layout.preferredWidth: Math.ceil(Math.max(nameTextMetrics.advanceWidth, createdLabelMetrics.advanceWidth)) + 2
                spacing: 0

                TextMetrics {
                    id: nameTextMetrics
                    font: nameText.font
                    text: nameText.text
                }

                TextMetrics {
                    id: createdLabelMetrics
                    font: createdLabel.font
                    text: createdLabel.text
                }

                Text {
                    id: nameText
                    text: presetCard.modelData.isSystem ? I18n.t("guide.general.presets.system." + presetCard.modelData.id, presetCard.modelData.name || presetCard.modelData.id) : (presetCard.modelData.name || presetCard.modelData.id || "")
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(12)
                    font.bold: true
                    color: ThemeBackend.text
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    id: createdLabel
                    visible: text !== ""
                    text: presetCard.createdText
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(10)
                    color: ThemeBackend.subtext0
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            Row {
                Layout.alignment: Qt.AlignVCenter
                spacing: rootObj.s(4)

                Repeater {
                    model: ["text", "blue", "mauve", "peach", "green", "red"]
                    delegate: Rectangle {
                        required property string modelData
                        width: rootObj.s(8)
                        height: rootObj.s(8)
                        radius: rootObj.s(4)
                        color: presetCard.paletteColor(modelData, ThemeBackend[modelData])
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredWidth: 0
            }

            ClickButton {
                Layout.alignment: Qt.AlignVCenter
                implicitHeight: rootObj.s(26)
                buttonText: I18n.t("guide.general.presets.export.button", "Export")
                buttonIcon: "󰈇"
                accentColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                cornerRadius: Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                horizontalPadding: rootObj.s(10)
                iconFontSize: rootObj.s(12)
                textFontSize: rootObj.s(11)
                onTriggered: presetCard.tab.exportPreset(presetCard.modelData)
            }

            ClickButton {
                visible: !presetCard.modelData.isSystem
                Layout.alignment: Qt.AlignVCenter
                implicitHeight: rootObj.s(26)
                buttonText: I18n.t("guide.general.presets.share.button", "Share")
                buttonIcon: "\uDB81\uDC97"
                accentColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                cornerRadius: Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                horizontalPadding: rootObj.s(10)
                iconFontSize: rootObj.s(12)
                textFontSize: rootObj.s(11)
                onTriggered: presetCard.tab.sharePreset(presetCard.modelData)
            }

            DeleteButton {
                visible: !presetCard.modelData.isSystem
                size: rootObj.s(26)
                accentColor: ThemeBackend.surface1
                cornerRadius: Math.min(ThemeBackend.borderRadius, rootObj.s(8))
                iconFontSize: rootObj.s(13)
                Layout.alignment: Qt.AlignVCenter
                onClicked: presetCard.tab.deletePreset(presetCard.modelData)
            }
        }
    }
}
