pragma ComponentBehavior: Bound
import QtQuick
import "../../../"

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
    property real pulse: 1

    SequentialAnimation on pulse {
        running: glowRoot.running && glowRoot.activeGlow && glowRoot.visible
        loops: Animation.Infinite
        NumberAnimation { to: 0.55; duration: 1500; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.0; duration: 1500; easing.type: Easing.InOutSine }
    }

    Canvas {
        id: radialGlow
        anchors.centerIn: parent
        width: glowRoot.width + glowRoot.spreadX * glowRoot.u
        height: glowRoot.height + glowRoot.spreadY * glowRoot.u
        opacity: glowRoot.activeGlow ? (0.55 + 0.45 * glowRoot.pulse) : glowRoot.baseOpacity
        property color tint: glowRoot.glowColor
        onTintChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            ctx.save();
            ctx.translate(w / 2, h / 2);
            ctx.scale(w / h, 1);
            let g = ctx.createRadialGradient(0, 0, 0, 0, 0, h / 2);
            g.addColorStop(0, Qt.rgba(tint.r, tint.g, tint.b, 0.38));
            g.addColorStop(0.45, Qt.rgba(tint.r, tint.g, tint.b, 0.16));
            g.addColorStop(1, Qt.rgba(tint.r, tint.g, tint.b, 0));
            ctx.fillStyle = g;
            ctx.beginPath();
            ctx.arc(0, 0, h / 2, 0, Math.PI * 2);
            ctx.fill();
            ctx.restore();
        }
    }
}
