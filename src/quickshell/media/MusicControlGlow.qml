import QtQuick
import "../"
import "../reusables"

Item {
    id: glow
    property color tint: Festive.green
    property bool activeState: false
    property bool running: false
    property real peakAlpha: 0.42
    enabled: false

    property real pulse: 1.0
    SequentialAnimation on pulse {
        running: glow.running && glow.activeState && glow.visible
        loops: Animation.Infinite
        NumberAnimation { to: 0.55; duration: 1600; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.0; duration: 1600; easing.type: Easing.InOutSine }
    }

    FestiveGlow {
        id: glowCanvas
        anchors.fill: parent
        opacity: glow.activeState ? 0.55 + 0.45 * glow.pulse : 0.65
        tint: glow.tint
        peakAlpha: glow.peakAlpha
        midAlpha: glow.peakAlpha * 0.48
    }
}
