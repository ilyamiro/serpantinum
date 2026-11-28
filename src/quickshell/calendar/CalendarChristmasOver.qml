pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var popup
    anchors.fill: parent
    enabled: false

    readonly property bool running: popup.visible && visible
    readonly property real u: popup.s(1)
    readonly property real rTL: popup.cornerTopLeft
    readonly property real rTR: popup.cornerTopRight
    readonly property real rBL: popup.cornerBottomLeft
    readonly property real rBR: popup.cornerBottomRight

    readonly property real garlandLeftInset: Math.max(rTL, 24 * u)
    readonly property real garlandRightInset: Math.max(rTR, 24 * u)
    readonly property real garlandSpan: Math.max(0, width - garlandLeftInset - garlandRightInset)
    readonly property real garlandHookY: (popup.vertical ? 4.4 : 6.0) * u
    readonly property real garlandSag: (popup.vertical ? 5.2 : 8.5) * u
    readonly property int garlandSwags: popup.vertical ? 3 : Math.max(2, Math.round(garlandSpan / (160 * u)))

    function traceRoundedRect(ctx, x, y, w, h, tl, tr, br, bl) {
        let m = Math.min(w, h) / 2;
        tl = Math.max(0, Math.min(tl, m));
        tr = Math.max(0, Math.min(tr, m));
        br = Math.max(0, Math.min(br, m));
        bl = Math.max(0, Math.min(bl, m));
        ctx.beginPath();
        ctx.moveTo(x + tl, y);
        ctx.lineTo(x + w - tr, y);
        if (tr > 0) ctx.arcTo(x + w, y, x + w, y + tr, tr);
        ctx.lineTo(x + w, y + h - br);
        if (br > 0) ctx.arcTo(x + w, y + h, x + w - br, y + h, br);
        ctx.lineTo(x + bl, y + h);
        if (bl > 0) ctx.arcTo(x, y + h, x, y + h - bl, bl);
        ctx.lineTo(x, y + tl);
        if (tl > 0) ctx.arcTo(x, y, x + tl, y, tl);
        ctx.closePath();
    }

    function garlandPoint(i, t) {
        let span = garlandSpan / garlandSwags;
        return {
            x: garlandLeftInset + span * (i + t),
            y: garlandHookY + garlandSag * 4 * t * (1 - t),
            a: Math.atan2(garlandSag * 4 * (1 - 2 * t), span)
        };
    }

    readonly property var garlandBulbs: {
        let out = [];
        if (garlandSpan <= 0) return out;
        let colors = [Festive.red, Festive.gold, Festive.green, Festive.blue];
        let r = Festive.rng(2531);
        let k = 0;
        for (let i = 0; i < garlandSwags; i++) {
            let ts = [0.22, 0.5, 0.78];
            for (let j = 0; j < ts.length; j++) {
                let p = garlandPoint(i, ts[j]);
                out.push({
                    x: p.x,
                    y: p.y,
                    c: colors[k % colors.length],
                    period: 800 + Math.floor(r() * 1400),
                    tilt: (r() - 0.5) * 20
                });
                k++;
            }
        }
        return out;
    }

    Canvas {
        id: candyFrame
        anchors.fill: parent
        opacity: 0.72
        property color stripe: Festive.red
        property color cream: Festive.cream
        property real rTL: decor.rTL
        property real rTR: decor.rTR
        property real rBL: decor.rBL
        property real rBR: decor.rBR
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onStripeChanged: requestPaint()
        onCreamChanged: requestPaint()
        onRTLChanged: requestPaint()
        onRTRChanged: requestPaint()
        onRBLChanged: requestPaint()
        onRBRChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let u = decor.u;
            let bw = 2.2 * u;
            let step = 13 * u;
            ctx.save();
            decor.traceRoundedRect(ctx, 0, 0, w, h, rTL, rTR, rBR, rBL);
            ctx.clip();
            ctx.fillStyle = cream;
            ctx.fillRect(0, 0, w, h);
            ctx.fillStyle = stripe;
            for (let x = -h - step; x < w + step; x += step) {
                ctx.beginPath();
                ctx.moveTo(x, h);
                ctx.lineTo(x + h, 0);
                ctx.lineTo(x + h + step * 0.5, 0);
                ctx.lineTo(x + step * 0.5, h);
                ctx.closePath();
                ctx.fill();
            }
            ctx.fillStyle = "#000000";
            ctx.globalCompositeOperation = "destination-out";
            decor.traceRoundedRect(ctx, bw, bw, w - 2 * bw, h - 2 * bw,
                Math.max(0, rTL - bw), Math.max(0, rTR - bw),
                Math.max(0, rBR - bw), Math.max(0, rBL - bw));
            ctx.fill();
            ctx.globalCompositeOperation = "source-over";
            ctx.lineWidth = Math.max(0.8, 0.7 * u);
            ctx.strokeStyle = Qt.rgba(0, 0, 0, 0.24);
            decor.traceRoundedRect(ctx, bw, bw, w - 2 * bw, h - 2 * bw,
                Math.max(0, rTL - bw), Math.max(0, rTR - bw),
                Math.max(0, rBR - bw), Math.max(0, rBL - bw));
            ctx.stroke();
            ctx.restore();
        }
    }

    Canvas {
        id: snowCap
        anchors.fill: parent
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        property real rTL: decor.rTL
        property real rTR: decor.rTR
        property real rBL: decor.rBL
        property real rBR: decor.rBR
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onSnowChanged: requestPaint()
        onShadeChanged: requestPaint()
        onRTLChanged: requestPaint()
        onRTRChanged: requestPaint()
        onRBLChanged: requestPaint()
        onRBRChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let u = decor.u;
            ctx.save();
            decor.traceRoundedRect(ctx, 0, 0, w, h, rTL, rTR, rBR, rBL);
            ctx.clip();
            let r = Festive.rng(2537);
            let base = 3.8 * u;
            let amp = 1.8 * u;
            let edge = [];
            let px = w;
            edge.push([w, base]);
            while (px > 0) {
                px = Math.max(0, px - 10 * u * (0.7 + r() * 0.8));
                edge.push([px, base + (r() - 0.3) * amp]);
            }
            let g = ctx.createLinearGradient(0, 0, 0, base + amp);
            g.addColorStop(0, snow);
            g.addColorStop(1, shade);
            ctx.beginPath();
            ctx.moveTo(0, 0);
            ctx.lineTo(w, 0);
            ctx.lineTo(edge[0][0], edge[0][1]);
            for (let i = 1; i < edge.length; i++) {
                let a = edge[i - 1], b = edge[i];
                ctx.quadraticCurveTo((a[0] + b[0]) / 2, Math.max(a[1], b[1]) + amp * 0.85, b[0], b[1]);
            }
            ctx.closePath();
            ctx.fillStyle = g;
            ctx.fill();

            let strokeCol = Qt.darker(shade, 1.3);
            ctx.beginPath();
            ctx.moveTo(edge[0][0], edge[0][1]);
            for (let i = 1; i < edge.length; i++) {
                let a = edge[i - 1], b = edge[i];
                ctx.quadraticCurveTo((a[0] + b[0]) / 2, Math.max(a[1], b[1]) + amp * 0.85, b[0], b[1]);
            }
            ctx.lineWidth = Math.max(0.6, 0.6 * u);
            ctx.strokeStyle = Qt.rgba(strokeCol.r, strokeCol.g, strokeCol.b, 0.48);
            ctx.stroke();

            let count = Math.floor(w / (26 * u));
            for (let i = 0; i < count; i++) {
                let ix = 16 * u + r() * Math.max(1, w - 32 * u);
                let iw = (1.0 + r() * 1.0) * u;
                let il = (3.2 + r() * 5.8) * u;
                let top = base + 0.5 * u;
                let ig = ctx.createLinearGradient(0, top, 0, top + il);
                ig.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.92));
                ig.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.18));
                ctx.beginPath();
                ctx.moveTo(ix - iw, top);
                ctx.quadraticCurveTo(ix - iw * 0.3, top + il * 0.6, ix + iw * 0.15, top + il);
                ctx.quadraticCurveTo(ix + iw * 0.4, top + il * 0.5, ix + iw, top);
                ctx.closePath();
                ctx.fillStyle = ig;
                ctx.fill();
            }

            ctx.restore();
        }
    }

    Canvas {
        id: garlandCanvas
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: decor.garlandHookY + decor.garlandSag + 10 * decor.u
        property color pine: Festive.green
        property color bow: Festive.red
        property int swags: decor.garlandSwags
        onWidthChanged: requestPaint()
        onSwagsChanged: requestPaint()
        onPineChanged: requestPaint()
        onBowChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || decor.garlandSpan <= 0) return;
            let u = decor.u;
            let r = Festive.rng(2549);
            let dark = Qt.darker(pine, 1.7);
            let mid = pine;
            let light = Qt.lighter(pine, 1.35);
            let needle = 3.4 * u;
            ctx.lineCap = "round";
            for (let i = 0; i < swags; i++) {
                ctx.beginPath();
                for (let t = 0; t <= 1.0001; t += 0.02) {
                    let p = decor.garlandPoint(i, t);
                    if (t === 0) ctx.moveTo(p.x, p.y);
                    else ctx.lineTo(p.x, p.y);
                }
                ctx.strokeStyle = dark;
                ctx.lineWidth = 2.4 * u;
                ctx.stroke();

                let span = decor.garlandSpan / swags;
                let n = Math.ceil(span / (1.8 * u));
                for (let k = 0; k <= n; k++) {
                    let p = decor.garlandPoint(i, k / n);
                    let side = (k % 2 === 0) ? 1 : -1;
                    let ang = p.a + side * (0.9 + r() * 0.5) + (r() < 0.5 ? Math.PI : 0);
                    let len = needle * (0.7 + r() * 0.5);
                    ctx.strokeStyle = (k % 3 === 0) ? light : (k % 3 === 1 ? mid : dark);
                    ctx.lineWidth = Math.max(0.8, 0.8 * u);
                    ctx.beginPath();
                    ctx.moveTo(p.x, p.y);
                    ctx.lineTo(p.x + Math.cos(ang) * len, p.y + Math.sin(ang) * len);
                    ctx.stroke();
                }
            }

            function drawBow(cx, cy) {
                ctx.save();
                ctx.translate(cx, cy);
                ctx.scale(u, u);
                ctx.fillStyle = Qt.darker(bow, 1.25);
                ctx.beginPath();
                ctx.moveTo(-0.6, 0.5); ctx.lineTo(-3.2, 6.4); ctx.lineTo(-1.6, 5.7); ctx.lineTo(-0.6, 7.1); ctx.lineTo(0, 1);
                ctx.moveTo(0.6, 0.5); ctx.lineTo(3.2, 6.4); ctx.lineTo(1.6, 5.7); ctx.lineTo(0.6, 7.1); ctx.lineTo(0, 1);
                ctx.fill();
                ctx.fillStyle = bow;
                ctx.beginPath();
                ctx.moveTo(0, 0); ctx.bezierCurveTo(-2.0, -3.6, -5.8, -2.6, -4.9, 0.4); ctx.bezierCurveTo(-4.3, 2.4, -1.5, 1.4, 0, 0);
                ctx.moveTo(0, 0); ctx.bezierCurveTo(2.0, -3.6, 5.8, -2.6, 4.9, 0.4); ctx.bezierCurveTo(4.3, 2.4, 1.5, 1.4, 0, 0);
                ctx.fill();
                ctx.strokeStyle = Qt.darker(bow, 1.6);
                ctx.lineWidth = 0.5;
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(0, 0, 1.3, 0, Math.PI * 2);
                ctx.fillStyle = Qt.lighter(bow, 1.15);
                ctx.fill();
                ctx.restore();
            }

            for (let i = 1; i < swags; i++) {
                let p = decor.garlandPoint(i, 0);
                drawBow(p.x, p.y);
            }
        }
    }

    Repeater {
        model: decor.garlandBulbs
        delegate: FestiveBulb {
            required property var modelData
            u: decor.u * (decor.popup.vertical ? 0.88 : 0.96)
            x: modelData.x - width / 2
            y: modelData.y + 0.5 * decor.u
            rotation: modelData.tilt
            transformOrigin: Item.Top
            bulbColor: modelData.c
            period: modelData.period
            running: decor.running
        }
    }

    FestiveHolly {
        u: (decor.popup.vertical ? 1.0 : 1.15) * decor.u
        x: 7 * decor.u
        y: 3.5 * decor.u
        leafColor: Festive.green
        berryColor: Festive.red
    }

    FestiveHolly {
        u: (decor.popup.vertical ? 1.0 : 1.15) * decor.u
        mirrored: true
        x: decor.width - width - 7 * decor.u
        y: 3.5 * decor.u
        leafColor: Festive.green
        berryColor: Festive.red
    }
}
