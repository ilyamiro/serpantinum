import QtQuick
import "../"
import "../reusables"

Item {
    id: glowRoot
    required property var panel
    property color tint: Festive.green
    property bool active: true
    property real u: 1
    property real spreadX: 34
    property real spreadY: 22

    anchors.centerIn: parent
    width: (parent ? parent.width : 0) + spreadX * u
    height: (parent ? parent.height : 0) + spreadY * u
    enabled: false

    readonly property bool running: panel.visible && visible

    property real pulse: 1
    SequentialAnimation on pulse {
        running: glowRoot.active && glowRoot.running
        loops: Animation.Infinite
        NumberAnimation { to: 0.55; duration: 1600; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: 1600; easing.type: Easing.InOutSine }
    }

    FestiveGlow {
        id: glowCanvas
        anchors.fill: parent
        opacity: glowRoot.active ? (0.52 + 0.48 * glowRoot.pulse) : 0.52
        tint: glowRoot.tint
        peakAlpha: 0.42
        midAlpha: 0.2
    }
}
