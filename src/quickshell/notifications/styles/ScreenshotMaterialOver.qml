import QtQuick
import QtQuick.Effects
import "../../"
import "../../reusables"

Item {
    id: decor
    required property var card
    anchors.fill: parent

    readonly property color primary: card.accentColor
    readonly property real iconCx: (I18n.rtl ? width - card.s(10) - card.s(40) : card.s(10)) + card.s(20)
    readonly property real iconCy: card.contentTopPad + card.s(20)
    readonly property real cookieRadius: card.s(22.5)
    readonly property real strokeWidth: card.s(1.8)
    readonly property vector4d cookie: Qt.vector4d(10, 0.055, 1, 1)
    readonly property bool ready: thumbImage.status === Image.Ready

    Item {
        id: thumb
        visible: decor.card.showIcon && opacity > 0
        opacity: decor.ready ? 1 : 0
        scale: decor.ready ? 1 : 0.8
        width: (decor.cookieRadius - decor.strokeWidth) / 0.72 * 2
        height: width
        x: decor.iconCx - width / 2
        y: decor.iconCy - height / 2

        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 380; easing.type: Easing.OutBack } }

        ShaderEffect {
            id: cookieMask
            anchors.fill: parent
            visible: false
            layer.enabled: true
            property vector2d itemSize: Qt.vector2d(width, height)
            property color accentColor: "white"
            property vector4d cfg1: decor.cookie
            property vector4d cfg2: decor.cookie
            property vector4d params: Qt.vector4d(0, 0, 0, 0)
            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/loader_blob.frag.qsb"
        }

        BoundedImage {
            id: thumbImage
            anchors.fill: parent
            source: decor.card.imageSource
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            visible: false
        }

        MultiEffect {
            anchors.fill: parent
            source: thumbImage
            maskEnabled: true
            maskSource: cookieMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
    }

    Rectangle {
        id: badge
        visible: thumb.visible
        opacity: thumb.opacity
        width: decor.card.s(16)
        height: width
        radius: width / 2
        x: decor.iconCx + (I18n.rtl ? -1 : 1) * decor.card.s(14) - width / 2
        y: decor.iconCy + decor.card.s(14) - height / 2
        color: decor.primary
        border.width: decor.card.s(1.5)
        border.color: decor.card.cardSurface

        Text {
            anchors.centerIn: parent
            text: "󰄀"
            font.family: ThemeBackend.iconFont
            font.pixelSize: decor.card.s(9)
            color: ThemeBackend.crust
        }
    }
}
