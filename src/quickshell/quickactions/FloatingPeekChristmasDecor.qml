import QtQuick
import "../"
import "../reusables"

Item {
    id: decor
    property real u: 1
    property bool horizontal: false
    property bool running: false
    property real handleWidth: 3.5
    property real handleHeight: 20
    property real handleRadius: 2
    anchors.fill: parent
    enabled: false

    property real twinkle: 1.0
    SequentialAnimation on twinkle {
        running: decor.running && decor.visible
        loops: Animation.Infinite
        NumberAnimation { to: 0.3; duration: 1100; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.0; duration: 1100; easing.type: Easing.InOutSine }
    }

    FestiveGlow {
        id: handleGlow
        anchors.centerIn: parent
        width: decor.handleWidth + 10 * decor.u
        height: decor.handleHeight + 10 * decor.u
        opacity: 0.55 + 0.45 * decor.twinkle
        tint: Festive.gold
        peakAlpha: 0.38
        midAlpha: 0.14
        midStop: 0.5
    }

    FestiveCandyFrame {
        id: candyHandle
        anchors.centerIn: parent
        width: decor.handleWidth
        height: decor.handleHeight
        radius: decor.handleRadius
        step: Math.max(4, Math.min(width, height) * 1.9)
        phase: -width
        stripeColor: Festive.red
        creamColor: Festive.cream
    }

    Rectangle {
        readonly property real dotSize: Math.max(2, 2.4 * decor.u)
        width: dotSize
        height: dotSize
        radius: dotSize / 2
        x: decor.horizontal ? decor.width * 0.18 - width / 2 : (decor.width - width) / 2
        y: decor.horizontal ? (decor.height - height) / 2 : decor.height * 0.18 - height / 2
        color: Festive.gold
        opacity: 0.45 + 0.55 * decor.twinkle
    }

    Rectangle {
        readonly property real dotSize: Math.max(2, 2.4 * decor.u)
        width: dotSize
        height: dotSize
        radius: dotSize / 2
        x: decor.horizontal ? decor.width * 0.82 - width / 2 : (decor.width - width) / 2
        y: decor.horizontal ? (decor.height - height) / 2 : decor.height * 0.82 - height / 2
        color: Festive.green
        opacity: 0.45 + 0.55 * (1.3 - decor.twinkle)
    }
}
