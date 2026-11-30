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
    readonly property real pulse: 0.775 + 0.225 * Math.cos(Math.PI * pulseTimeline.elapsed / 1.5)

    FestiveGlow {
        id: radialGlow
        anchors.centerIn: parent
        width: glowRoot.width + glowRoot.spreadX * glowRoot.u
        height: glowRoot.height + glowRoot.spreadY * glowRoot.u
        opacity: glowRoot.activeGlow ? (0.55 + 0.45 * glowRoot.pulse) : glowRoot.baseOpacity
        tint: glowRoot.glowColor
        peakAlpha: 0.38
        midAlpha: 0.16
    }
}
