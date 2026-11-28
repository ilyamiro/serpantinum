import QtQuick
import "../"

Item {
    id: decor
    required property var panel
    required property real cornerRadius

    anchors.fill: parent
    enabled: false

    readonly property real u: height > 0 ? height / 48 : 1

    Canvas {
        id: snowCap
        x: decor.cornerRadius * 0.4
        y: -2.8 * decor.u
        width: Math.max(0, decor.width - decor.cornerRadius * 0.8)
        height: 7.4 * decor.u
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onSnowChanged: requestPaint()
        onShadeChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 4 || h <= 0) return;
            let r = Festive.rng(97);
            let g = ctx.createLinearGradient(0, 0, 0, h);
            g.addColorStop(0, snow);
            g.addColorStop(1, shade);
            let segs = Math.max(5, Math.min(12, Math.round(w / (26 * decor.u))));
            ctx.beginPath();
            ctx.moveTo(0, h * 0.54);
            ctx.quadraticCurveTo(w * 0.04, h * 0.12, w / segs, h * 0.22);
            for (let i = 2; i <= segs; i++) {
                let x = w * (i / segs);
                let prev = w * ((i - 1) / segs);
                ctx.quadraticCurveTo((prev + x) / 2, -h * 0.04 + r() * h * 0.2, x, i === segs ? h * 0.54 : h * (0.16 + r() * 0.15));
            }
            ctx.quadraticCurveTo(w * 0.85, h * 0.62, w * 0.72, h * 0.5);
            ctx.quadraticCurveTo(w * 0.7, h * 0.94, w * 0.68, h * 0.5);
            ctx.quadraticCurveTo(w * 0.44, h * 0.6, w * 0.3, h * 0.52);
            ctx.quadraticCurveTo(w * 0.28, h * 0.86, w * 0.26, h * 0.5);
            ctx.quadraticCurveTo(w * 0.12, h * 0.62, 0, h * 0.54);
            ctx.closePath();
            ctx.fillStyle = g;
            ctx.fill();
            let edgeCol = Qt.darker(shade, 1.3);
            ctx.strokeStyle = Qt.rgba(edgeCol.r, edgeCol.g, edgeCol.b, 0.48);
            ctx.lineWidth = Math.max(0.6, 0.6 * decor.u);
            ctx.stroke();
        }
    }

    Canvas {
        id: holly
        readonly property real hu: decor.u * 1.15
        x: I18n.rtl ? decor.width - width - 2 * hu : 2 * hu
        y: -1.8 * hu
        width: 14 * hu
        height: 11 * hu
        property color leaf: Festive.green
        property color berry: Festive.red
        property bool mirrored: I18n.rtl
        onHuChanged: requestPaint()
        onLeafChanged: requestPaint()
        onBerryChanged: requestPaint()
        onMirroredChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (mirrored) {
                ctx.translate(width, 0);
                ctx.scale(-1, 1);
            }
            ctx.scale(hu, hu);
            function lf(cx, cy, ang) {
                ctx.save();
                ctx.translate(cx, cy);
                ctx.rotate(ang);
                ctx.beginPath();
                ctx.moveTo(0, 0);
                ctx.quadraticCurveTo(2, -2.2, 4, -1.4);
                ctx.quadraticCurveTo(5, -2.6, 7, -1.2);
                ctx.quadraticCurveTo(6, 0, 7, 1.2);
                ctx.quadraticCurveTo(5, 2.6, 4, 1.4);
                ctx.quadraticCurveTo(2, 2.2, 0, 0);
                let g = ctx.createLinearGradient(0, -2, 0, 2);
                g.addColorStop(0, Qt.lighter(leaf, 1.3));
                g.addColorStop(1, Qt.darker(leaf, 1.5));
                ctx.fillStyle = g;
                ctx.fill();
                ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.3);
                ctx.lineWidth = 0.35;
                ctx.beginPath();
                ctx.moveTo(0.6, 0);
                ctx.lineTo(6.2, 0);
                ctx.stroke();
                ctx.restore();
            }
            lf(5.5, 5.5, Math.PI + 0.35);
            lf(5.5, 5.5, -0.25);
            let bs = [[5, 5], [6.8, 6], [5.6, 7.2]];
            for (let i = 0; i < bs.length; i++) {
                let rg = ctx.createRadialGradient(bs[i][0] - 0.4, bs[i][1] - 0.4, 0.1, bs[i][0], bs[i][1], 1.3);
                rg.addColorStop(0, Qt.lighter(berry, 1.5));
                rg.addColorStop(1, Qt.darker(berry, 1.4));
                ctx.fillStyle = rg;
                ctx.beginPath();
                ctx.arc(bs[i][0], bs[i][1], 1.2, 0, Math.PI * 2);
                ctx.fill();
            }
        }
    }
}
