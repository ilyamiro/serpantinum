pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var host
    anchors.fill: parent
    enabled: false

    readonly property bool running: host.christmasRunning && visible
    readonly property real u: host.s(1)
    readonly property real restWidth: host.baseLauncherWidth
    readonly property real rTL: host.cornerTopLeft
    readonly property real rTR: host.cornerTopRight
    readonly property real rBL: host.cornerBottomLeft
    readonly property real rBR: host.cornerBottomRight

    readonly property real garlandLeftInset: Math.max(rTL * 0.85, 22 * u)
    readonly property real garlandRightInset: Math.max(rTR * 0.85, 22 * u)
    readonly property real paintWidth: garlandCanvas.width
    readonly property real garlandSpan: Math.max(0, paintWidth - garlandLeftInset - garlandRightInset)
    readonly property real garlandHookY: 2.3 * u
    readonly property real garlandSag: 4.0 * u
    readonly property int garlandSwags: Math.max(2, Math.round(garlandSpan / (140 * u)))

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
        let r = Festive.rng(3163);
        let k = 0;
        for (let i = 0; i < garlandSwags; i++) {
            let ts = [0.24, 0.5, 0.76];
            for (let j = 0; j < ts.length; j++) {
                let p = garlandPoint(i, ts[j]);
                out.push({
                    x: p.x,
                    y: p.y,
                    c: colors[k % colors.length],
                    period: 850 + Math.floor(r() * 1400),
                    tilt: (r() - 0.5) * 18
                });
                k++;
            }
        }
        return out;
    }

    readonly property var bellAnchors: {
        if (garlandSpan <= 0 || garlandSwags < 2) return [];
        let leftP = garlandPoint(1, 0);
        if (garlandSwags === 2) return [{ x: leftP.x, y: leftP.y, phase: 0 }];
        let rightP = garlandPoint(garlandSwags - 1, 0);
        return [
            { x: leftP.x, y: leftP.y, phase: 0 },
            { x: rightP.x, y: rightP.y, phase: 1 }
        ];
    }

    Canvas {
        id: snowRimCanvas
        width: decor.restWidth
        height: 20 * decor.u
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        property color blue: Festive.blue
        property real rTL: decor.rTL
        property real rTR: decor.rTR
        property real rBL: decor.rBL
        property real rBR: decor.rBR
        onSnowChanged: requestPaint()
        onShadeChanged: requestPaint()
        onBlueChanged: requestPaint()
        onRTLChanged: requestPaint()
        onRTRChanged: requestPaint()
        onRBLChanged: requestPaint()
        onRBRChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = 10000;
            if (w <= 0 || h <= 0) return;
            let u = decor.u;

            ctx.save();
            decor.traceRoundedRect(ctx, 0, 0, w, h, rTL, rTR, rBR, rBL);
            ctx.clip();

            let r = Festive.rng(3167);
            let base = 1.9 * u;
            let amp = 0.9 * u;
            let edge = [];
            let px = w;
            edge.push([w, base]);
            while (px > 0) {
                px = Math.max(0, px - 13 * u * (0.7 + r() * 0.8));
                edge.push([px, base + (r() - 0.3) * amp]);
            }
            let g = ctx.createLinearGradient(0, 0, 0, base + amp);
            g.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.78));
            g.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.62));
            ctx.beginPath();
            ctx.moveTo(0, 0);
            ctx.lineTo(w, 0);
            ctx.lineTo(edge[0][0], edge[0][1]);
            for (let i = 1; i < edge.length; i++) {
                let a = edge[i - 1], b = edge[i];
                ctx.quadraticCurveTo((a[0] + b[0]) / 2, Math.max(a[1], b[1]) + amp * 0.7, b[0], b[1]);
            }
            ctx.closePath();
            ctx.fillStyle = g;
            ctx.fill();

            let strokeCol = Qt.darker(shade, 1.3);
            ctx.beginPath();
            ctx.moveTo(edge[0][0], edge[0][1]);
            for (let i = 1; i < edge.length; i++) {
                let a = edge[i - 1], b = edge[i];
                ctx.quadraticCurveTo((a[0] + b[0]) / 2, Math.max(a[1], b[1]) + amp * 0.7, b[0], b[1]);
            }
            ctx.lineWidth = Math.max(0.5, 0.45 * u);
            ctx.strokeStyle = Qt.rgba(strokeCol.r, strokeCol.g, strokeCol.b, 0.3);
            ctx.stroke();

            let count = Math.floor(w / (46 * u));
            for (let i = 0; i < count; i++) {
                let ix = 22 * u + r() * Math.max(1, w - 44 * u);
                let iw = (0.7 + r() * 0.6) * u;
                let il = (1.8 + r() * 3.0) * u;
                let top = base + 0.25 * u;
                let ig = ctx.createLinearGradient(0, top, 0, top + il);
                ig.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.76));
                ig.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.14));
                ctx.beginPath();
                ctx.moveTo(ix - iw, top);
                ctx.quadraticCurveTo(ix - iw * 0.3, top + il * 0.6, ix + iw * 0.12, top + il);
                ctx.quadraticCurveTo(ix + iw * 0.35, top + il * 0.5, ix + iw, top);
                ctx.closePath();
                ctx.fillStyle = ig;
                ctx.fill();
            }

            ctx.restore();
        }
    }

    Canvas {
        id: frostCanvas
        width: decor.restWidth
        height: 20 * decor.u
        y: decor.height - height
        visible: decor.height > 70 * decor.u
        property color snow: Festive.snow
        property real rBL: decor.rBL
        property real rBR: decor.rBR
        property real rTL: decor.rTL
        property real rTR: decor.rTR
        onSnowChanged: requestPaint()
        onRBLChanged: requestPaint()
        onRBRChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let u = decor.u;

            ctx.save();
            decor.traceRoundedRect(ctx, 0, h - 10000, w, 10000, rTL, rTR, rBR, rBL);
            ctx.clip();

            function frostCorner(cx, cy, sx, sy) {
                ctx.save();
                ctx.translate(cx, cy);
                ctx.scale(sx, sy);
                ctx.strokeStyle = Qt.rgba(snow.r, snow.g, snow.b, 0.3);
                ctx.lineCap = "round";
                ctx.lineWidth = Math.max(0.6, 0.6 * u);
                let rays = [
                    { a: 0.22, l: 13 * u },
                    { a: 0.62, l: 15 * u },
                    { a: 1.02, l: 12 * u },
                    { a: 1.35, l: 9 * u }
                ];
                for (let i = 0; i < rays.length; i++) {
                    let a = rays[i].a, l = rays[i].l;
                    let ex = Math.cos(a) * l, ey = Math.sin(a) * l;
                    ctx.beginPath();
                    ctx.moveTo(0, 0);
                    ctx.lineTo(ex, ey);
                    let mx = ex * 0.58, my = ey * 0.58;
                    ctx.moveTo(mx, my);
                    ctx.lineTo(mx + Math.cos(a + 0.55) * l * 0.28, my + Math.sin(a + 0.55) * l * 0.28);
                    ctx.moveTo(mx, my);
                    ctx.lineTo(mx + Math.cos(a - 0.55) * l * 0.28, my + Math.sin(a - 0.55) * l * 0.28);
                    ctx.stroke();
                }
                ctx.restore();
            }

            if (rBL > 0) frostCorner(3 * u, h - 3 * u, 1, -1);
            if (rBR > 0) frostCorner(w - 3 * u, h - 3 * u, -1, -1);

            ctx.restore();
        }
    }


    Canvas {
        id: garlandCanvas
        width: decor.restWidth
        height: decor.garlandHookY + decor.garlandSag + 8 * decor.u
        property color pine: Festive.green
        property color bow: Festive.red
        property int swags: decor.garlandSwags
        onSwagsChanged: requestPaint()
        onPineChanged: requestPaint()
        onBowChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || decor.garlandSpan <= 0) return;
            let u = decor.u;
            let r = Festive.rng(3181);
            let dark = Qt.darker(pine, 1.75);
            let mid = pine;
            let light = Qt.lighter(pine, 1.35);
            let needle = 2.6 * u;
            ctx.lineCap = "round";

            for (let i = 0; i < swags; i++) {
                ctx.beginPath();
                for (let t = 0; t <= 1.0001; t += 0.02) {
                    let p = decor.garlandPoint(i, t);
                    if (t === 0) ctx.moveTo(p.x, p.y);
                    else ctx.lineTo(p.x, p.y);
                }
                ctx.strokeStyle = dark;
                ctx.lineWidth = 1.9 * u;
                ctx.stroke();

                let span = decor.garlandSpan / swags;
                let n = Math.ceil(span / (1.8 * u));
                for (let k = 0; k <= n; k++) {
                    let p = decor.garlandPoint(i, k / n);
                    let side = (k % 2 === 0) ? 1 : -1;
                    let ang = p.a + side * (0.9 + r() * 0.5) + (r() < 0.5 ? Math.PI : 0);
                    let len = needle * (0.7 + r() * 0.45);
                    ctx.strokeStyle = (k % 3 === 0) ? light : (k % 3 === 1 ? mid : dark);
                    ctx.lineWidth = Math.max(0.7, 0.7 * u);
                    ctx.beginPath();
                    ctx.moveTo(p.x, p.y);
                    ctx.lineTo(p.x + Math.cos(ang) * len, p.y + Math.sin(ang) * len);
                    ctx.stroke();
                }
            }

            function drawBow(cx, cy) {
                ctx.save();
                ctx.translate(cx, cy);
                ctx.scale(u * 0.78, u * 0.78);
                ctx.fillStyle = Qt.darker(bow, 1.25);
                ctx.beginPath();
                ctx.moveTo(-0.5, 0.5); ctx.lineTo(-2.8, 5.8); ctx.lineTo(-1.4, 5.2); ctx.lineTo(-0.5, 6.4); ctx.lineTo(0, 1);
                ctx.moveTo(0.5, 0.5); ctx.lineTo(2.8, 5.8); ctx.lineTo(1.4, 5.2); ctx.lineTo(0.5, 6.4); ctx.lineTo(0, 1);
                ctx.fill();
                ctx.fillStyle = bow;
                ctx.beginPath();
                ctx.moveTo(0, 0); ctx.bezierCurveTo(-1.8, -3.2, -5.2, -2.3, -4.4, 0.4); ctx.bezierCurveTo(-3.9, 2.2, -1.4, 1.3, 0, 0);
                ctx.moveTo(0, 0); ctx.bezierCurveTo(1.8, -3.2, 5.2, -2.3, 4.4, 0.4); ctx.bezierCurveTo(3.9, 2.2, 1.4, 1.3, 0, 0);
                ctx.fill();
                ctx.strokeStyle = Qt.darker(bow, 1.6);
                ctx.lineWidth = 0.5;
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(0, 0, 1.2, 0, Math.PI * 2);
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
            u: decor.u * 0.7
            x: modelData.x - width / 2
            y: modelData.y + 0.3 * decor.u
            rotation: modelData.tilt
            transformOrigin: Item.Top
            bulbColor: modelData.c
            period: modelData.period
            running: decor.running
        }
    }

    Repeater {
        model: decor.bellAnchors
        delegate: Item {
            id: bellWrap
            required property var modelData
            width: 6.4 * decor.u
            height: 7.4 * decor.u
            x: modelData.x - width / 2
            y: modelData.y + 1.4 * decor.u
            transformOrigin: Item.Top
            property real sway: 0
            rotation: sway * 8

            SequentialAnimation on sway {
                running: decor.running
                loops: Animation.Infinite
                PauseAnimation { duration: bellWrap.modelData.phase * 700 }
                NumberAnimation { to: 1; duration: 1700; easing.type: Easing.InOutSine }
                NumberAnimation { to: -1; duration: 1700; easing.type: Easing.InOutSine }
            }

            Canvas {
                anchors.fill: parent
                property color gold: Festive.gold
                property color ribbon: Festive.red
                onGoldChanged: requestPaint()
                onRibbonChanged: requestPaint()
                onWidthChanged: requestPaint()
                onPaint: {
                    let ctx = getContext("2d");
                    ctx.reset();
                    let w = width, h = height;
                    if (w <= 0 || h <= 0) return;
                    ctx.beginPath();
                    ctx.moveTo(w * 0.5, h * 0.14);
                    ctx.bezierCurveTo(w * 0.2, h * 0.14, w * 0.2, h * 0.58, w * 0.08, h * 0.82);
                    ctx.lineTo(w * 0.92, h * 0.82);
                    ctx.bezierCurveTo(w * 0.8, h * 0.58, w * 0.8, h * 0.14, w * 0.5, h * 0.14);
                    ctx.closePath();
                    let g = ctx.createLinearGradient(0, 0, w, 0);
                    g.addColorStop(0, Qt.lighter(gold, 1.3));
                    g.addColorStop(0.55, gold);
                    g.addColorStop(1, Qt.darker(gold, 1.35));
                    ctx.fillStyle = g;
                    ctx.fill();
                    ctx.lineWidth = Math.max(0.5, 0.55 * decor.u);
                    ctx.strokeStyle = Qt.darker(gold, 1.85);
                    ctx.stroke();
                    ctx.beginPath();
                    ctx.arc(w * 0.5, h * 0.88, w * 0.13, 0, Math.PI * 2);
                    ctx.fillStyle = Qt.darker(gold, 1.6);
                    ctx.fill();
                }
            }
        }
    }

    FestiveHolly {
        u: 0.78 * decor.u
        x: 4 * decor.u
        y: 1.5 * decor.u
        leafColor: Festive.green
        berryColor: Festive.red
    }

    FestiveHolly {
        u: 0.78 * decor.u
        mirrored: true
        x: decor.width - width - 4 * decor.u
        y: 1.5 * decor.u
        leafColor: Festive.green
        berryColor: Festive.red
    }
}
