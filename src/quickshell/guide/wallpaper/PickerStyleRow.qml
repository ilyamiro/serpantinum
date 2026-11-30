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
    searchKeywords: "wallpaper picker style layout view grid carousel wheel gallery coverflow arc selector look appearance"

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
                radius: ThemeBackend.borderRadius
                color: tileMouse.pressed
                    ? Qt.darker(ThemeBackend.surface0, 1.15)
                    : (tile.selected
                        ? (tile.hovered ? Qt.lighter(ThemeBackend.surface0, 1.30) : Qt.lighter(ThemeBackend.surface0, 1.24))
                        : (tile.hovered ? Qt.lighter(ThemeBackend.surface0, 1.10) : ThemeBackend.surface0))
                border.width: tile.selected ? row.rootObj.s(2) : 0
                border.color: ThemeBackend.mauve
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
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: stage.h * 0.06
                            width: stage.w * 0.42
                            height: Math.max(2, stage.h * 0.07)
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
                                required property var modelData
                                sourceComponent: miniCard
                                x: stage.w * modelData.x
                                width: stage.w * modelData.w
                                height: stage.h * modelData.h
                                y: stage.h * 0.55 - height / 2
                                opacity: modelData.sel ? 1.0 : 0.55
                                transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.35, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                            }
                        }

                        Repeater {
                            model: tile.modelData === "grid" ? 12 : 0
                            delegate: Loader {
                                required property int index
                                sourceComponent: miniCard
                                readonly property real cw: (stage.w * 0.84) / 4
                                readonly property real ch: (stage.h * 0.72) / 3
                                x: stage.w * 0.08 + (index % 4) * cw + cw * 0.06
                                y: stage.h * 0.22 + Math.floor(index / 4) * ch + ch * 0.08
                                width: cw * 0.88
                                height: ch * 0.84
                                opacity: index === 5 ? 1.0 : 0.5
                            }
                        }

                        Repeater {
                            model: tile.modelData === "wheel" ? [
                                { a: -1.30, s: 0.62 },
                                { a: -1.02, s: 0.8 },
                                { a: -0.785, s: 1.0 },
                                { a: -0.55, s: 0.8 },
                                { a: -0.33, s: 0.62 }
                            ] : []
                            delegate: Loader {
                                required property var modelData
                                sourceComponent: miniCard
                                readonly property real r: stage.h * 1.05
                                readonly property real cx: stage.h * 0.38 - r * Math.cos(-0.785)
                                readonly property real cy: stage.h * 0.56 - r * Math.sin(-0.785)
                                width: stage.h * 0.34 * modelData.s
                                height: width * 9 / 16
                                x: cx + r * Math.cos(modelData.a) - width / 2 + (modelData.s === 1.0 ? stage.h * 0.05 : 0)
                                y: cy + r * Math.sin(modelData.a) - height / 2
                                rotation: (modelData.a + 0.785) * 180 / Math.PI * 0.3
                                opacity: modelData.s === 1.0 ? 1.0 : 0.5
                            }
                        }

                        Repeater {
                            model: tile.modelData === "gallery" ? [-2, -1, 0, 1, 2] : []
                            delegate: Loader {
                                id: galleryCard
                                required property var modelData
                                sourceComponent: miniCard
                                height: stage.h * 0.46 * (1 + 0.07 * Math.abs(modelData))
                                width: stage.h * 0.46 * 0.74
                                x: stage.w / 2 + modelData * (stage.h * 0.38) * (1 + 0.08 * Math.abs(modelData)) - width / 2
                                y: stage.h * 0.46 - height / 2
                                opacity: modelData === 0 ? 1.0 : 0.6
                                transform: Rotation {
                                    origin.x: galleryCard.width / 2
                                    origin.y: galleryCard.height / 2
                                    axis { x: 0; y: 1; z: 0 }
                                    angle: modelData * 24
                                }
                            }
                        }

                        Repeater {
                            model: tile.modelData === "gallery" ? 1 : 0
                            delegate: Rectangle {
                                x: stage.w * 0.07
                                y: stage.h * 0.8
                                width: stage.w * 0.3
                                height: Math.max(2, stage.h * 0.06)
                                radius: height / 2
                                color: ThemeBackend.text
                                opacity: 0.7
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
