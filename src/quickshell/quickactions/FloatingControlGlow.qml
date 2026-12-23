import QtQuick
import "../"
import "../reusables"

Item {
    id: glowRoot
    property real targetWidth: 0
    property real targetHeight: 0
    property real padX: 28
    property real padY: 22
    property color tintColor: Festive.gold
    property bool active: true
    property bool running: false
    property real activeOpacityMin: 0.55
    property real activeOpacityMax: 1.0
    property real inactiveOpacity: 0.45
    property real peakAlpha: 0.36
    property real midAlpha: 0.16

    width: targetWidth + padX
    height: targetHeight + padY
    enabled: false

    FestiveTimeline {
        id: pulseTimeline
        running: glowRoot.running && glowRoot.active && glowRoot.visible
    }

    FestiveGlow {
        id: glowCanvas
        anchors.fill: parent
        opacity: glowRoot.active
            ? (pulseTimeline.running ? 1.0 : glowRoot.activeOpacityMax)
            : glowRoot.inactiveOpacity
        tint: glowRoot.tintColor
        peakAlpha: glowRoot.peakAlpha
        midAlpha: glowRoot.midAlpha

        property real pulseOn: pulseTimeline.running ? 1 : 0
        property real pulseTime: pulseTimeline.elapsed
        property real pulsePeriod: 1.65
        property real pulseLow: 0.55
        property real pulseMin: glowRoot.activeOpacityMin
        property real pulseMax: glowRoot.activeOpacityMax
    }
}
