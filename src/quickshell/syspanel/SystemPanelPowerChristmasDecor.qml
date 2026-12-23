import QtQuick
import "../"
import "../reusables"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var panel
    required property real cornerRadius
    required property bool hovered
    required property bool disabled
    required property bool danger
    required property real fillLevel
    required property bool glassActive

    anchors.fill: parent
    enabled: false

    readonly property bool running: panel.visible && visible
    readonly property real u: panel.s(1)

    FestivePillCandy {
        anchors.fill: parent
        visible: decor.fillLevel > 0.001
        vertical: true
        radius: decor.cornerRadius
        u: decor.u
        fillRatio: decor.fillLevel
        marching: decor.running && decor.fillLevel > 0.001 && decor.fillLevel < 0.995
        colorA: decor.danger ? Festive.red : Festive.green
        colorB: Festive.cream
        opacity: decor.glassActive ? 0.34 : 0.42
    }

    FestiveCandyRing {
        id: hoverRing
        anchors.fill: parent
        opacity: (!decor.disabled && (decor.hovered || decor.fillLevel > 0.001)) ? 0.85 : 0.0
        visible: opacity > 0.01
        Behavior on opacity { enabled: decor.panel.visible; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        cornerRadius: decor.cornerRadius
        lineWidth: Math.max(1.1, 1.3 * decor.u)
        dashLength: Math.max(2.4, 3.2 * decor.u)
        stripeColor: decor.danger ? Festive.red : Festive.green
        creamColor: Festive.cream
    }
}
