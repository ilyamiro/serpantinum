import QtQuick
import "../../../"

Canvas {
    id: holly
    property real u: 1
    property bool mirrored: false
    property color leafColor: "green"
    property color berryColor: "red"
    width: 26 * u
    height: 20 * u
    onUChanged: requestPaint()
    onLeafColorChanged: requestPaint()
    onBerryColorChanged: requestPaint()
    onPaint: {
        let ctx = getContext("2d");
        ctx.reset();
        if (holly.mirrored) {
            ctx.translate(width, 0);
            ctx.scale(-1, 1);
        }
        ctx.scale(u, u);
        function leaf(cx, cy, len, wid, ang) {
            ctx.save();
            ctx.translate(cx, cy);
            ctx.rotate(ang);
            function hw(t) { return wid * Math.sin(Math.PI * t); }
            let n = 4;
            ctx.beginPath();
            ctx.moveTo(0, 0);
            for (let i = 1; i <= n; i++) {
                let t = i / n, tm = t - 0.5 / n;
                ctx.quadraticCurveTo(len * tm, -hw(tm) * 0.5, len * t, i === n ? 0 : -hw(t) * 1.2 - 0.4);
            }
            for (let i = n - 1; i >= 0; i--) {
                let t = i / n, tm = t + 0.5 / n;
                ctx.quadraticCurveTo(len * tm, hw(tm) * 0.5, len * t, i === 0 ? 0 : hw(t) * 1.2 + 0.4);
            }
            ctx.closePath();
            let g = ctx.createLinearGradient(0, -wid, 0, wid);
            g.addColorStop(0, Qt.lighter(holly.leafColor, 1.25));
            g.addColorStop(1, Qt.darker(holly.leafColor, 1.5));
            ctx.fillStyle = g;
            ctx.fill();
            ctx.lineWidth = 0.6;
            ctx.strokeStyle = Qt.darker(holly.leafColor, 2.2);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(1, 0);
            ctx.lineTo(len - 1.5, 0);
            ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.35);
            ctx.lineWidth = 0.7;
            ctx.stroke();
            ctx.restore();
        }
        leaf(9, 9, 15, 4.2, -0.15);
        leaf(9, 10, 13, 3.8, 0.85);
        let berries = [[8.5, 8.5], [11.6, 10.2], [7.6, 12.0]];
        for (let i = 0; i < berries.length; i++) {
            let bx = berries[i][0], by = berries[i][1];
            let rg = ctx.createRadialGradient(bx - 0.8, by - 0.8, 0.3, bx, by, 2.7);
            rg.addColorStop(0, Qt.lighter(holly.berryColor, 1.5));
            rg.addColorStop(1, Qt.darker(holly.berryColor, 1.45));
            ctx.beginPath();
            ctx.arc(bx, by, 2.5, 0, Math.PI * 2);
            ctx.fillStyle = rg;
            ctx.fill();
            ctx.beginPath();
            ctx.arc(bx - 0.8, by - 0.9, 0.6, 0, Math.PI * 2);
            ctx.fillStyle = Qt.rgba(1, 1, 1, 0.85);
            ctx.fill();
        }
    }
}
