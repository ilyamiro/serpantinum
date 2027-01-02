pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/guide"

SettingsRow {
    id: row
    required property var tab

    readonly property string current: Wallpaper.pickerStyle

    rootObj: row.tab.rootObj
    settingId: "wallpaper_picker_style"
    icon: "󰕰"
    title: I18n.t("guide.theme.wallpaper.picker_style.title", "Picker style")
    description: I18n.t("guide.theme.wallpaper.picker_style.desc", "How wallpapers are laid out in the wallpaper picker")
    searchKeywords: "wallpaper picker style layout view grid carousel gallery coverflow arc selector look appearance"

    bottomContent: GridLayout {
        id: tilesGrid
        Layout.fillWidth: true
        columns: Math.max(1, Math.min(4, Math.floor(width / rootObj.s(150))))
        columnSpacing: rootObj.s(10)
        rowSpacing: rootObj.s(10)

        Repeater {
            model: Wallpaper.pickerStyles

            delegate: Rectangle {
                id: tile
                required property string modelData
                readonly property bool selected: row.current === modelData
                readonly property bool hovered: tileHover.hovered
                readonly property real u: row.rootObj.s(1)
                readonly property color cardA: tile.selected ? ThemeBackend.mauve : ThemeBackend.surface2
                readonly property color cardB: tile.selected ? ThemeBackend.blue : ThemeBackend.overlay0

                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: tileCol.implicitHeight + row.rootObj.s(16)
                radius: ThemeBackend.borderRadius + (tile.selected ? 0.8 * Math.min(8, ThemeBackend.borderRadius) : 0)
                Behavior on radius { NumberAnimation { duration: 400; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.42, 1.67, 0.21, 0.9, 1, 1] } }
                color: tileMouse.pressed
                    ? Qt.darker(ThemeBackend.surface0, 1.15)
                    : (tile.selected
                        ? (tile.hovered ? Qt.lighter(ThemeBackend.surface0, 1.30) : Qt.lighter(ThemeBackend.surface0, 1.24))
                        : (tile.hovered ? Qt.lighter(ThemeBackend.surface0, 1.10) : ThemeBackend.surface0))
                Behavior on color { ColorAnimation { duration: 150 } }
                scale: tileMouse.pressed ? 0.985 : (tile.hovered ? 1.015 : 1.0)
                Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

                HoverHandler { id: tileHover }

                MouseArea {
                    id: tileMouse
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (row.current !== tile.modelData) Config.setSetting("wallpaperPicker.style", tile.modelData);
                    }
                }

                Component {
                    id: miniCard
                    Rectangle {
                        radius: Math.max(1, 3 * tile.u)
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: tile.cardA }
                            GradientStop { position: 1.0; color: tile.cardB }
                        }
                    }
                }

                ColumnLayout {
                    id: tileCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: row.rootObj.s(8)
                    spacing: row.rootObj.s(8)

                    Rectangle {
                        id: stage
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.round(width * 9 / 16)
                        radius: ThemeBackend.borderRadius
                        color: tile.modelData === "gallery" ? Qt.darker(ThemeBackend.crust, 1.4) : ThemeBackend.crust
                        clip: true
                        opacity: tile.selected ? 1.0 : (tile.hovered ? 0.85 : 0.65)
                        Behavior on opacity { NumberAnimation { duration: 150 } }

                        readonly property real w: width
                        readonly property real h: height

                        Rectangle {
                            visible: tile.modelData !== "classic"
                            z: 50
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: stage.h * (tile.modelData === "grid" ? 0.113 : 0.294)
                            width: stage.w * 0.32
                            height: Math.max(2, stage.h * 0.044)
                            radius: height / 2
                            color: ThemeBackend.surface1
                        }

                        Repeater {
                            model: tile.modelData === "classic" ? [
                                { x: 0.04, w: 0.12, h: 0.42, sel: false },
                                { x: 0.17, w: 0.14, h: 0.5, sel: false },
                                { x: 0.33, w: 0.36, h: 0.66, sel: true },
                                { x: 0.71, w: 0.14, h: 0.5, sel: false },
                                { x: 0.86, w: 0.12, h: 0.42, sel: false }
                            ] : []
                            delegate: Loader {
                                id: classicCard
                                required property var modelData
                                sourceComponent: miniCard
                                x: stage.w * modelData.x
                                width: stage.w * modelData.w
                                height: stage.h * modelData.h
                                y: stage.h * 0.55 - height / 2
                                opacity: modelData.sel ? 1.0 : 0.55
                                transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.35, 0, 0.175 * classicCard.height, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                            }
                        }

                        Repeater {
                            model: tile.modelData === "grid" ? 16 : 0
                            delegate: Loader {
                                required property int index
                                readonly property bool sel: index === 5
                                sourceComponent: miniCard
                                readonly property real cw: stage.w * 0.1766
                                readonly property real ch: stage.h * 0.1806
                                x: stage.w * 0.147 + (index % 4) * cw + stage.w * 0.0026
                                y: stage.h * 0.165 + Math.floor(index / 4) * ch + stage.h * 0.0046
                                width: cw - stage.w * 0.0052
                                height: ch - stage.h * 0.0093
                                scale: sel ? 1.04 : 1.0
                                z: sel ? 1 : 0

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Math.max(1, 3 * tile.u)
                                    color: "#000000"
                                    opacity: parent.sel ? 0.0 : 0.3
                                }
                            }
                        }

                        Repeater {
                            model: tile.modelData === "gallery" ? [-5, -4, -3, -2, -1, 0, 1, 2, 3, 4, 5] : []
                            delegate: Loader {
                                id: galleryCard
                                required property var modelData
                                readonly property real a: Math.abs(modelData)
                                readonly property real offset: Math.sign(modelData) * (Math.min(a, 1) * 0.4663 + Math.max(a - 1, 0) * 0.1228)
                                sourceComponent: miniCard
                                height: stage.h * 0.36
                                width: stage.h * (a === 0 ? 0.64 : 0.2664)
                                x: stage.w / 2 + offset * stage.h - width / 2
                                y: stage.h * 0.526 - height / 2
                                z: a
                                scale: 1 + 0.04 * Math.max(a - 1, 0)
                                transform: Rotation {
                                    origin.x: galleryCard.width / 2
                                    origin.y: galleryCard.height / 2
                                    axis { x: 0; y: 1; z: 0 }
                                    angle: -Math.sign(galleryCard.modelData) * 15
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: Math.max(1, 3 * tile.u)
                                    visible: galleryCard.a > 0
                                    opacity: 0.45
                                    gradient: Gradient {
                                        orientation: Gradient.Horizontal
                                        GradientStop { position: 0.0; color: galleryCard.modelData > 0 ? "#000000" : "transparent" }
                                        GradientStop { position: 1.0; color: galleryCard.modelData > 0 ? "transparent" : "#000000" }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        text: I18n.t("guide.theme.wallpaper.picker_style." + tile.modelData)
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: row.rootObj.s(11)
                        font.bold: tile.selected
                        color: tile.selected ? ThemeBackend.text : ThemeBackend.subtext0
                    }
                }
            }
        }
    }
}
