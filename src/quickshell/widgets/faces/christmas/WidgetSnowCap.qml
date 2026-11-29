pragma ComponentBehavior: Bound
import QtQuick
import "../../../"

Item {
    id: capRoot
    anchors.fill: parent
    enabled: false

    property real u: 1
    property real radius: ThemeBackend.borderRadius
    property int seed: 101
    property bool showIcicles: true
    property real thickness: 1.0
    property real snowAlpha: 0.78
    property bool showBottomDrift: false
    property real driftScale: 1.0

    Canvas {
        id: snowCanvas
        anchors.fill: parent
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        property real rad: capRoot.radius
        property real unit: capRoot.u
        property real thick: capRoot.thickness
        property real alphaVal: capRoot.snowAlpha
        property bool icicles: capRoot.showIcicles
        property bool drift: capRoot.showBottomDrift
        property real dScale: capRoot.driftScale
        property int sVal: capRoot.seed

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onSnowChanged: requestPaint()
        onShadeChanged: requestPaint()
        onRadChanged: requestPaint()
        onUnitChanged: requestPaint()
        onThickChanged: requestPaint()
        onAlphaValChanged: requestPaint()
        onIciclesChanged: requestPaint()
        onDriftChanged: requestPaint()
        onDScaleChanged: requestPaint()
        onSValChanged: requestPaint()

        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 2 || h <= 2) return;
            let u = Math.max(0.45, unit);
            let r = Math.max(0, Math.min(rad, Math.min(w, h) / 2));

            ctx.save();
            ctx.beginPath();
            ctx.roundedRect(0, 0, w, h, r, r);
            ctx.clip();

            let rnd = Festive.rng(sVal);
            let base = 2.0 * u * thick;
            let amp = 0.95 * u * thick;
            let step = Math.max(6, 12 * u);
            let edge = [];
            let px = w;
            edge.push([w, base]);
            while (px > 0) {
                px = Math.max(0, px - step * (0.7 + rnd() * 0.8));
                edge.push([px, base + (rnd() - 0.3) * amp]);
            }

            let g = ctx.createLinearGradient(0, 0, 0, base + amp);
            g.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, alphaVal));
            g.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, alphaVal * 0.78));
            ctx.beginPath();
            ctx.moveTo(0, 0);
            ctx.lineTo(w, 0);
            ctx.lineTo(edge[0][0], edge[0][1]);
            for (let i = 1; i < edge.length; i++) {
                let a = edge[i - 1], b = edge[i];
                ctx.quadraticCurveTo((a[0] + b[0]) / 2, Math.max(a[1], b[1]) + amp * 0.75, b[0], b[1]);
            }
            ctx.closePath();
            ctx.fillStyle = g;
            ctx.fill();

            let strokeCol = Qt.darker(shade, 1.3);
            ctx.beginPath();
            ctx.moveTo(edge[0][0], edge[0][1]);
            for (let i = 1; i < edge.length; i++) {
                let a = edge[i - 1], b = edge[i];
                ctx.quadraticCurveTo((a[0] + b[0]) / 2, Math.max(a[1], b[1]) + amp * 0.75, b[0], b[1]);
            }
            ctx.lineWidth = Math.max(0.5, 0.45 * u);
            ctx.strokeStyle = Qt.rgba(strokeCol.r, strokeCol.g, strokeCol.b, 0.3);
            ctx.stroke();

            if (icicles && w >= 60 * u && h >= 44 * u) {
                let count = Math.min(8, Math.floor(w / (44 * u)));
                let margin = Math.max(r * 0.65, 14 * u);
                let span = Math.max(1, w - margin * 2);
                for (let i = 0; i < count; i++) {
                    let ix = margin + rnd() * span;
                    let iw = (0.7 + rnd() * 0.55) * u * thick;
                    let il = (1.8 + rnd() * 2.8) * u * thick;
                    let top = base + 0.25 * u;
                    let ig = ctx.createLinearGradient(0, top, 0, top + il);
                    ig.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, alphaVal));
                    ig.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.14));
                    ctx.beginPath();
                    ctx.moveTo(ix - iw, top);
                    ctx.quadraticCurveTo(ix - iw * 0.3, top + il * 0.6, ix + iw * 0.12, top + il);
                    ctx.quadraticCurveTo(ix + iw * 0.35, top + il * 0.5, ix + iw, top);
                    ctx.closePath();
                    ctx.fillStyle = ig;
                    ctx.fill();
                }
            }

            if (drift && h >= 56 * u) {
                function drawDrift(seedOffset, baseH, dAmp, fill, outline) {
                    let dr = Festive.rng(sVal + seedOffset);
                    let dStep = Math.max(14, 36 * u);
                    let top = h - baseH;
                    let pts = [];
                    let dx = 0, dy = top + (dr() - 0.5) * dAmp;
                    pts.push([dx, dy]);
                    while (dx < w) {
                        let nx = Math.min(w, dx + dStep * (0.7 + dr() * 0.7));
                        let ny = top + (dr() - 0.5) * dAmp;
                        pts.push([nx, ny, (dx + nx) / 2, Math.min(dy, ny) - dAmp * (0.35 + dr() * 0.5)]);
                        dx = nx;
                        dy = ny;
                    }
                    ctx.beginPath();
                    ctx.moveTo(0, h);
                    ctx.lineTo(pts[0][0], pts[0][1]);
                    for (let i = 1; i < pts.length; i++) {
                        ctx.quadraticCurveTo(pts[i][2], pts[i][3], pts[i][0], pts[i][1]);
                    }
                    ctx.lineTo(w, h);
                    ctx.closePath();
                    ctx.fillStyle = fill;
                    ctx.fill();
                    if (outline) {
                        let ec = Qt.darker(shade, 1.3);
                        ctx.beginPath();
                        ctx.moveTo(pts[0][0], pts[0][1]);
                        for (let i = 1; i < pts.length; i++) {
                            ctx.quadraticCurveTo(pts[i][2], pts[i][3], pts[i][0], pts[i][1]);
                        }
                        ctx.strokeStyle = Qt.rgba(ec.r, ec.g, ec.b, 0.22);
                        ctx.lineWidth = Math.max(0.5, 0.55 * u);
                        ctx.stroke();
                    }
                }

                drawDrift(41, 4.4 * u * dScale, 1.4 * u * dScale, Qt.rgba(shade.r, shade.g, shade.b, 0.2), false);
                let dg = ctx.createLinearGradient(0, h - 4.5 * u * dScale, 0, h);
                dg.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.46));
                dg.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.52));
                drawDrift(42, 2.8 * u * dScale, 1.1 * u * dScale, dg, true);
            }

            ctx.restore();
        }
    }
}
