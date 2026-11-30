import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../"
import "../../reusables"

Rectangle {
    id: card
    required property var rootObj
    required property real tileWidth

    property string title: ""
    property string subtitle: ""
    property string previewSource: ""
    property var dotColors: []
    property bool showStar: false
    property bool starred: false
    property color accentColor: ThemeBackend.surface0

    default property alias actions: actionRow.data

    signal starClicked()

    width: card.tileWidth
    height: previewBox.height + rootObj.s(52)
    radius: ThemeBackend.borderRadius
    clip: true

    color: cardGlass.active ? "transparent" : (cardHover.hovered ? Qt.darker(card.accentColor, 1.14) : card.accentColor)
    Behavior on color { ColorAnimation { duration: 150 } }

    GlassFill {
        id: cardGlass
        anchors.fill: parent
        radius: parent.radius
        tintColor: card.accentColor
        tintAmount: cardHover.hovered ? 0.42 : 0.3
        Behavior on tintAmount { NumberAnimation { duration: 150 } }
    }

    HoverHandler {
        id: cardHover
    }

    Rectangle {
        id: previewBox
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Math.round(width * 9 / 16)
        color: ThemeBackend.mantle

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

        Image {
            anchors.fill: parent
            source: card.previewSource
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
        }

        Item {
            id: starButton
            visible: card.showStar
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.leftMargin: card.rootObj.s(4)
            anchors.topMargin: card.rootObj.s(4)
            width: card.rootObj.s(30)
            height: card.rootObj.s(30)
            scale: starMouse.pressed ? 0.9 : (starMouse.containsMouse ? 1.15 : 1.0)
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }

            Text {
                anchors.centerIn: parent
                text: card.starred ? "󰓎" : "󰓒"
                font.family: ThemeBackend.iconFont
                font.pixelSize: card.rootObj.s(20)
                color: card.starred ? ThemeBackend.primary : ThemeBackend.text
                style: Text.Outline
                styleColor: Qt.rgba(0, 0, 0, 0.45)
            }

            MouseArea {
                id: starMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: card.starClicked()
            }
        }
    }

    RowLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.top: previewBox.bottom
        anchors.leftMargin: card.rootObj.s(10)
        anchors.rightMargin: card.rootObj.s(8)
        spacing: card.rootObj.s(6)

        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: false
            Layout.minimumWidth: card.rootObj.s(24)
            Layout.preferredWidth: Math.ceil(Math.max(titleTextMetrics.advanceWidth, subtitleTextMetrics.advanceWidth)) + 2
            spacing: 0

            TextMetrics {
                id: titleTextMetrics
                font: titleText.font
                text: titleText.text
            }

            TextMetrics {
                id: subtitleTextMetrics
                font: subtitleText.font
                text: subtitleText.text
            }

            Text {
                id: titleText
                text: card.title
                font.family: ThemeBackend.fontFamily
                font.pixelSize: card.rootObj.s(12)
                font.bold: true
                color: ThemeBackend.text
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            Text {
                id: subtitleText
                visible: text !== ""
                text: card.subtitle
                font.family: ThemeBackend.fontFamily
                font.pixelSize: card.rootObj.s(10)
                color: ThemeBackend.subtext0
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
        }

        Row {
            Layout.alignment: Qt.AlignVCenter
            spacing: card.rootObj.s(4)

            Repeater {
                model: card.dotColors
                delegate: Rectangle {
                    required property var modelData
                    width: card.rootObj.s(8)
                    height: card.rootObj.s(8)
                    radius: card.rootObj.s(4)
                    color: modelData
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredWidth: 0
        }

        Row {
            id: actionRow
            Layout.alignment: Qt.AlignVCenter
            spacing: card.rootObj.s(4)
        }
    }
}
