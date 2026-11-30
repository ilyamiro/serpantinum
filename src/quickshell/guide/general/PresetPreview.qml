import QtQuick
import QtQuick.Effects
import Quickshell
import "../../"
import "../../reusables"
import "../display"

Rectangle {
    id: preview
    required property var tab
    required property var preset
    property real cornerRadius: ThemeBackend.borderRadius
    property bool roundBottom: true
    property color baseColor: ThemeBackend.surface0

    readonly property var settings: preset ? (preset.settings || {}) : {}
    readonly property var snapshot: preset ? (preset.snapshot || null) : null
    readonly property var themeSettings: settings.theme || {}
    readonly property var presetPalette: (preset && preset.palette) || themeSettings.colors || {}

    function paletteColor(key, fallback) {
        return presetPalette[key] ? presetPalette[key] : fallback;
    }

    readonly property string wallpaperPath: {
        if (!preset) return "";
        let walls = preset.wallpapers || {};
        let p = preset.wallpaperFile || walls[previewScreen] || walls[Object.keys(walls)[0]] || "";
        if (!p || /\.(mp4|mkv|mov|webm)$/i.test(p)) return "";
        return p.indexOf("://") !== -1 ? p : ("file://" + p);
    }

    readonly property var snapshotLayers: snapshot ? [snapshot.dock, snapshot.bar].filter(l => l && l.file) : []
    readonly property var widgetsLayer: (snapshot && snapshot.widgets) ? snapshot.widgets : ((!preset || preset.isSystem || !tab) ? null : (tab.capturedWidgets[preset.id] || null))

    function layerSource(layer) {
        return layer ? ("file://" + tab.presetDir(preset) + "/" + layer.file + "?v=" + (preset.created || 0)) : "";
    }

    readonly property var primaryScreen: Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
    readonly property string previewScreen: snapshot ? snapshot.screen : (primaryScreen ? primaryScreen.name : "")
    readonly property real previewWidth: snapshot ? snapshot.width : (primaryScreen ? primaryScreen.width : 1920)
    readonly property real previewHeight: snapshot ? snapshot.height : (primaryScreen ? primaryScreen.height : 1080)
    readonly property var previewWidgets: {
        let widgets = (preset && preset.widgets) || {};
        let list = widgets[previewScreen.replace(/[^a-zA-Z0-9_-]/g, "_")] || widgets[previewScreen];
        let result = [];
        for (let i = 0; list && i < list.length; i++) result.push(list[i]);
        return result;
    }

    height: Math.round(width * previewHeight / previewWidth)
    color: preset && preset.isSystem ? "#404040" : paletteColor("mantle", Qt.darker(baseColor, 1.15))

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
            height: parent.height + (preview.roundBottom ? 0 : preview.cornerRadius * 2)
            radius: preview.cornerRadius
            color: "white"
        }
    }

    BoundedImage {
        anchors.fill: parent
        source: preview.wallpaperPath
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    Item {
        width: preview.previewWidth
        height: preview.previewHeight
        transformOrigin: Item.TopLeft
        scale: preview.width / width
        enabled: false

        Repeater {
            model: (preview.widgetsLayer && widgetsImage.status !== Image.Error) ? [] : preview.previewWidgets
            delegate: WidgetPresetMiniWidget {
                tab: preview.tab
                monName: preview.previewScreen
                previewWidth: preview.previewWidth
                previewHeight: preview.previewHeight
            }
        }

        Image {
            id: widgetsImage
            x: preview.widgetsLayer ? preview.widgetsLayer.x : 0
            y: preview.widgetsLayer ? preview.widgetsLayer.y : 0
            width: preview.widgetsLayer ? preview.widgetsLayer.w : 0
            height: preview.widgetsLayer ? preview.widgetsLayer.h : 0
            source: preview.layerSource(preview.widgetsLayer)
            fillMode: Image.Stretch
            asynchronous: true
            smooth: true
            mipmap: true
        }

        Repeater {
            model: preview.snapshotLayers
            delegate: Image {
                required property var modelData
                x: modelData.x
                y: modelData.y
                width: modelData.w
                height: modelData.h
                source: preview.layerSource(modelData)
                fillMode: Image.Stretch
                asynchronous: true
                smooth: true
                mipmap: true
            }
        }
    }
}
