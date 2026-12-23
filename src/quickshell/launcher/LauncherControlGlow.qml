import QtQuick
import "../"
import "../reusables"

Item {
    id: glowRoot
    property real targetWidth: 0
    property real targetHeight: 0
    property real padX: 30
    property real padY: 22
    property color tintColor: Festive.gold
    property bool active: true
    property bool running: false
    property real activeOpacityMin: 0.55
    property real activeOpacityMax: 1.0
    property real inactiveOpacity: 0.55
    property real peakAlpha: 0.34
    property real midAlpha: 0.15

    width: targetWidth + padX
    height: targetHeight + padY
    enabled: false

    property real pulse: 1.0
    SequentialAnimation on pulse {
        running: glowRoot.running && glowRoot.active && glowRoot.visible
        loops: Animation.Infinite
        NumberAnimation { to: 0.55; duration: 1650; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.0; duration: 1650; easing.type: Easing.InOutSine }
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
