pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../../../bar/faces/christmas"

Item {
    id: decor
    anchors.fill: parent
    enabled: false

    property bool running: false

    readonly property real size: Math.min(width, height)
    readonly property real u: Math.max(0.42, size / 140)
    readonly property real cx: width / 2
    readonly property real cy: height / 2

    Repeater {
        model: decor.size >= 64 ? 12 : 0
        delegate: Item {
            id: lobeLight
            required property int index

            readonly property var palette: [Festive.red, Festive.gold, Festive.green, Festive.blue]
            readonly property color lightColor: palette[index % palette.length]
            readonly property real angle: (index / 12) * Math.PI * 2
            readonly property real r: decor.size * 0.43
            readonly property real dotSize: Math.max(2.2, 2.8 * decor.u)
            property real glow: 1.0

            width: dotSize * 2.8
            height: width
            x: decor.cx + r * Math.sin(angle) - width / 2
            y: decor.cy - r * Math.cos(angle) - height / 2

            SequentialAnimation on glow {
                running: decor.running && decor.visible
                loops: Animation.Infinite
                PauseAnimation { duration: (lobeLight.index * 310) % 1300 }
                NumberAnimation { to: 0.28; duration: 850 + (lobeLight.index % 4) * 140; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 850 + (lobeLight.index % 4) * 140; easing.type: Easing.InOutSine }
            }

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: width
                radius: width / 2
                color: Qt.rgba(lobeLight.lightColor.r, lobeLight.lightColor.g, lobeLight.lightColor.b, 0.24 * lobeLight.glow)
            }

            Rectangle {
                anchors.centerIn: parent
                width: lobeLight.dotSize
                height: width
                radius: width / 2
                color: Qt.lighter(lobeLight.lightColor, 0.8 + 0.42 * lobeLight.glow)
            }
        }
    }

    FestiveHolly {
        visible: decor.size >= 92
        u: Math.max(0.36, decor.size / 175)
        mirrored: I18n.rtl
        leafColor: Festive.green
        berryColor: Festive.red
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.min(decor.height - height - 2 * decor.u, decor.cy + decor.size * 0.33 - height / 2)
    }

    Item {
        anchors.centerIn: parent
        width: Math.max(7, decor.size * 0.068)
        height: width

        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 1.55
            height: width
            radius: width / 2
            color: Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.24)
        }

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Festive.gold
            border.width: Math.max(0.8, 0.8 * decor.u)
            border.color: Qt.darker(Festive.gold, 1.55)
        }

        Rectangle {
            x: parent.width * 0.24
            y: parent.height * 0.22
            width: parent.width * 0.3
            height: width
            radius: width / 2
            color: Festive.snow
            opacity: 0.85
        }
    }
}
