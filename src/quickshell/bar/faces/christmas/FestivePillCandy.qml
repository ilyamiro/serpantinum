import QtQuick
import "../../../"

Canvas {
    id: candy

    property real u: 1
    property real radius: 8
    property real fillRatio: 0
    property bool vertical: false
    property bool marching: false
    property color colorA: Festive.red
    property color colorB: Qt.darker(Festive.cream, 1.12)
    property real phase: 0
    readonly property real period: u * 6.5

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onFillRatioChanged: requestPaint()
    onVerticalChanged: requestPaint()
    onColorAChanged: requestPaint()
    onColorBChanged: requestPaint()
    onUChanged: requestPaint()
    onRadiusChanged: requestPaint()
    onPhaseChanged: if (marching) requestPaint()
    onVisibleChanged: if (visible) requestPaint()

    Timer {
        running: candy.marching && candy.visible
        interval: 100
        repeat: true
        onTriggered: candy.phase = (candy.phase + candy.u * 0.8) % candy.period
    }

    onPaint: {
        let ctx = getContext("2d");
        ctx.reset();
        let w = width, h = height;
        if (w <= 0 || h <= 0 || fillRatio <= 0.001) return;
        let p = period;
        let r = Math.min(radius, w / 2, h / 2);
        ctx.beginPath();
        ctx.roundedRect(0, 0, w, h, r, r);
        ctx.clip();
        let fx = vertical ? 0 : 0, fy = vertical ? h * (1 - fillRatio) : 0;
        let fw = vertical ? w : w * fillRatio, fh = vertical ? h * fillRatio : h;
        ctx.beginPath();
        ctx.rect(fx, fy, fw, fh);
        ctx.clip();
        ctx.fillStyle = colorB;
        ctx.fillRect(fx, fy, fw, fh);
        ctx.fillStyle = colorA;
        let lean = vertical ? w : h;
        let start = -lean - p - phase;
        let end = (vertical ? h : w) + lean + p;
        let ref = vertical ? fy : fx;
        for (let k = Math.floor((start) / p) * p; k < end + p; k += p) {
            ctx.beginPath();
            if (vertical) {
                let y0 = k + phase;
                ctx.moveTo(0, y0);
                ctx.lineTo(w, y0 - w);
                ctx.lineTo(w, y0 - w + p * 0.42);
                ctx.lineTo(0, y0 + p * 0.42);
            } else {
                let x0 = k + phase;
                ctx.moveTo(x0, h);
                ctx.lineTo(x0 + h, 0);
                ctx.lineTo(x0 + h + p * 0.42, 0);
                ctx.lineTo(x0 + p * 0.42, h);
            }
            ctx.closePath();
            ctx.fill();
        }
        let g = vertical ? ctx.createLinearGradient(0, 0, w, 0) : ctx.createLinearGradient(0, 0, 0, h);
        g.addColorStop(0, Qt.rgba(1, 1, 1, 0.3));
        g.addColorStop(0.5, Qt.rgba(1, 1, 1, 0.04));
        g.addColorStop(1, Qt.rgba(0, 0, 0, 0.14));
        ctx.fillStyle = g;
        ctx.fillRect(fx, fy, fw, fh);
        if (fillRatio < 0.995) {
            ctx.fillStyle = Qt.rgba(0, 0, 0, 0.2);
            if (vertical) ctx.fillRect(0, fy, w, Math.max(1, u * 0.8));
            else ctx.fillRect(fx + fw - Math.max(1, u * 0.8), 0, Math.max(1, u * 0.8), h);
        }
    }
}
