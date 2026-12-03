pragma ComponentBehavior: Bound
import QtQuick
import "../../../"

Item {
    id: decor
    anchors.fill: parent
    enabled: false

    property real cy: 7
    property real progressX: 5
    property real handleSize: 10
    property bool dragging: false
    readonly property real su: handleSize > 0 ? handleSize / 17 : 0.6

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
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let cx = w / 2;
            let u = decor.su;

            ctx.beginPath();
            ctx.arc(cx, 2.6 * u, 1.8 * u, 0, Math.PI * 2);
            ctx.lineWidth = Math.max(0.7, 0.9 * u);
            ctx.strokeStyle = Qt.darker(gold, 1.2);
            ctx.stroke();

            let cw = 6.8 * u;
            let ch = 3.2 * u;
            let cyTop = 4.1 * u;
            let g = ctx.createLinearGradient(0, cyTop, 0, cyTop + ch);
            g.addColorStop(0, Qt.lighter(gold, 1.25));
            g.addColorStop(1, Qt.darker(gold, 1.35));
            ctx.beginPath();
            ctx.roundedRect(cx - cw / 2, cyTop, cw, ch, 1.1 * u, 1.1 * u);
            ctx.fillStyle = g;
            ctx.fill();
            ctx.lineWidth = Math.max(0.45, 0.45 * u);
            ctx.strokeStyle = Qt.darker(gold, 1.7);
            ctx.stroke();
        }
    }
}
