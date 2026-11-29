import QtQuick
import "../../../"

Item {
    id: bulb
    property real u: 1
    property color bulbColor: "red"
    property int period: 1200
    property bool running: false
    property real glow: 1.0
    width: 5 * u
    height: 8 * u

    SequentialAnimation on glow {
        running: bulb.running
        loops: Animation.Infinite
        NumberAnimation { to: 0.25; duration: bulb.period; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.0; duration: bulb.period; easing.type: Easing.InOutSine }
    }

    Rectangle {
        anchors.centerIn: bulbGlass
        width: bulb.width * 4.2
        height: width
        radius: width / 2
        color: Qt.rgba(bulb.bulbColor.r, bulb.bulbColor.g, bulb.bulbColor.b, 0.12)
        opacity: bulb.glow
    }

    Rectangle {
        anchors.centerIn: bulbGlass
        width: bulb.width * 2.4
        height: width
        radius: width / 2
        color: Qt.rgba(bulb.bulbColor.r, bulb.bulbColor.g, bulb.bulbColor.b, 0.3)
        opacity: bulb.glow
    }

    Rectangle {
        id: bulbGlass
        y: 2 * bulb.u
        width: bulb.width
        height: bulb.height - 2 * bulb.u
        radius: width / 2
        color: Qt.lighter(bulb.bulbColor, 0.7)

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Qt.lighter(bulb.bulbColor, 1.2)
            opacity: bulb.glow
        }

        Rectangle {
            x: parent.width * 0.22
            y: parent.height * 0.18
            width: parent.width * 0.3
            height: parent.height * 0.32
            radius: width / 2
            color: "white"
            opacity: 0.35 + 0.4 * bulb.glow
        }
    }

    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        width: bulb.width * 0.72
        height: 2.6 * bulb.u
        radius: 0.8 * bulb.u
        color: "#8a7346"
        border.width: Math.max(0.5, 0.4 * bulb.u)
        border.color: "#5c4a28"
    }
}
