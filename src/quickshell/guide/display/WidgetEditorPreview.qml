import QtQuick
import QtQuick.Effects
import "../../"
import "../../widgets"

Item {
    id: preview
    required property string wallpaper
    required property var screenDims
    required property bool classic

    readonly property real corner: ThemeBackend.borderRadius
    readonly property var sections: WidgetRegistry.sections
    readonly property var cards: {
        let items = (sections[0]?.items ?? []).filter(item => !WidgetRegistry.isPluginType(item.id)).map(item => {
            let size = WidgetRegistry.defaultSize(item.id);
            return { id: item.id, icon: item.icon, name: item.name, wide: size.w / size.h >= 2.6 };
        });
        let narrow = items.filter(item => !item.wide);
        if (narrow.length % 2 === 1) narrow[narrow.length - 1].wide = true;
        return items.filter(item => !narrow.includes(item)).concat(narrow);
    }

    implicitHeight: Math.round(width * screenDims.h / screenDims.w)

    component Backdrop: Image {
        anchors.fill: parent
        source: preview.wallpaper
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        sourceSize.width: 1024
    }

    component Label: Text {
        font.family: ThemeBackend.fontFamily
        font.pixelSize: 12
        font.bold: true
        color: ThemeBackend.text
        textFormat: Text.PlainText
    }

    component Glyph: Text {
        font.family: ThemeBackend.iconFont
        font.pixelSize: 14
        color: ThemeBackend.subtext0
    }

    component Panel: Rectangle {
        radius: Math.min(preview.corner, height / 2)
        color: ThemeBackend.surface0
    }

    component GlyphButton: Panel {
        property alias icon: glyph.text
        property alias iconSize: glyph.font.pixelSize
        property alias iconColor: glyph.color
        width: height

        Glyph {
            id: glyph
            anchors.centerIn: parent
        }
    }

    component DoneButton: Panel {
        property alias textSize: doneLabel.font.pixelSize
        property real padding: 12
        width: doneLabel.implicitWidth + padding * 2
        color: ThemeBackend.mauve

        Label {
            id: doneLabel
            anchors.centerIn: parent
            text: I18n.t("widgets.redactor.done")
            color: ThemeBackend.crust
        }
    }

    Item {
        id: screenItem
        readonly property real sidebarWidth: Math.min(326, width * 0.36)
        readonly property real sidebarSpace: sidebarWidth + 24
        readonly property real fitScale: preview.classic ? 1 : Math.min(1 - (sidebarSpace + 64) / width, 1 - 64 / height)

        width: preview.screenDims.w
        height: preview.screenDims.h
        transformOrigin: Item.TopLeft
        scale: preview.width / width
        layer.enabled: true
        layer.mipmap: true
        layer.smooth: true
        layer.textureSize: Qt.size(Math.ceil(preview.width * Screen.devicePixelRatio * 4), Math.ceil(preview.height * Screen.devicePixelRatio * 4))

        Backdrop {}

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(ThemeBackend.crust, preview.classic ? 0.55 : 0.78)
        }

        Rectangle {
            id: desktopMask
            width: desktop.width
            height: desktop.height
            radius: preview.corner / desktop.scale
            visible: false
            layer.enabled: !preview.classic
        }

        Item {
            id: desktop
            x: preview.classic ? 0 : (screenItem.width - screenItem.sidebarSpace - width * scale) / 2
            y: height * (1 - scale) / 2
            width: screenItem.width
            height: screenItem.height
            transformOrigin: Item.TopLeft
            scale: screenItem.fitScale
            layer.enabled: !preview.classic
            layer.effect: MultiEffect {
                autoPaddingEnabled: false
                maskEnabled: true
                maskSource: desktopMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            Backdrop { visible: !preview.classic }

            Label {
                x: parent.width * 0.08
                y: parent.height * 0.08
                text: "12:45"
                font.pixelSize: 150
            }

            Panel {
                x: parent.width * 0.08
                y: parent.height * 0.36
                width: 420
                height: 150

                Panel {
                    id: cover
                    x: 16
                    y: 16
                    width: 118
                    height: 118
                    color: ThemeBackend.mauve

                    Glyph {
                        anchors.centerIn: parent
                        text: "󰝚"
                        font.pixelSize: 56
                        color: ThemeBackend.crust
                    }
                }

                Label {
                    x: 154
                    y: 26
                    width: 250
                    elide: Text.ElideRight
                    text: WidgetRegistry.types.music?.name ?? ""
                    font.pixelSize: 24
                }

                Row {
                    x: 154
                    y: 66
                    spacing: 22

                    Repeater {
                        model: ["󰒮", "󰏤", "󰒭"]
                        Glyph {
                            required property string modelData
                            text: modelData
                            font.pixelSize: 30
                            color: ThemeBackend.text
                        }
                    }
                }

                Panel {
                    x: 154
                    y: 118
                    width: 250
                    height: 8
                    color: ThemeBackend.surface2

                    Panel {
                        width: 110
                        height: parent.height
                        color: ThemeBackend.mauve
                    }
                }
            }

            Panel {
                x: parent.width * 0.68
                y: parent.height * 0.12
                width: 300
                height: 230

                Glyph {
                    x: 26
                    y: 24
                    text: "󰖕"
                    font.pixelSize: 84
                    color: ThemeBackend.mauve
                }

                Label {
                    anchors.right: parent.right
                    anchors.rightMargin: 26
                    y: 34
                    text: "21°"
                    font.pixelSize: 62
                }

                Row {
                    x: 26
                    y: 142
                    spacing: 16

                    Repeater {
                        model: ["󰖙", "󰖕", "󰖐", "󰖗"]
                        GlyphButton {
                            required property string modelData
                            height: 50
                            color: ThemeBackend.surface1
                            icon: modelData
                            iconSize: 28
                            iconColor: ThemeBackend.text
                        }
                    }
                }
            }
        }

        Rectangle {
            visible: !preview.classic
            x: screenItem.width - screenItem.sidebarSpace
            y: 24
            width: screenItem.sidebarWidth
            height: screenItem.height - 48
            radius: preview.corner
            color: ThemeBackend.base
            clip: true

            Label {
                x: 15
                y: 12
                height: 26
                verticalAlignment: Text.AlignVCenter
                text: I18n.t("guide.tabs.display_widgets", "Widgets")
                font.pixelSize: 14
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: 12
                y: 12
                spacing: 6

                GlyphButton { height: 26; icon: "󰗩"; iconSize: 13 }
                GlyphButton { height: 26; icon: "󰕰"; iconSize: 13 }
                DoneButton { height: 26; textSize: 11 }
            }

            Panel {
                id: tabs
                readonly property real idleWidth: Math.min(40, (width - 128) / Math.max(1, preview.sections.length - 1))
                x: 12
                y: 48
                width: parent.width - 24
                height: 30

                Row {
                    x: 2
                    y: 2

                    Repeater {
                        model: preview.sections

                        Panel {
                            required property var modelData
                            required property int index
                            readonly property bool current: index === 0
                            width: current ? tabs.width - 4 - tabs.idleWidth * (preview.sections.length - 1) : tabs.idleWidth
                            height: 26
                            color: current ? ThemeBackend.mauve : "transparent"

                            Row {
                                anchors.centerIn: parent
                                spacing: 6
                                Glyph {
                                    text: modelData.icon
                                    color: current ? ThemeBackend.crust : ThemeBackend.subtext0
                                }
                                Label {
                                    visible: current
                                    text: modelData.name
                                    font.pixelSize: 11
                                    color: ThemeBackend.crust
                                }
                            }
                        }
                    }
                }
            }

            Flow {
                id: cardFlow
                x: 12
                y: 88
                width: parent.width - 24
                spacing: 8

                Repeater {
                    model: preview.cards

                    Rectangle {
                        required property var modelData
                        width: modelData.wide ? cardFlow.width : (cardFlow.width - 8) / 2
                        height: 106
                        radius: preview.corner
                        color: ThemeBackend.surface0

                        Item {
                            x: 5
                            y: 5
                            width: parent.width - 10
                            height: 76
                            clip: true

                            Backdrop {}

                            Label {
                                anchors.centerIn: parent
                                visible: modelData.id === "time" || modelData.id === "clock"
                                text: "12:45"
                                font.pixelSize: 34
                            }

                            GlyphButton {
                                anchors.centerIn: parent
                                visible: modelData.id !== "time" && modelData.id !== "clock"
                                height: 52
                                icon: modelData.icon
                                iconSize: 26
                                iconColor: ThemeBackend.mauve
                            }
                        }

                        Row {
                            x: 11
                            y: 81
                            height: 25
                            spacing: 6
                            Glyph {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.icon
                                font.pixelSize: 12
                            }
                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.name
                                font.pixelSize: 11
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            visible: preview.classic
            anchors.horizontalCenter: parent.horizontalCenter
            y: screenItem.height - height - 24
            width: toolbarRow.width + 20
            height: 62
            radius: preview.corner
            color: ThemeBackend.base

            Row {
                id: toolbarRow
                x: 10
                y: 10
                spacing: 6

                Repeater {
                    model: preview.sections

                    Item {
                        required property var modelData
                        width: chip.width + 20
                        height: 42

                        Row {
                            id: chip
                            anchors.centerIn: parent
                            spacing: 8
                            Glyph {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.icon
                                font.pixelSize: 15
                            }
                            Label {
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.name
                                color: ThemeBackend.subtext0
                            }
                        }
                    }
                }

                GlyphButton { height: 42; icon: "󰕰"; iconSize: 16; iconColor: ThemeBackend.text }
                GlyphButton { height: 42; icon: "󰑐"; iconSize: 16; iconColor: ThemeBackend.text }
                DoneButton { height: 42; padding: 14; textSize: 12 }
            }
        }
    }
}
