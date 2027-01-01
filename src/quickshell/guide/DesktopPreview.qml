import QtQuick
import QtQuick.Effects
import Quickshell
import "../"
import "../bar"
import "../reusables"
import "../reusables/guide"
import "wallpaper"

Item {
    id: preview

    property string subject: "bar"
    property bool plain: false
    property var bar: barConfig.values
    property var subjectValues: ({})

    readonly property var values: subjectValues || ({})
    readonly property var screenInfo: Quickshell.screens.find(scr => scr.name === wallpaper.screenName) || null
    readonly property real screenWidth: screenInfo && screenInfo.width > 0 ? screenInfo.width : 1920
    readonly property real screenHeight: screenInfo && screenInfo.height > 0 ? screenInfo.height : 1080
    readonly property real unit: screen.height / screenHeight * Scaler.s(1) * (plain ? 1.6 : 2.3)
    readonly property real corner: Math.min(ThemeBackend.borderRadius, 24) * unit

    readonly property string barSide: String(bar.position || "top")
    readonly property bool barVertical: barSide === "left" || barSide === "right"
    readonly property string barStyle: typeof bar.style === "string" ? bar.style : "modular"
    readonly property bool barSolid: barStyle !== "modular"
    readonly property real barThickness: Number(bar.height || 40) * unit
    readonly property real barLength: (barVertical ? screen.height : screen.width) * Number(bar.width || 100) / 100
    readonly property real barReserved: barThickness + (barSolid ? 0 : 4 * unit)
    readonly property real barHidden: bar.autohide ? barReserved * 0.6 : 0

    function insetAt(side) {
        return barSide === side ? barReserved - barHidden : 0;
    }

    property bool settled: false
    function settle() { settled = true; }
    Component.onCompleted: Qt.callLater(settle)

    component Glide: NumberAnimation {
        duration: 420
        easing.type: Easing.BezierSpline
        easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1]
    }

    component Panel: Rectangle {
        color: ThemeBackend.base
        radius: preview.corner
        Behavior on x { enabled: preview.settled; Glide {} }
        Behavior on y { enabled: preview.settled; Glide {} }
        Behavior on width { enabled: preview.settled; Glide {} }
        Behavior on height { enabled: preview.settled; Glide {} }
        Behavior on radius { enabled: preview.settled; Glide {} }
        Behavior on opacity { enabled: preview.settled; NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
    }

    component Glyph: Text {
        property real size: 16
        font.family: ThemeBackend.iconFont
        font.pixelSize: Math.max(1, size * preview.unit)
        color: ThemeBackend.text
    }

    ConfigSection {
        id: barConfig
        section: "bar"
        defaults: ({
            "position": "top",
            "width": 100,
            "height": 40,
            "style": "modular",
            "centerByEdges": true,
            "autohide": false,
            "modules": {
                "left": ["left", "workspaces", "media"],
                "center": ["timedate", "info", "weather"],
                "right": ["tray", ["kb", "wifi", "bt", "vol", "bat"]]
            }
        })
    }

    CurrentWallpaper {
        id: wallpaper
        Component.onCompleted: refresh()
    }

    Rectangle {
        id: screenMask
        width: screen.width
        height: screen.height
        radius: ThemeBackend.borderRadius
        visible: false
        layer.enabled: true
    }

    Item {
        id: screen
        anchors.fill: parent
        anchors.margins: preview.plain ? Scaler.s(12) : 0

        layer.enabled: true
        layer.smooth: true
        layer.effect: MultiEffect {
            autoPaddingEnabled: false
            maskEnabled: true
            maskSource: screenMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }

        Rectangle {
            anchors.fill: parent
            color: ThemeBackend.surface1
        }

        Image {
            anchors.fill: parent
            source: {
                if (wallpaper.path === "") return "";
                return wallpaper.isVideo ? "file://" + Caching.getCacheDir("wallpaper") + "/current_wallpaper.png?rev=" + wallpaper.revision : Caching.fileUrl(wallpaper.path);
            }
            sourceSize.width: 1024
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 250 } }
        }

        Panel {
            id: barItem
            readonly property real edge: preview.barSolid ? 0 : 4 * preview.unit
            readonly property real hidden: preview.barHidden
            readonly property color pillColor: preview.barSolid ? "transparent" : ThemeBackend.base

            width: preview.barVertical ? preview.barThickness : preview.barLength - (preview.barSolid ? 0 : edge * 2)
            height: preview.barVertical ? preview.barLength - (preview.barSolid ? 0 : edge * 2) : preview.barThickness
            x: preview.barSide === "left" ? edge - hidden : (preview.barSide === "right" ? screen.width - width - edge + hidden : (screen.width - width) / 2)
            y: preview.barSide === "top" ? edge - hidden : (preview.barSide === "bottom" ? screen.height - height - edge + hidden : (screen.height - height) / 2)
            color: preview.barSolid ? ThemeBackend.base : "transparent"
            radius: preview.barStyle === "fill" || preview.barLength >= (preview.barVertical ? screen.height : screen.width) ? 0 : preview.corner
            opacity: preview.subject === "bar" ? 1 : 0.75
            Behavior on color { ColorAnimation { duration: 250 } }

            Repeater {
                model: ["left", "center", "right"]

                Grid {
                    id: side
                    required property string modelData
                    readonly property real inset: preview.barSolid ? 6 * preview.unit : 0
                    readonly property real along: {
                        let total = preview.barVertical ? barItem.height : barItem.width;
                        let own = preview.barVertical ? height : width;
                        if (modelData === "left") return inset;
                        if (modelData === "right") return total - own - inset;
                        return (total - own) / 2;
                    }

                    columns: preview.barVertical ? 1 : Math.max(1, sideModules.count)
                    spacing: 5 * preview.unit
                    x: preview.barVertical ? 0 : along
                    y: preview.barVertical ? along : 0

                    Repeater {
                        id: sideModules
                        model: {
                            let modules = preview.bar.modules;
                            return modules && Array.isArray(modules[side.modelData]) ? modules[side.modelData] : [];
                        }

                        Rectangle {
                            id: pill
                            required property var modelData
                            readonly property var ids: typeof modelData === "string" ? [modelData] : Array.from(modelData)
                            readonly property real length: (ids.length * 26 + 10) * preview.unit

                            width: preview.barVertical ? preview.barThickness : length
                            height: preview.barVertical ? length : preview.barThickness
                            radius: preview.corner
                            color: barItem.pillColor

                            Grid {
                                anchors.centerIn: parent
                                columns: preview.barVertical ? 1 : pill.ids.length
                                spacing: 10 * preview.unit

                                Repeater {
                                    model: pill.ids

                                    Glyph {
                                        required property var modelData
                                        readonly property var type: BarModuleRegistry.types[BarModuleRegistry.normalizeId(modelData)]
                                        text: type && type.icon ? type.icon : "󰅂"
                                        size: 16
                                        color: type && type.accent ? ThemeBackend.accentColor(type.accent) : ThemeBackend.text
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Loader {
            anchors.fill: parent
            active: preview.subject === "notifications"
            sourceComponent: Item {
                id: notificationStage
                readonly property real horizontal: Number(preview.values.horizontal) / 100
                readonly property real vertical: Number(preview.values.vertical) / 100
                readonly property real margin: 8 * preview.unit
                readonly property real usableTop: preview.insetAt("top") + margin
                readonly property real usableLeft: preview.insetAt("left") + margin
                readonly property real usableWidth: screen.width - usableLeft - preview.insetAt("right") - margin
                readonly property real usableHeight: screen.height - usableTop - preview.insetAt("bottom") - margin

                Repeater {
                    model: 2

                    Panel {
                        id: note
                        required property int index
                        readonly property real stackHeight: height * 2 + notificationStage.margin
                        width: 270 * preview.unit
                        height: 62 * preview.unit
                        x: notificationStage.usableLeft + (notificationStage.usableWidth - width) * Math.round(notificationStage.horizontal * 20) / 20
                        y: notificationStage.usableTop + (notificationStage.usableHeight - stackHeight) * Math.round(notificationStage.vertical * 20) / 20 + index * (height + notificationStage.margin)
                        opacity: preview.values.silent ? 0.35 : 1

                        Rectangle {
                            id: noteIcon
                            x: 10 * preview.unit
                            anchors.verticalCenter: parent.verticalCenter
                            width: 38 * preview.unit
                            height: width
                            radius: preview.corner
                            color: note.index === 0 ? ThemeBackend.mauve : ThemeBackend.surface1

                            Glyph {
                                anchors.centerIn: parent
                                text: preview.values.silent ? "󰂛" : "󰂚"
                                size: 20
                                color: note.index === 0 ? ThemeBackend.crust : ThemeBackend.text
                            }
                        }

                        Column {
                            x: noteIcon.x + noteIcon.width + 10 * preview.unit
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8 * preview.unit

                            Rectangle {
                                width: 110 * preview.unit
                                height: 7 * preview.unit
                                radius: height / 2
                                color: ThemeBackend.text
                            }

                            Rectangle {
                                width: 170 * preview.unit
                                height: 6 * preview.unit
                                radius: height / 2
                                color: ThemeBackend.surface2
                            }
                        }
                    }
                }
            }
        }

        Loader {
            anchors.fill: parent
            active: preview.subject === "osd"
            sourceComponent: Item {
                id: osdStage
                readonly property bool vertical: preview.values.orientation === "vertical"
                readonly property bool attached: preview.values.attachToBar !== false && preview.barSolid && !preview.bar.autohide && preview.barVertical === vertical
                readonly property real horizontal: Number(preview.values.horizontalPosition) / 100
                readonly property real position: Number(preview.values.verticalPosition) / 100

                Panel {
                    id: osdPanel
                    width: (osdStage.vertical ? 46 : 230) * preview.unit
                    height: (osdStage.vertical ? 230 : 46) * preview.unit
                    x: osdStage.attached && preview.barVertical ? (preview.barSide === "left" ? preview.barThickness : screen.width - preview.barThickness - width) : (screen.width - width) * osdStage.horizontal
                    y: osdStage.attached && !preview.barVertical ? (preview.barSide === "top" ? preview.barThickness : screen.height - preview.barThickness - height) : (screen.height - height) * osdStage.position

                    Rectangle {
                        id: osdIcon
                        width: 32 * preview.unit
                        height: width
                        x: 7 * preview.unit
                        y: 7 * preview.unit
                        radius: preview.corner
                        color: ThemeBackend.surface1

                        Glyph {
                            anchors.centerIn: parent
                            text: "󰕾"
                            size: 18
                        }
                    }

                    Rectangle {
                        id: osdTrack
                        readonly property real start: osdIcon.x + osdIcon.width + 9 * preview.unit
                        readonly property real length: 166 * preview.unit
                        x: osdStage.vertical ? (osdPanel.width - width) / 2 : start
                        y: osdStage.vertical ? start : (osdPanel.height - height) / 2
                        width: osdStage.vertical ? 12 * preview.unit : length
                        height: osdStage.vertical ? length : 12 * preview.unit
                        radius: Math.min(width, height) / 2
                        color: ThemeBackend.surface1

                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: osdStage.vertical ? parent.width : parent.width * 0.65
                            height: osdStage.vertical ? parent.height * 0.65 : parent.height
                            radius: parent.radius
                            color: ThemeBackend.mauve
                        }
                    }
                }
            }
        }
    }
}
