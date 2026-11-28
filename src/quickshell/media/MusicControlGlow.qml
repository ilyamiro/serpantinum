import QtQuick
import "../"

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

    Canvas {
        id: glowCanvas
        anchors.fill: parent
        opacity: glow.activeState ? 0.55 + 0.45 * glow.pulse : 0.65
        property color tint: glow.tint
        property real peak: glow.peakAlpha
        onTintChanged: requestPaint()
        onPeakChanged: requestPaint()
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
            g.addColorStop(0, Qt.rgba(tint.r, tint.g, tint.b, peak));
            g.addColorStop(0.45, Qt.rgba(tint.r, tint.g, tint.b, peak * 0.48));
            g.addColorStop(1, Qt.rgba(tint.r, tint.g, tint.b, 0));
            ctx.fillStyle = g;
            ctx.beginPath();
            ctx.arc(0, 0, h / 2, 0, Math.PI * 2);
            ctx.fill();
            ctx.restore();
        }
    }
}
