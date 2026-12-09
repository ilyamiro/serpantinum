pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../../../reusables"

Item {
    id: glowRoot
    anchors.fill: parent
    enabled: false

    property color glowColor: Festive.green
    property bool activeGlow: false
    property bool running: false
    property real baseOpacity: 0.55
    property real spreadX: 22
    property real spreadY: 18

    readonly property real u: Math.max(0.45, Math.min(width, height) / 24)
    FestiveTimeline {
        id: pulseTimeline
        running: glowRoot.running && glowRoot.activeGlow && glowRoot.visible
    }

    FestiveGlow {
        id: radialGlow
        anchors.centerIn: parent
        width: glowRoot.width + glowRoot.spreadX * glowRoot.u
        height: glowRoot.height + glowRoot.spreadY * glowRoot.u
        opacity: glowRoot.activeGlow ? 1.0 : glowRoot.baseOpacity
        tint: glowRoot.glowColor
        peakAlpha: 0.38
        midAlpha: 0.16
        pulseOn: glowRoot.activeGlow ? 1 : 0
        pulseTime: pulseTimeline.elapsed
        pulsePeriod: 1.5
        pulseLow: 0.55
        pulseMin: 0.55
        pulseMax: 1.0
    }
}
