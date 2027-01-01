import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../"
import "../../reusables"

Rectangle {
    id: styleCard
    required property var tab
    required property var variant
    property bool selected: false
    readonly property bool classic: variant.id === "classic"

    readonly property var rootObj: tab.rootObj
    property real popScale: 1.0
    property real flashOpacity: 0.0

    signal picked(string id)

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: innerCol.implicitHeight + rootObj.s(16)
    radius: ThemeBackend.borderRadius
    clip: true

    color: ThemeBackend.liquidGlass ? "transparent" : (mouse.pressed
        ? Qt.darker(ThemeBackend.surface0, 1.15)
        : (selected
            ? (mouse.containsMouse ? Qt.lighter(ThemeBackend.surface0, 1.30) : Qt.lighter(ThemeBackend.surface0, 1.24))
            : (mouse.containsMouse ? Qt.lighter(ThemeBackend.surface0, 1.10) : ThemeBackend.surface0)))

    GlassFill {
        id: glass
        anchors.fill: parent
        radius: parent.radius
        tintColor: ThemeBackend.surface0
        tintAmount: styleCard.selected ? 0.45 : 0.25
        press: mouse.pressed ? 0.8 : (mouse.containsMouse ? 0.25 : 0)
        pulse: Math.min(1, styleCard.flashOpacity * 2.5)
        Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
    }

    Behavior on color { ColorAnimation { duration: 150 } }

    scale: (mouse.pressed ? 0.985 : (mouse.containsMouse ? 1.015 : 1.0)) * styleCard.popScale
    Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: "#ffffff"
        opacity: styleCard.flashOpacity
        visible: !glass.active && styleCard.flashOpacity > 0.001
    }

    NumberAnimation {
        id: flashAnim
        target: styleCard
        property: "flashOpacity"
        to: 0
        duration: 400
        easing.type: Easing.OutExpo
    }

    SequentialAnimation {
        id: popAnim
        NumberAnimation { target: styleCard; property: "popScale"; to: 1.02; duration: 100; easing.type: Easing.OutQuad }
        NumberAnimation { target: styleCard; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            popAnim.start();
            styleCard.flashOpacity = 0.15;
            flashAnim.start();
            Sounds.playSfx("reusables/clickbutton/click.wav");
            styleCard.picked(styleCard.variant.id);
        }
    }

    ColumnLayout {
        id: innerCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: rootObj.s(8)
        spacing: rootObj.s(8)

        Item {
            id: preview
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(width * 9 / 16)

            Rectangle {
                id: previewMask
                anchors.fill: parent
                radius: ThemeBackend.borderRadius
                visible: false
                layer.enabled: true
            }

            Item {
                anchors.fill: parent
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: previewMask
                }

                BoundedImage {
                    id: backdrop
                    anchors.fill: parent
                    source: styleCard.tab.getWallpaperSource(styleCard.tab.monitorsList.length > 0 ? styleCard.tab.monitorsList[0].name : "")
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }

                Rectangle {
                    anchors.fill: parent
                    color: Qt.alpha(ThemeBackend.crust, styleCard.classic ? 0.55 : 0.78)
                }

                Item {
                    id: desktop
                    x: styleCard.classic ? 0 : preview.width * 0.04
                    width: styleCard.classic ? preview.width : preview.width * 0.66
                    height: width * 9 / 16
                    anchors.verticalCenter: parent.verticalCenter

                    BoundedImage {
                        anchors.fill: parent
                        visible: !styleCard.classic
                        source: backdrop.source
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }

                    Rectangle {
                        x: parent.width * 0.1
                        y: parent.height * 0.14
                        width: parent.width * 0.34
                        height: parent.height * 0.26
                        radius: Math.min(ThemeBackend.borderRadius, rootObj.s(4))
                        color: ThemeBackend.surface0
                    }

                    Rectangle {
                        x: parent.width * 0.56
                        y: parent.height * 0.14
                        width: parent.width * 0.3
                        height: parent.height * 0.46
                        radius: Math.min(ThemeBackend.borderRadius, rootObj.s(4))
                        color: ThemeBackend.surface0
                    }
                }

                Rectangle {
                    x: styleCard.classic ? (parent.width - width) / 2 : parent.width * 0.74
                    y: styleCard.classic ? parent.height * 0.82 : parent.height * 0.06
                    width: parent.width * (styleCard.classic ? 0.62 : 0.22)
                    height: parent.height * (styleCard.classic ? 0.12 : 0.88)
                    radius: Math.min(ThemeBackend.borderRadius, rootObj.s(4))
                    color: ThemeBackend.base

                    Grid {
                        id: entries
                        readonly property real gap: rootObj.s(3)
                        readonly property real cell: styleCard.classic ? parent.height - gap * 2 : parent.width - gap * 2
                        anchors.fill: parent
                        anchors.margins: gap
                        columns: styleCard.classic ? 5 : 1
                        spacing: gap

                        Repeater {
                            model: styleCard.classic ? 5 : 4

                            Rectangle {
                                required property int index
                                width: styleCard.classic ? (entries.width - entries.gap * 4) / 5 : entries.cell
                                height: styleCard.classic ? entries.cell : (index === 0 ? rootObj.s(6) : (entries.height - rootObj.s(6) - entries.gap * 3) / 3)
                                radius: Math.min(ThemeBackend.borderRadius, rootObj.s(3))
                                color: index === 0 ? ThemeBackend.mauve : ThemeBackend.surface0
                            }
                        }
                    }
                }
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.leftMargin: rootObj.s(2)
            Layout.rightMargin: rootObj.s(2)
            Layout.bottomMargin: rootObj.s(2)
            text: styleCard.variant.name
            textFormat: Text.PlainText
            font.family: ThemeBackend.fontFamily
            font.pixelSize: rootObj.s(13)
            font.weight: Font.Bold
            color: ThemeBackend.text
        }
    }
}
