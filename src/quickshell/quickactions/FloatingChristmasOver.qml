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
    readonly property string edge: host.activeEdge
    readonly property real rTL: host.christmasCornerTL
    readonly property real rTR: host.christmasCornerTR
    readonly property real rBL: host.christmasCornerBL
    readonly property real rBR: host.christmasCornerBR

    readonly property bool wideMode: width >= 105 * u
    readonly property real wideOpacity: Math.max(0, Math.min(1, (width - 85 * u) / (36 * u)))
    readonly property real compactOpacity: 1.0 - wideOpacity

    readonly property real garlandLeftInset: Math.max(rTL * 0.85, 18 * u)
    readonly property real garlandRightInset: Math.max(rTR * 0.85, 18 * u)
    readonly property real garlandSpan: Math.max(0, width - garlandLeftInset - garlandRightInset)
    readonly property real garlandHookY: 1.9 * u
    readonly property real garlandSag: Math.min(3.2 * u, height * 0.08)
    readonly property int garlandSwags: Math.max(2, Math.round(garlandSpan / (140 * u)))

    readonly property bool hatOnRight: {
        if (edge === "left") return true;
        if (edge === "right") return false;
        return !I18n.rtl;
    }
    readonly property bool showHat: edge !== "top" && width >= 26 * u && height >= 26 * u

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
        if (!wideMode || garlandSpan <= 12 * u) return out;
        let colors = [Festive.red, Festive.gold, Festive.green, Festive.blue];
        let r = Festive.rng(5263);
        let k = 0;
        for (let i = 0; i < garlandSwags; i++) {
            let ts = [0.25, 0.5, 0.75];
            for (let j = 0; j < ts.length; j++) {
                let p = garlandPoint(i, ts[j]);
                out.push({
                    x: p.x,
                    y: p.y,
                    c: colors[k % colors.length],
                    period: 900 + Math.floor(r() * 1400),
                    tilt: (r() - 0.5) * 16
                });
                k++;
            }
        }
        return out;
    }

    Canvas {
        id: snowRimCanvas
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

            let r = Festive.rng(5267);
            let base = 1.7 * u;
            let amp = 0.8 * u;
            let step = Math.max(6 * u, Math.min(14 * u, w * 0.25));
            let edgePts = [];
            let px = w;
            edgePts.push([w, base]);
            while (px > 0) {
                px = Math.max(0, px - step * (0.7 + r() * 0.8));
                edgePts.push([px, base + (r() - 0.3) * amp]);
            }
            let g = ctx.createLinearGradient(0, 0, 0, base + amp);
            g.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.76));
            g.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.58));
            ctx.beginPath();
            ctx.moveTo(0, 0);
            ctx.lineTo(w, 0);
            ctx.lineTo(edgePts[0][0], edgePts[0][1]);
            for (let i = 1; i < edgePts.length; i++) {
                let a = edgePts[i - 1], b = edgePts[i];
                ctx.quadraticCurveTo((a[0] + b[0]) / 2, Math.max(a[1], b[1]) + amp * 0.7, b[0], b[1]);
            }
            ctx.closePath();
            ctx.fillStyle = g;
            ctx.fill();

            let strokeCol = Qt.darker(shade, 1.3);
            ctx.beginPath();
            ctx.moveTo(edgePts[0][0], edgePts[0][1]);
            for (let i = 1; i < edgePts.length; i++) {
                let a = edgePts[i - 1], b = edgePts[i];
                ctx.quadraticCurveTo((a[0] + b[0]) / 2, Math.max(a[1], b[1]) + amp * 0.7, b[0], b[1]);
            }
            ctx.lineWidth = Math.max(0.5, 0.45 * u);
            ctx.strokeStyle = Qt.rgba(strokeCol.r, strokeCol.g, strokeCol.b, 0.28);
            ctx.stroke();

            let pad = Math.min(20 * u, w * 0.2);
            let usable = Math.max(0, w - pad * 2);
            let count = usable > 8 * u ? Math.max(1, Math.floor(usable / (50 * u))) : 0;
            for (let i = 0; i < count; i++) {
                let ix = pad + ((i + 0.25 + r() * 0.5) / count) * usable;
                let iw = (0.65 + r() * 0.5) * u;
                let il = (1.6 + r() * 2.5) * u;
                let top = base + 0.2 * u;
                let ig = ctx.createLinearGradient(0, top, 0, top + il);
                ig.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.72));
                ig.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.12));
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

    Item {
        id: wideGarlandLayer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: decor.garlandHookY + decor.garlandSag + 10 * decor.u
        opacity: decor.wideOpacity
        visible: opacity > 0.01

        Canvas {
            id: garlandCanvas
            anchors.fill: parent
            property color pine: Festive.green
            property color bow: Festive.red
            property int swags: decor.garlandSwags
            property real span: decor.garlandSpan
            onWidthChanged: requestPaint()
            onSwagsChanged: requestPaint()
            onSpanChanged: requestPaint()
            onPineChanged: requestPaint()
            onBowChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                if (width <= 0 || decor.garlandSpan <= 12 * decor.u) return;
                let u = decor.u;
                let r = Festive.rng(5281);
                let dark = Qt.darker(pine, 1.75);
                let mid = pine;
                let light = Qt.lighter(pine, 1.35);
                let needle = 2.2 * u;
                ctx.lineCap = "round";

                for (let i = 0; i < swags; i++) {
                    ctx.beginPath();
                    for (let t = 0; t <= 1.0001; t += 0.02) {
                        let p = decor.garlandPoint(i, t);
                        if (t === 0) ctx.moveTo(p.x, p.y);
                        else ctx.lineTo(p.x, p.y);
                    }
                    ctx.strokeStyle = dark;
                    ctx.lineWidth = 1.65 * u;
                    ctx.stroke();

                    let swagSpan = decor.garlandSpan / swags;
                    let n = Math.ceil(swagSpan / (1.9 * u));
                    for (let k = 0; k <= n; k++) {
                        let p = decor.garlandPoint(i, k / n);
                        let side = (k % 2 === 0) ? 1 : -1;
                        let ang = p.a + side * (0.9 + r() * 0.5) + (r() < 0.5 ? Math.PI : 0);
                        let len = needle * (0.7 + r() * 0.45);
                        ctx.strokeStyle = (k % 3 === 0) ? light : (k % 3 === 1 ? mid : dark);
                        ctx.lineWidth = Math.max(0.65, 0.65 * u);
                        ctx.beginPath();
                        ctx.moveTo(p.x, p.y);
                        ctx.lineTo(p.x + Math.cos(ang) * len, p.y + Math.sin(ang) * len);
                        ctx.stroke();
                    }
                }

                function drawBow(cx, cy) {
                    ctx.save();
                    ctx.translate(cx, cy);
                    ctx.scale(u * 0.7, u * 0.7);
                    ctx.fillStyle = Qt.darker(bow, 1.25);
                    ctx.beginPath();
                    ctx.moveTo(-0.5, 0.5); ctx.lineTo(-2.8, 5.6); ctx.lineTo(-1.4, 5.0); ctx.lineTo(-0.5, 6.2); ctx.lineTo(0, 1);
                    ctx.moveTo(0.5, 0.5); ctx.lineTo(2.8, 5.6); ctx.lineTo(1.4, 5.0); ctx.lineTo(0.5, 6.2); ctx.lineTo(0, 1);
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
                    ctx.arc(0, 0, 1.15, 0, Math.PI * 2);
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
                u: decor.u * 0.58
                x: modelData.x - width / 2
                y: modelData.y + 0.25 * decor.u
                rotation: modelData.tilt
                transformOrigin: Item.Top
                bulbColor: modelData.c
                period: modelData.period
                running: decor.running && wideGarlandLayer.visible
            }
        }
    }

    Item {
        id: compactCapLayer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 16 * decor.u
        opacity: decor.compactOpacity
        visible: opacity > 0.01 && decor.width >= 20 * decor.u

        FestiveBulb {
            u: decor.u * 0.55
            x: (decor.edge === "right") ? 4 * decor.u : decor.width - width - 4 * decor.u
            y: 1.4 * decor.u
            rotation: decor.edge === "right" ? 10 : -10
            transformOrigin: Item.Top
            bulbColor: Festive.gold
            period: 1250
            running: decor.running && compactCapLayer.visible
        }
    }

    FestiveHolly {
        u: (decor.wideMode ? 0.72 : 0.48) * decor.u
        visible: (!decor.showHat || decor.hatOnRight) && (decor.wideOpacity > 0.05 || decor.edge === "right")
        opacity: decor.edge === "right" ? 1.0 : decor.wideOpacity
        x: Math.max(3 * decor.u, decor.rTL * 0.22)
        y: 1.4 * decor.u
        leafColor: Festive.green
        berryColor: Festive.red
    }

    FestiveHolly {
        u: (decor.wideMode ? 0.72 : 0.48) * decor.u
        mirrored: true
        visible: (!decor.showHat || !decor.hatOnRight) && (decor.wideOpacity > 0.05 || decor.edge === "left")
        opacity: decor.edge === "left" ? 1.0 : decor.wideOpacity
        x: decor.width - width - Math.max(3 * decor.u, decor.rTR * 0.22)
        y: 1.4 * decor.u
        leafColor: Festive.green
        berryColor: Festive.red
    }

    SantaHat {
        id: cornerHat
        visible: decor.showHat
        u: decor.u * (decor.wideMode ? 0.58 : 0.46)
        swaying: decor.running && visible
        baseRotation: decor.hatOnRight ? 18 : -18
        x: decor.hatOnRight
            ? decor.width - width * 0.66 - decor.rTR * 0.1
            : -width * 0.34 + decor.rTL * 0.1
        y: -height * 0.44
    }
}
