import QtQuick
import "../"
import "../reusables"

Item {
    id: glowRoot
    property real targetWidth: parent ? parent.width : 0
    property real targetHeight: parent ? parent.height : 0
    property real padX: 28
    property real padY: 22
    property color tintColor: Festive.green
    property bool active: true
    property bool running: false
    property real activeOpacityMin: 0.55
    property real activeOpacityMax: 1.0
    property real inactiveOpacity: 0.6
    property real peakAlpha: 0.36
    property real midAlpha: 0.16

    anchors.centerIn: parent
    width: targetWidth + padX
    height: targetHeight + padY
    enabled: false

    property real pulse: 1.0
    SequentialAnimation on pulse {
        running: glowRoot.running && glowRoot.active && glowRoot.visible
        loops: Animation.Infinite
        NumberAnimation { to: 0.55; duration: 1600; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.0; duration: 1600; easing.type: Easing.InOutSine }
    }

    FestiveGlow {
        id: glowCanvas
        anchors.fill: parent
        opacity: glowRoot.active
            ? glowRoot.activeOpacityMin + (glowRoot.activeOpacityMax - glowRoot.activeOpacityMin) * glowRoot.pulse
            : glowRoot.inactiveOpacity
        tint: glowRoot.tintColor
        peakAlpha: glowRoot.peakAlpha
        midAlpha: glowRoot.midAlpha
    }
}
