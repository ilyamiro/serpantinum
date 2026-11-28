import QtQuick
import "../"

Item {
    id: decor
    property real pad: 8.5
    property real cy: 38
    property real progressX: 8.5
    property real handleSize: 17
    property bool dragging: false
    readonly property real su: handleSize > 0 ? handleSize / 17 : 1
    readonly property real barH: Math.max(3, 4.4 * su)
    readonly property real fillW: Math.max(0, progressX - pad)
    enabled: false

    Item {
        id: candyClip
        x: decor.pad
        y: decor.cy - decor.barH / 2
        width: decor.fillW
        height: decor.barH
        visible: width > 1
        clip: true

        Canvas {
            id: candyTrack
            width: Math.max(1, decor.width - decor.pad * 2)
            height: parent.height
            property color stripe: Festive.red
            property color cream: Festive.cream
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onStripeChanged: requestPaint()
            onCreamChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let w = width, h = height;
                if (w <= 0 || h <= 0) return;
                let r = h / 2;
                ctx.save();
                ctx.beginPath();
                ctx.roundedRect(0, 0, w, h, r, r);
                ctx.clip();
                ctx.fillStyle = cream;
                ctx.fillRect(0, 0, w, h);
                ctx.fillStyle = stripe;
                let step = Math.max(6, h * 2.4);
                for (let x = -h; x < w + step; x += step) {
                    ctx.beginPath();
                    ctx.moveTo(x, h);
                    ctx.lineTo(x + step * 0.5, h);
                    ctx.lineTo(x + step * 0.5 + h, 0);
                    ctx.lineTo(x + h, 0);
                    ctx.closePath();
                    ctx.fill();
                }
                ctx.restore();
            }
        }
    }

    Canvas {
        id: handleCap
        readonly property real capW: 8.5 * decor.su
        readonly property real capH: 6.5 * decor.su
        readonly property real hScale: decor.dragging ? 1.25 : 1.0
        width: capW + 2 * decor.su
        height: capH + 2 * decor.su
        x: Math.max(0, Math.min(decor.width - decor.handleSize, decor.progressX - decor.handleSize / 2)) + (decor.handleSize - width) / 2
        y: decor.cy - (decor.handleSize * hScale) / 2 - height + 2.2 * decor.su
        property color gold: Festive.gold
        property real u: decor.su
        onUChanged: requestPaint()
        onGoldChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let cx = w / 2;
            let u = decor.su;

            ctx.beginPath();
            ctx.arc(cx, 2.6 * u, 1.8 * u, 0, Math.PI * 2);
            ctx.lineWidth = Math.max(0.8, 0.9 * u);
            ctx.strokeStyle = Qt.darker(gold, 1.2);
            ctx.stroke();

            let cw = 6.8 * u;
            let ch = 3.2 * u;
            let cy = 4.1 * u;
            let g = ctx.createLinearGradient(0, cy, 0, cy + ch);
            g.addColorStop(0, Qt.lighter(gold, 1.25));
            g.addColorStop(1, Qt.darker(gold, 1.35));
            ctx.beginPath();
            ctx.roundedRect(cx - cw / 2, cy, cw, ch, 1.1 * u, 1.1 * u);
            ctx.fillStyle = g;
            ctx.fill();
            ctx.lineWidth = Math.max(0.5, 0.45 * u);
            ctx.strokeStyle = Qt.darker(gold, 1.7);
            ctx.stroke();
        }
    }
}
