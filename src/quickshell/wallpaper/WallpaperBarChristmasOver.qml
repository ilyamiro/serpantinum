pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../reusables"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var host
    property real barRadius: ThemeBackend.borderRadius
    anchors.fill: parent
    enabled: false

    readonly property bool running: host.christmasRunning && visible
    readonly property real u: host.s(1)
    readonly property real paintWidth: snowRimCanvas.width
    readonly property real corner: Math.min(barRadius, paintWidth / 2, height / 2)
    readonly property real garlandInset: Math.max(corner * 0.75, 20 * u)
    readonly property real garlandSpan: Math.max(0, paintWidth - garlandInset * 2)
    readonly property real garlandHookY: 1.8 * u
    readonly property real garlandSag: 2.8 * u
    readonly property int garlandSwags: Math.max(2, Math.round(garlandSpan / (125 * u)))

    function garlandPoint(i, t) {
        let span = garlandSpan / garlandSwags;
        return {
            x: garlandInset + span * (i + t),
            y: garlandHookY + garlandSag * 4 * t * (1 - t),
            a: Math.atan2(garlandSag * 4 * (1 - 2 * t), span)
        };
    }

    readonly property var garlandBulbs: {
        let out = [];
        if (garlandSpan <= 0) return out;
        let palette = [Festive.red, Festive.gold, Festive.green, Festive.blue];
        let r = Festive.rng(7211);
        let k = 0;
        for (let i = 0; i < garlandSwags; i++) {
            let ts = [0.25, 0.5, 0.75];
            for (let j = 0; j < ts.length; j++) {
                let p = garlandPoint(i, ts[j]);
                out.push({
                    x: p.x,
                    y: p.y,
                    c: palette[k % palette.length],
                    period: 850 + Math.floor(r() * 1400),
                    tilt: (r() - 0.5) * 16
                });
                k++;
            }
        }
        return out;
    }

    SettledCanvas {
        id: snowRimCanvas
        targetWidth: decor.width
        targetHeight: decor.height
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        property real rad: decor.corner
        property real unit: decor.u
        onSnowChanged: requestPaint()
        onShadeChanged: requestPaint()
        onRadChanged: requestPaint()
        onUnitChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;

            ctx.save();
            ctx.beginPath();
            ctx.roundedRect(0, 0, w, h, rad, rad);
            ctx.clip();

            let r = Festive.rng(7219);
            let base = 2.0 * unit;
            let amp = 0.9 * unit;
            let edge = [];
            let px = w;
            edge.push([w, base]);
            while (px > 0) {
                px = Math.max(0, px - 14 * unit * (0.7 + r() * 0.8));
                edge.push([px, base + (r() - 0.3) * amp]);
            }
            let g = ctx.createLinearGradient(0, 0, 0, base + amp);
            g.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.82));
            g.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.66));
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
            ctx.lineWidth = Math.max(0.5, 0.45 * unit);
            ctx.strokeStyle = Qt.rgba(strokeCol.r, strokeCol.g, strokeCol.b, 0.32);
            ctx.stroke();

            let count = Math.floor(w / (44 * unit));
            for (let i = 0; i < count; i++) {
                let ix = 22 * unit + r() * Math.max(1, w - 44 * unit);
                let iw = (0.65 + r() * 0.55) * unit;
                let il = (1.8 + r() * 2.4) * unit;
                let top = base + 0.25 * unit;
                let ig = ctx.createLinearGradient(0, top, 0, top + il);
                ig.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.78));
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

    SettledCanvas {
        id: garlandCanvas
        targetWidth: decor.width
        targetHeight: decor.garlandHookY + decor.garlandSag + 7 * decor.u
        property color pine: Festive.green
        property color bow: Festive.red
        property int swags: decor.garlandSwags
        property real unit: decor.u
        onSwagsChanged: requestPaint()
        onPineChanged: requestPaint()
        onBowChanged: requestPaint()
        onUnitChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || decor.garlandSpan <= 0) return;
            let r = Festive.rng(7229);
            let dark = Qt.darker(pine, 1.75);
            let mid = pine;
            let light = Qt.lighter(pine, 1.35);
            let needle = 2.4 * unit;
            ctx.lineCap = "round";

            for (let i = 0; i < swags; i++) {
                ctx.beginPath();
                for (let t = 0; t <= 1.0001; t += 0.025) {
                    let p = decor.garlandPoint(i, t);
                    if (t === 0) ctx.moveTo(p.x, p.y);
                    else ctx.lineTo(p.x, p.y);
                }
                ctx.strokeStyle = dark;
                ctx.lineWidth = 2.0 * unit;
                ctx.stroke();

                let span = decor.garlandSpan / swags;
                let n = Math.ceil(span / (1.8 * unit));
                for (let k = 0; k <= n; k++) {
                    let p = decor.garlandPoint(i, k / n);
                    let side = (k % 2 === 0) ? 1 : -1;
                    let ang = p.a + side * (0.9 + r() * 0.5) + (r() < 0.5 ? Math.PI : 0);
                    let len = needle * (0.65 + r() * 0.5);
                    ctx.strokeStyle = (k % 3 === 0) ? light : (k % 3 === 1 ? mid : dark);
                    ctx.lineWidth = Math.max(0.65, 0.72 * unit);
                    ctx.beginPath();
                    ctx.moveTo(p.x, p.y);
                    ctx.lineTo(p.x + Math.cos(ang) * len, p.y + Math.sin(ang) * len);
                    ctx.stroke();
                }
            }

            function drawBow(cx, cy) {
                ctx.save();
                ctx.translate(cx, cy);
                ctx.scale(unit * 0.72, unit * 0.72);
                ctx.fillStyle = Qt.darker(bow, 1.25);
                ctx.beginPath();
                ctx.moveTo(-0.5, 0.5); ctx.lineTo(-2.8, 5.8); ctx.lineTo(-1.4, 5.1); ctx.lineTo(-0.5, 6.4); ctx.lineTo(0, 1);
                ctx.moveTo(0.5, 0.5); ctx.lineTo(2.8, 5.8); ctx.lineTo(1.4, 5.1); ctx.lineTo(0.5, 6.4); ctx.lineTo(0, 1);
                ctx.fill();
                ctx.fillStyle = bow;
                ctx.beginPath();
                ctx.moveTo(0, 0); ctx.bezierCurveTo(-1.8, -3.2, -5.2, -2.2, -4.4, 0.4); ctx.bezierCurveTo(-3.8, 2.0, -1.4, 1.2, 0, 0);
                ctx.moveTo(0, 0); ctx.bezierCurveTo(1.8, -3.2, 5.2, -2.2, 4.4, 0.4); ctx.bezierCurveTo(3.8, 2.0, 1.4, 1.2, 0, 0);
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
            u: 0.68 * decor.u
            x: modelData.x * (decor.paintWidth > 0 ? decor.width / decor.paintWidth : 1) - width / 2
            y: modelData.y + 0.3 * decor.u
            rotation: modelData.tilt
            transformOrigin: Item.Top
            bulbColor: modelData.c
            period: modelData.period
            running: decor.running
        }
    }

    FestiveHolly {
        u: 0.82 * decor.u
        mirrored: !I18n.rtl
        leafColor: Festive.green
        berryColor: Festive.red
        x: I18n.rtl ? -width * 0.22 : decor.width - width * 0.78
        y: -height * 0.16
    }

    SantaHat {
        u: 0.85 * decor.u
        swaying: decor.running
        baseRotation: I18n.rtl ? 16 : -16
        x: I18n.rtl ? decor.width - width * 0.68 : -width * 0.32
        y: -height * 0.54
    }
}
