import QtQuick
import "../../"

Item {
    id: gar

    property real u: 1
    property bool lit: false
    property bool running: false
    property real inset: 0

    property real stableWidth: 0
    onWidthChanged: {
        if (stableWidth <= 0) stableWidth = width;
        else widthSettle.restart();
    }
    Timer {
        id: widthSettle
        interval: 150
        onTriggered: gar.stableWidth = gar.width
    }

    readonly property real span: Math.max(0, stableWidth - 2 * inset)
    function hx(f) { return inset + f * span; }

    readonly property var fairyHooks: [0.0, 0.07, 0.19, 0.31, 0.445, 0.57, 0.69, 0.81, 0.92, 1.0]
    readonly property var fairySags: [4, 5, 3.5, 6, 4.5, 5.5, 4, 6, 3.5]
    readonly property real fairyHookY: 1.6

    readonly property var tinselHooks: [0.015, 0.11, 0.235, 0.33, 0.47, 0.585, 0.70, 0.83, 0.985]
    readonly property var tinselSags: [6, 8, 5.5, 9, 7, 6.5, 10, 8]
    readonly property real tinselHookY: 2.2

    readonly property var wireHooks: [0.02, 0.155, 0.28, 0.395, 0.52, 0.655, 0.775, 0.895, 0.98]
    readonly property var wireSags: [6, 8.5, 6.5, 10, 7.5, 9, 6, 8]
    readonly property real wireHookY: 4

    readonly property real birdF: 0.64
    readonly property real baubleF: 0.405
    readonly property real stockingF: 0.775

    function swag(hooks, sags, hy, x) {
        let n = hooks.length;
        for (let i = 0; i < n - 1; i++) {
            let a = hx(hooks[i]), b = hx(hooks[i + 1]);
            if (x >= a && x <= b) {
                let t = (x - a) / Math.max(1, b - a);
                let s = sags[i] * u;
                return { y: hy * u + s * 4 * t * (1 - t), a: Math.atan2(s * 4 * (1 - 2 * t), b - a) };
            }
        }
        return { y: hy * u, a: 0 };
    }

    property real flickValue: 1
    SequentialAnimation on flickValue {
        running: gar.running && gar.lit
        loops: Animation.Infinite
        PauseAnimation { duration: 1700 }
        NumberAnimation { to: 0.1; duration: 50 }
        PauseAnimation { duration: 80 }
        NumberAnimation { to: 1; duration: 40 }
        PauseAnimation { duration: 260 }
        NumberAnimation { to: 0.25; duration: 40 }
        NumberAnimation { to: 1; duration: 60 }
        PauseAnimation { duration: 3100 }
    }

    readonly property color wireColor: Qt.darker(Festive.green, 2.6)
    readonly property var bulbPalette: [
        Festive.red, Festive.gold, Festive.green, Festive.blue,
        Qt.tint(Festive.red, Qt.rgba(Festive.blue.r, Festive.blue.g, Festive.blue.b, 0.4)),
        Qt.tint(Festive.red, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.55)),
        Festive.cream
    ]

    readonly property var bulbs: {
        let out = [];
        if (span <= 0) return out;
        let r = Festive.rng(2412);
        let x = hx(wireHooks[0]) + 6 * u;
        let end = hx(wireHooks[wireHooks.length - 1]) - 3 * u;
        let birdX = hx(birdF), stockX = hx(stockingF);
        let last = -1, k = 0;
        while (x < end) {
            if (Math.abs(x - birdX) > 6 * u && Math.abs(x - stockX) > 5 * u) {
                let ci;
                do { ci = Math.floor(r() * bulbPalette.length); } while (ci === last);
                last = ci;
                let p = swag(wireHooks, wireSags, wireHookY, x);
                out.push({
                    x: x, y: p.y,
                    tilt: p.a * 180 / Math.PI * 0.8 + (r() - 0.5) * 18,
                    c: bulbPalette[ci],
                    period: 700 + Math.floor(r() * 1600),
                    burnt: k === 9,
                    flicker: k === 4 || k === 17,
                    mini: r() < 0.18
                });
                k++;
            }
            x += u * (16 + r() * 8);
        }
        return out;
    }

    component C9: Item {
        id: b
        property real u: 1
        property color c: "red"
        property bool on: false
        property bool burnt: false
        property bool mini: false
        property int period: 1200
        property bool running: false
        property real pulse: 1
        property real flick: 1
        readonly property real g: on && !burnt ? pulse * flick : 0
        width: (mini ? 3.4 : 4.4) * u
        height: (mini ? 6.2 : 8.4) * u

        SequentialAnimation on pulse {
            running: b.running && b.on && !b.burnt
            loops: Animation.Infinite
            NumberAnimation { to: 0.45; duration: b.period; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: b.period; easing.type: Easing.InOutSine }
        }

        Rectangle {
            anchors.centerIn: glass
            width: b.width * 3.8
            height: width
            radius: width / 2
            color: b.c
            opacity: 0.15 * b.g
            visible: b.on && !b.burnt
        }

        Rectangle {
            anchors.centerIn: glass
            width: b.width * 2.1
            height: width
            radius: width / 2
            color: b.c
            opacity: 0.32 * b.g
            visible: b.on && !b.burnt
        }

        Rectangle {
            id: glass
            y: socket.height - 0.5 * b.u
            width: b.width
            height: b.height - y
            radius: width / 2
            color: b.burnt ? Qt.tint(Qt.darker(b.c, 2.4), Qt.rgba(0.2, 0.2, 0.2, 0.5))
                 : (b.on ? Qt.lighter(b.c, 0.75 + 0.45 * b.g) : Qt.tint(Qt.darker(b.c, 1.7), Qt.rgba(0.45, 0.47, 0.5, 0.5)))

            Rectangle {
                x: parent.width * 0.2
                y: parent.height * 0.14
                width: parent.width * 0.28
                height: parent.height * 0.36
                radius: width / 2
                color: "white"
                opacity: b.burnt ? 0.18 : 0.3 + 0.4 * b.g
            }

            Rectangle {
                visible: b.burnt
                anchors.centerIn: parent
                width: parent.width * 0.36
                height: width
                radius: width / 2
                color: Qt.rgba(0, 0, 0, 0.45)
            }
        }

        Rectangle {
            id: socket
            x: (b.width - width) / 2
            width: b.width * 0.74
            height: 2.6 * b.u
            radius: 0.6 * b.u
            color: gar.wireColor
            border.width: Math.max(0.5, 0.35 * b.u)
            border.color: Qt.lighter(gar.wireColor, 1.6)
        }
    }

    Canvas {
        id: icicles
        width: gar.stableWidth
        height: 12 * gar.u
        property color ice: Festive.snow
        property color shade: Festive.snowShade
        onWidthChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (gar.span <= 0) return;
            let u = gar.u;
            let r = Festive.rng(808);
            let clusters = [0.09, 0.215, 0.43, 0.56, 0.72, 0.87];
            for (let c = 0; c < clusters.length; c++) {
                let cx = gar.hx(clusters[c]);
                let n = 2 + Math.floor(r() * 4);
                ctx.fillStyle = Qt.rgba(ice.r, ice.g, ice.b, 0.55);
                ctx.beginPath();
                ctx.ellipse(cx - n * 1.6 * u, -1.2 * u, n * 3.2 * u, 2.6 * u);
                ctx.fill();
                for (let i = 0; i < n; i++) {
                    let ix = cx + (i - (n - 1) / 2) * 2.4 * u + (r() - 0.5) * u;
                    let len = (2.5 + r() * 6.5) * u;
                    let w = (0.7 + r() * 0.6) * u;
                    let g = ctx.createLinearGradient(0, 0, 0, len);
                    g.addColorStop(0, Qt.rgba(1, 1, 1, 0.85));
                    g.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.12));
                    ctx.beginPath();
                    ctx.moveTo(ix - w, 0);
                    ctx.quadraticCurveTo(ix - w * 0.2, len * 0.6, ix + w * 0.1, len);
                    ctx.quadraticCurveTo(ix + w * 0.4, len * 0.5, ix + w, 0);
                    ctx.closePath();
                    ctx.fillStyle = g;
                    ctx.fill();
                    if (r() < 0.35) {
                        ctx.beginPath();
                        ctx.arc(ix + w * 0.1, len + 0.9 * u, 0.45 * u, 0, Math.PI * 2);
                        ctx.fillStyle = Qt.rgba(1, 1, 1, 0.6);
                        ctx.fill();
                    }
                }
            }
        }
    }

    Canvas {
        id: fairyWire
        width: gar.stableWidth
        height: 16 * gar.u
        onWidthChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (gar.span <= 0) return;
            let u = gar.u;
            let hooks = gar.fairyHooks, sags = gar.fairySags, hy = gar.fairyHookY;
            ctx.strokeStyle = Qt.rgba(0.72, 0.5, 0.32, 0.55);
            ctx.lineWidth = Math.max(0.6, 0.45 * u);
            ctx.beginPath();
            for (let x = gar.hx(0); x <= gar.hx(1); x += 3 * u) {
                let p = gar.swag(hooks, sags, hy, x);
                if (x === gar.hx(0)) ctx.moveTo(x, p.y); else ctx.lineTo(x, p.y);
            }
            ctx.stroke();
        }
    }

    Canvas {
        id: fairy
        width: gar.stableWidth
        height: 16 * gar.u
        property real phase: 0
        property bool lit: gar.lit
        property color warm: Qt.tint(Festive.cream, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.35))
        property var pts: []
        readonly property string warmRgb: "rgb(" + Math.round(warm.r * 255) + "," + Math.round(warm.g * 255) + "," + Math.round(warm.b * 255) + ")"

        function rebuildPts() {
            let list = [];
            if (gar.span > 0) {
                let u = gar.u;
                let hooks = gar.fairyHooks, sags = gar.fairySags, hy = gar.fairyHookY;
                let endX = gar.hx(1);
                let step = 5.2 * u;
                for (let x = gar.hx(0) + 2 * u; x < endX; x += step) {
                    let p = gar.swag(hooks, sags, hy, x);
                    list.push(x, p.y + 0.4 * u);
                }
            }
            pts = list;
            requestPaint();
        }

        Timer {
            interval: 150
            repeat: true
            running: gar.running
            onTriggered: { fairy.phase = (fairy.phase + 0.06) % 1; fairy.requestPaint(); }
        }
        onLitChanged: requestPaint()
        onWidthChanged: rebuildPts()
        Component.onCompleted: rebuildPts()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let list = fairy.pts;
            let len = list.length;
            if (len === 0) return;
            let u = gar.u;
            let twoPi = Math.PI * 2;
            if (lit) {
                let basePhase = phase * twoPi * 3;
                let rGlow = 2.3 * u;
                let rCore = 0.75 * u;
                ctx.fillStyle = fairy.warmRgb;
                for (let k = 0, i = 0; k < len; k += 2, i++) {
                    let bri = 0.3 + 0.7 * (0.5 + 0.5 * Math.sin(basePhase - i * 0.55 + (i % 7) * 0.9));
                    ctx.globalAlpha = 0.22 * bri;
                    ctx.beginPath();
                    ctx.arc(list[k], list[k + 1], rGlow, 0, twoPi);
                    ctx.fill();
                }
                ctx.fillStyle = "#fff7e0";
                for (let k = 0, i = 0; k < len; k += 2, i++) {
                    let bri = 0.3 + 0.7 * (0.5 + 0.5 * Math.sin(basePhase - i * 0.55 + (i % 7) * 0.9));
                    ctx.globalAlpha = 0.35 + 0.65 * bri;
                    ctx.beginPath();
                    ctx.arc(list[k], list[k + 1], rCore, 0, twoPi);
                    ctx.fill();
                }
                ctx.globalAlpha = 1.0;
            } else {
                let rOff = 0.65 * u;
                ctx.fillStyle = "rgba(217,199,168,0.4)";
                ctx.beginPath();
                for (let k = 0; k < len; k += 2) {
                    ctx.moveTo(list[k] + rOff, list[k + 1]);
                    ctx.arc(list[k], list[k + 1], rOff, 0, twoPi);
                }
                ctx.fill();
            }
        }
    }

    Canvas {
        id: strands
        width: gar.stableWidth
        height: 24 * gar.u
        property color gold: Festive.gold
        property color red: Festive.red
        property color green: Festive.green
        property color blue: Festive.blue
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        property color cream: Festive.cream
        onWidthChanged: requestPaint()
        onGoldChanged: requestPaint()
        onRedChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (gar.span <= 0) return;
            let u = gar.u;
            let r = Festive.rng(1993);
            ctx.lineCap = "round";

            let tinselColors = [gold, red, gold, shade, green, gold, red, shade];
            let th = gar.tinselHooks, ts = gar.tinselSags, thy = gar.tinselHookY;
            for (let i = 0; i < th.length - 1; i++) {
                let a = gar.hx(th[i]), b = gar.hx(th[i + 1]);
                let col = tinselColors[i % tinselColors.length];
                let light = Qt.lighter(col, 1.45), dark = Qt.darker(col, 1.6);
                let groups = [[], [], []], glints = [], clumps = [];
                for (let x = a; x <= b; x += 0.7 * u) {
                    let p = gar.swag(th, ts, thy, Math.min(x, b - 0.01));
                    for (let k = 0; k < 2; k++) {
                        let ang = r() * Math.PI * 2;
                        let len = (1.6 + r() * 1.9) * u;
                        let pick = r();
                        groups[pick < 0.3 ? 0 : (pick < 0.75 ? 1 : 2)].push([x, p.y, x + Math.cos(ang) * len, p.y + Math.sin(ang) * len * 0.8]);
                    }
                    if (r() < 0.05) glints.push([x + (r() - 0.5) * 2 * u, p.y + (r() - 0.5) * 2 * u]);
                    if (r() < 0.022) clumps.push([x, p.y, (0.9 + r() * 0.7) * u]);
                }
                let tones = [light, col, dark];
                ctx.lineWidth = Math.max(0.5, 0.5 * u);
                for (let g = 0; g < 3; g++) {
                    ctx.strokeStyle = tones[g];
                    ctx.beginPath();
                    for (let q = 0; q < groups[g].length; q++) {
                        let sg = groups[g][q];
                        ctx.moveTo(sg[0], sg[1]);
                        ctx.lineTo(sg[2], sg[3]);
                    }
                    ctx.stroke();
                }
                ctx.fillStyle = "white";
                ctx.globalAlpha = 0.9;
                ctx.beginPath();
                for (let q = 0; q < glints.length; q++) {
                    ctx.moveTo(glints[q][0] + 0.4 * u, glints[q][1]);
                    ctx.arc(glints[q][0], glints[q][1], 0.4 * u, 0, Math.PI * 2);
                }
                ctx.fill();
                ctx.globalAlpha = 1;
                ctx.fillStyle = snow;
                for (let q = 0; q < clumps.length; q++) {
                    let c = clumps[q];
                    ctx.beginPath();
                    ctx.arc(c[0], c[1] - 1.4 * u, c[2], Math.PI, 0);
                    ctx.ellipse(c[0] - 1.6 * u, c[1] - 1.8 * u, 3.2 * u, 1.8 * u);
                    ctx.fill();
                }
            }

            let pa = gar.hx(0.60), pb = gar.hx(0.79);
            let pSag = 12 * u, phy = 3.5 * u;
            function pop(x) { let t = (x - pa) / (pb - pa); return { y: phy + pSag * 4 * t * (1 - t) }; }
            ctx.strokeStyle = Qt.rgba(cream.r, cream.g, cream.b, 0.5);
            ctx.lineWidth = Math.max(0.5, 0.35 * u);
            ctx.beginPath();
            for (let x = pa; x <= pb; x += 2 * u) { let p = pop(x); if (x === pa) ctx.moveTo(x, p.y); else ctx.lineTo(x, p.y); }
            ctx.stroke();
            let pattern = r();
            for (let x = pa + 1.5 * u; x < pb - u; x += 2.1 * u) {
                let p = pop(x);
                pattern = r();
                if (pattern < 0.28) {
                    let rg = ctx.createRadialGradient(x - 0.4 * u, p.y - 0.4 * u, 0.1 * u, x, p.y, 1.2 * u);
                    rg.addColorStop(0, Qt.lighter(red, 1.4));
                    rg.addColorStop(1, Qt.darker(red, 1.5));
                    ctx.fillStyle = rg;
                    ctx.beginPath();
                    ctx.arc(x, p.y, 1.15 * u, 0, Math.PI * 2);
                    ctx.fill();
                } else {
                    for (let q = 0; q < 3; q++) {
                        ctx.fillStyle = q === 2 ? Qt.rgba(0.93, 0.86, 0.68, 1) : cream;
                        ctx.beginPath();
                        ctx.arc(x + (r() - 0.5) * 1.4 * u, p.y + (r() - 0.5) * 1.4 * u, (0.6 + r() * 0.45) * u, 0, Math.PI * 2);
                        ctx.fill();
                    }
                }
            }

            let ca = gar.hx(0.045), cb = gar.hx(0.14);
            let cSag = 9 * u, chy = 3 * u;
            let linkColors = [red, gold, green, cream, red, blue, gold, green, red, cream, blue];
            let li = 0;
            for (let x = ca + 1.5 * u; x < cb - u; x += 2.6 * u) {
                let t = (x - ca) / (cb - ca);
                let y = chy + cSag * 4 * t * (1 - t);
                let ang = Math.atan2(cSag * 4 * (1 - 2 * t), cb - ca);
                ctx.save();
                ctx.translate(x, y);
                ctx.rotate(ang);
                let col = linkColors[li % linkColors.length];
                ctx.strokeStyle = col;
                if (li % 2 === 0) {
                    ctx.lineWidth = Math.max(0.6, 0.7 * u);
                    ctx.beginPath();
                    ctx.ellipse(-1.9 * u, -1.1 * u, 3.8 * u, 2.2 * u);
                    ctx.stroke();
                } else {
                    ctx.fillStyle = Qt.darker(col, 1.25);
                    ctx.fillRect(-1.9 * u, -0.45 * u, 3.8 * u, 0.9 * u);
                }
                ctx.restore();
                li++;
            }

            let wh = gar.wireHooks, ws = gar.wireSags, why = gar.wireHookY;
            ctx.strokeStyle = gar.wireColor;
            ctx.lineWidth = Math.max(0.8, 0.9 * u);
            ctx.beginPath();
            let first = true;
            for (let x = gar.hx(wh[0]); x <= gar.hx(wh[wh.length - 1]); x += 2 * u) {
                let p = gar.swag(wh, ws, why, x);
                if (first) { ctx.moveTo(x, p.y); first = false; } else ctx.lineTo(x, p.y);
            }
            ctx.stroke();
            ctx.strokeStyle = Qt.lighter(gar.wireColor, 1.5);
            ctx.lineWidth = Math.max(0.4, 0.3 * u);
            ctx.stroke();

            function caneAt(x, y) {
                let pts = [[x + 1.6 * u, y + 0.2 * u], [x + 1.9 * u, y - 0.9 * u], [x + 1.1 * u, y - 1.7 * u], [x, y - 1.6 * u], [x - 0.5 * u, y - 0.6 * u], [x - 0.5 * u, y + 2 * u], [x - 0.5 * u, y + 4.5 * u], [x - 0.5 * u, y + 7 * u]];
                ctx.lineWidth = 1.3 * u;
                ctx.strokeStyle = cream;
                ctx.beginPath();
                ctx.moveTo(pts[0][0], pts[0][1]);
                for (let i = 1; i < pts.length; i++) ctx.lineTo(pts[i][0], pts[i][1]);
                ctx.stroke();
                ctx.strokeStyle = red;
                ctx.lineWidth = 1.3 * u;
                for (let i = 0; i < pts.length - 1; i++) {
                    let a = pts[i], b = pts[i + 1];
                    for (let s = 0; s < 2; s++) {
                        let t0 = s * 0.5, t1 = t0 + 0.24;
                        ctx.beginPath();
                        ctx.moveTo(a[0] + (b[0] - a[0]) * t0, a[1] + (b[1] - a[1]) * t0);
                        ctx.lineTo(a[0] + (b[0] - a[0]) * t1, a[1] + (b[1] - a[1]) * t1);
                        ctx.stroke();
                    }
                }
            }
            let cx = gar.hx(0.555);
            caneAt(cx, gar.swag(th, ts, thy, cx).y);

            function bow(x, y, col, tails) {
                ctx.save();
                ctx.translate(x, y);
                ctx.scale(u, u);
                if (tails) {
                    ctx.fillStyle = Qt.darker(col, 1.3);
                    ctx.beginPath();
                    ctx.moveTo(-0.5, 0.5); ctx.lineTo(-2.6, 7.5); ctx.lineTo(-1.2, 6.6); ctx.lineTo(-0.3, 8); ctx.lineTo(0, 1);
                    ctx.moveTo(0.5, 0.5); ctx.lineTo(2.2, 6.2); ctx.lineTo(1.0, 5.6); ctx.lineTo(0.4, 6.8); ctx.lineTo(0, 1);
                    ctx.fill();
                }
                ctx.fillStyle = col;
                ctx.beginPath();
                ctx.moveTo(0, 0); ctx.bezierCurveTo(-2, -3.4, -5.6, -2.4, -4.6, 0.6); ctx.bezierCurveTo(-4, 2.2, -1.5, 1.3, 0, 0);
                ctx.moveTo(0, 0); ctx.bezierCurveTo(2, -3.4, 5.6, -2.4, 4.6, 0.6); ctx.bezierCurveTo(4, 2.2, 1.5, 1.3, 0, 0);
                ctx.fill();
                ctx.strokeStyle = Qt.darker(col, 1.7);
                ctx.lineWidth = 0.45;
                ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(-3.2, -0.6); ctx.quadraticCurveTo(-2, -1.6, -0.8, -0.4);
                ctx.moveTo(3.2, -0.6); ctx.quadraticCurveTo(2, -1.6, 0.8, -0.4);
                ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.3);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(0, 0, 1.2, 0, Math.PI * 2);
                ctx.fillStyle = Qt.lighter(col, 1.15);
                ctx.fill();
                ctx.restore();
            }

            function pinecone(x, y, ang) {
                ctx.save();
                ctx.translate(x, y);
                ctx.rotate(ang);
                ctx.scale(u, u);
                ctx.fillStyle = "#5b3b22";
                ctx.beginPath();
                ctx.ellipse(-1.6, 0, 3.2, 5.4);
                ctx.fill();
                ctx.strokeStyle = "#8a6038";
                ctx.lineWidth = 0.45;
                for (let row = 0; row < 4; row++) {
                    for (let k = -1; k <= 1; k++) {
                        ctx.beginPath();
                        ctx.arc(k * 0.9 + (row % 2) * 0.45, 1 + row * 1.15, 0.7, 0, Math.PI);
                        ctx.stroke();
                    }
                }
                ctx.fillStyle = snow;
                ctx.beginPath();
                ctx.ellipse(-1.4, -0.3, 2.8, 1.3);
                ctx.fill();
                ctx.restore();
            }

            function mistletoe(x, y) {
                ctx.save();
                ctx.translate(x, y);
                ctx.scale(u, u);
                let leaf = Qt.lighter(green, 1.3);
                function lf(ang) {
                    ctx.save();
                    ctx.rotate(ang);
                    ctx.beginPath();
                    ctx.moveTo(0, 0);
                    ctx.quadraticCurveTo(1.6, 2.5, 0.3, 6);
                    ctx.quadraticCurveTo(-1.4, 2.6, 0, 0);
                    ctx.fillStyle = leaf;
                    ctx.fill();
                    ctx.strokeStyle = Qt.darker(leaf, 1.6);
                    ctx.lineWidth = 0.35;
                    ctx.stroke();
                    ctx.restore();
                }
                ctx.strokeStyle = "#7a5a34";
                ctx.lineWidth = 0.5;
                ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(0, 2.4); ctx.stroke();
                lf(0.55); lf(-0.5); lf(0.1);
                let berries = [[-0.6, 2.9], [0.8, 3.2], [0.1, 3.9]];
                for (let i = 0; i < berries.length; i++) {
                    ctx.beginPath();
                    ctx.arc(berries[i][0], berries[i][1], 0.85, 0, Math.PI * 2);
                    ctx.fillStyle = "#f4f1e6";
                    ctx.fill();
                    ctx.beginPath();
                    ctx.arc(berries[i][0] - 0.25, berries[i][1] - 0.25, 0.25, 0, Math.PI * 2);
                    ctx.fillStyle = "white";
                    ctx.fill();
                }
                ctx.restore();
                bow(x, y - 0.4 * u, red, false);
            }

            let hookY = thy * u;
            bow(gar.hx(th[1]), hookY, red, true);
            pinecone(gar.hx(th[2]), hookY + 2.6 * u, 0.15);
            mistletoe(gar.hx(th[3]), hookY);
            bow(gar.hx(th[4]), hookY, gold, true);
            bow(gar.hx(th[5]), hookY, green, false);
            pinecone(gar.hx(th[6]), hookY + 2.6 * u, -0.2);
            bow(gar.hx(th[7]), hookY, Qt.darker(red, 1.3), true);

            for (let i = 0; i < wh.length; i++) {
                let x = gar.hx(wh[i]);
                ctx.beginPath();
                ctx.arc(x, why * u, 0.8 * u, 0, Math.PI * 2);
                ctx.fillStyle = "#b8a37a";
                ctx.fill();
            }
        }
    }

    Repeater {
        model: gar.bulbs
        delegate: C9 {
            required property var modelData
            u: gar.u
            x: modelData.x - width / 2
            y: modelData.y - 0.6 * gar.u
            rotation: modelData.tilt
            transformOrigin: Item.Top
            c: modelData.c
            period: modelData.period
            burnt: modelData.burnt
            flick: modelData.flicker ? gar.flickValue : 1
            mini: modelData.mini
            on: gar.lit
            running: gar.running
        }
    }

    Item {
        id: bauble
        readonly property real bx: gar.hx(gar.baubleF)
        x: bx - width / 2
        y: gar.swag(gar.tinselHooks, gar.tinselSags, gar.tinselHookY, bx).y
        width: 7 * gar.u
        height: 13 * gar.u
        transformOrigin: Item.Top
        property real sway: 0
        rotation: sway * 6
        SequentialAnimation on sway {
            running: gar.running
            loops: Animation.Infinite
            NumberAnimation { to: 1; duration: 1500; easing.type: Easing.InOutSine }
            NumberAnimation { to: -1; duration: 1500; easing.type: Easing.InOutSine }
        }

        Canvas {
            anchors.fill: parent
            property color glass: Festive.blue
            property color gold: Festive.gold
            onGlassChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let u = gar.u;
                ctx.scale(u, u);
                ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.55);
                ctx.lineWidth = 0.35;
                ctx.beginPath(); ctx.moveTo(3.5, 0); ctx.lineTo(3.5, 4.4); ctx.stroke();
                ctx.fillStyle = gold;
                ctx.fillRect(2.5, 4.2, 2, 1.4);
                ctx.fillStyle = Qt.darker(gold, 1.4);
                ctx.fillRect(2.5, 5.2, 2, 0.4);
                let rg = ctx.createRadialGradient(2.4, 7.4, 0.3, 3.5, 8.8, 3.4);
                rg.addColorStop(0, Qt.lighter(glass, 1.6));
                rg.addColorStop(0.55, glass);
                rg.addColorStop(1, Qt.darker(glass, 2.0));
                ctx.fillStyle = rg;
                ctx.beginPath();
                ctx.arc(3.5, 8.9, 3.3, 0, Math.PI * 2);
                ctx.fill();
                ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.85);
                ctx.lineWidth = 0.3;
                for (let k = 0; k < 3; k++) {
                    let a = k * Math.PI / 3;
                    ctx.beginPath();
                    ctx.moveTo(3.5 - Math.cos(a) * 1.3, 9.1 - Math.sin(a) * 1.3);
                    ctx.lineTo(3.5 + Math.cos(a) * 1.3, 9.1 + Math.sin(a) * 1.3);
                    ctx.stroke();
                }
                ctx.fillStyle = Qt.rgba(1, 1, 1, 0.7);
                ctx.beginPath();
                ctx.ellipse(1.4, 6.6, 1.2, 1.7);
                ctx.fill();
            }
        }
    }

    Item {
        id: stocking
        readonly property real sx: gar.hx(gar.stockingF)
        x: sx - 2 * gar.u
        y: gar.wireHookY * gar.u
        width: 9 * gar.u
        height: 13 * gar.u
        transformOrigin: Item.TopLeft
        property real sway: 0
        rotation: sway * 3
        SequentialAnimation on sway {
            running: gar.running
            loops: Animation.Infinite
            NumberAnimation { to: 1; duration: 2300; easing.type: Easing.InOutSine }
            NumberAnimation { to: -1; duration: 2300; easing.type: Easing.InOutSine }
        }

        Canvas {
            anchors.fill: parent
            property color red: Festive.red
            property color green: Festive.green
            property color gold: Festive.gold
            onRedChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let u = gar.u;
                ctx.scale(u, u);
                ctx.strokeStyle = gold;
                ctx.lineWidth = 0.4;
                ctx.beginPath(); ctx.moveTo(2, 0); ctx.lineTo(2.6, 1.6); ctx.stroke();
                ctx.beginPath();
                ctx.moveTo(1, 3);
                ctx.lineTo(5.4, 3);
                ctx.lineTo(5.4, 8.6);
                ctx.quadraticCurveTo(8.6, 9, 8.4, 11);
                ctx.quadraticCurveTo(8, 12.6, 5, 12.2);
                ctx.lineTo(2.6, 11.6);
                ctx.quadraticCurveTo(1, 11, 1, 9.4);
                ctx.closePath();
                let g = ctx.createLinearGradient(1, 0, 8, 0);
                g.addColorStop(0, Qt.lighter(red, 1.15));
                g.addColorStop(1, Qt.darker(red, 1.4));
                ctx.fillStyle = g;
                ctx.fill();
                ctx.fillStyle = green;
                ctx.beginPath();
                ctx.moveTo(6.6, 9.2); ctx.quadraticCurveTo(8.7, 9.6, 8.4, 11); ctx.quadraticCurveTo(8.1, 12.4, 6.4, 12.3); ctx.quadraticCurveTo(7.4, 10.8, 6.6, 9.2);
                ctx.fill();
                ctx.beginPath();
                ctx.moveTo(1, 9.6); ctx.quadraticCurveTo(1.1, 11.2, 2.8, 11.7); ctx.lineTo(3, 10.4); ctx.closePath();
                ctx.fill();
                ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.7);
                ctx.lineWidth = 0.3;
                ctx.beginPath();
                for (let i = 0; i < 4; i++) { ctx.moveTo(1.8 + i * 1.0, 5.6); ctx.lineTo(2.3 + i * 1.0, 6.2); ctx.lineTo(2.8 + i * 1.0, 5.6); }
                ctx.stroke();
                ctx.fillStyle = gold;
                ctx.beginPath();
                ctx.arc(3.2, 8.2, 0.55, 0, Math.PI * 2);
                ctx.fill();
                ctx.fillStyle = Festive.cream;
                for (let i = 0; i < 7; i++) {
                    ctx.beginPath();
                    ctx.arc(0.9 + i * 0.8, 3.2 + (i % 2) * 0.3, 1.15, 0, Math.PI * 2);
                    ctx.fill();
                }
                ctx.fillRect(0.6, 1.9, 5.2, 1.6);
            }
        }
    }

    Item {
        id: bird
        readonly property real bx: gar.hx(gar.birdF)
        readonly property real k: 1.4
        width: 11 * k * gar.u
        height: 9 * k * gar.u
        x: bx - width / 2
        y: gar.swag(gar.tinselHooks, gar.tinselSags, gar.tinselHookY, bx).y - height + 1.2 * gar.u + hop
        property real hop: 0
        property real tilt: 0
        rotation: tilt
        transformOrigin: Item.Bottom

        SequentialAnimation {
            running: gar.running
            loops: Animation.Infinite
            PauseAnimation { duration: 2400 }
            NumberAnimation { target: bird; property: "tilt"; to: -12; duration: 180; easing.type: Easing.OutQuad }
            PauseAnimation { duration: 900 }
            NumberAnimation { target: bird; property: "tilt"; to: 4; duration: 160; easing.type: Easing.OutQuad }
            PauseAnimation { duration: 1500 }
            NumberAnimation { target: bird; property: "hop"; to: -2.2 * gar.u; duration: 140; easing.type: Easing.OutQuad }
            NumberAnimation { target: bird; property: "hop"; to: 0; duration: 160; easing.type: Easing.InQuad }
            NumberAnimation { target: bird; property: "tilt"; to: 0; duration: 200 }
            PauseAnimation { duration: 3200 }
        }

        Canvas {
            anchors.fill: parent
            property color breast: Qt.tint(Festive.red, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.45))
            onBreastChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let u = gar.u * bird.k;
                ctx.scale(u, u);
                ctx.fillStyle = "#5a3e2a";
                ctx.beginPath();
                ctx.moveTo(7.6, 5.2); ctx.lineTo(10.8, 3.6); ctx.lineTo(10.6, 5.2); ctx.closePath();
                ctx.fill();
                let g = ctx.createLinearGradient(0, 1, 0, 8);
                g.addColorStop(0, "#a07250");
                g.addColorStop(1, "#6e4a30");
                ctx.fillStyle = g;
                ctx.beginPath();
                ctx.ellipse(2.4, 2.6, 6.6, 5.4);
                ctx.fill();
                ctx.beginPath();
                ctx.arc(3.4, 3.0, 2.2, 0, Math.PI * 2);
                ctx.fill();
                ctx.fillStyle = breast;
                ctx.beginPath();
                ctx.ellipse(2.3, 3.4, 3.4, 3.6);
                ctx.fill();
                ctx.fillStyle = "#f1ebe0";
                ctx.beginPath();
                ctx.ellipse(3.4, 6.0, 3.2, 2.0);
                ctx.fill();
                ctx.fillStyle = "#5c3f29";
                ctx.beginPath();
                ctx.ellipse(5.2, 3.8, 3.6, 2.4);
                ctx.fill();
                ctx.fillStyle = "#e2a23a";
                ctx.beginPath();
                ctx.moveTo(1.4, 2.6); ctx.lineTo(0.1, 3.2); ctx.lineTo(1.4, 3.5); ctx.closePath();
                ctx.fill();
                ctx.fillStyle = "#111";
                ctx.beginPath();
                ctx.arc(2.7, 2.5, 0.45, 0, Math.PI * 2);
                ctx.fill();
                ctx.fillStyle = "white";
                ctx.beginPath();
                ctx.arc(2.55, 2.35, 0.15, 0, Math.PI * 2);
                ctx.fill();
                ctx.strokeStyle = "#c58a3a";
                ctx.lineWidth = 0.4;
                ctx.beginPath();
                ctx.moveTo(4.2, 7.6); ctx.lineTo(4.0, 8.6);
                ctx.moveTo(5.4, 7.6); ctx.lineTo(5.4, 8.6);
                ctx.stroke();
            }
        }
    }
}
