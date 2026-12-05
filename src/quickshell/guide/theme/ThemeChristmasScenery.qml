import QtQuick
import QtQuick.Particles
import "../../"

Item {
    id: sc

    property real u: 1
    property bool lit: false
    property bool running: false
    property real radius: 0

    property real stableWidth: 0
    onWidthChanged: {
        if (stableWidth <= 0) stableWidth = width;
        else widthSettle.restart();
    }
    Timer {
        id: widthSettle
        interval: 150
        onTriggered: sc.stableWidth = sc.width
    }

    readonly property var groundPts: [[0, 10], [40, 9], [90, 7.5], [140, 6.5], [190, 8], [240, 7], [300, 6], [360, 5], [460, 4], [100000, 4]]
    function groundDy(dx) {
        let p = groundPts;
        for (let i = 0; i < p.length - 1; i++) {
            if (dx >= p[i][0] && dx <= p[i + 1][0]) {
                let t = (dx - p[i][0]) / (p[i + 1][0] - p[i][0]);
                return p[i][1] + (p[i + 1][1] - p[i][1]) * t + 0.4 * Math.sin(dx * 0.09) + 4.5 * Math.exp(-Math.pow((width / u - dx) / 40, 2));
            }
        }
        return 4;
    }
    property real smoke: 0
    NumberAnimation on smoke {
        running: sc.running
        from: 0
        to: 1
        duration: 4200
        loops: Animation.Infinite
    }

    function px(dx) { return width - dx * u; }
    function py(dy) { return height - dy * u; }

    readonly property real treeDx: 100
    readonly property real treeH: 50
    readonly property real treeW: 34
    readonly property real cabinBase: py(groundDy(188))
    readonly property real lanternBase: py(groundDy(228))

    readonly property var treeLights: {
        let out = [];
        let r = Festive.rng(4242);
        let rows = [[0.12, 5], [0.28, 4], [0.44, 4], [0.6, 3], [0.75, 2]];
        let palette = [Festive.gold, Festive.red, Festive.blue, Festive.cream, Festive.green];
        let k = 0;
        for (let i = 0; i < rows.length; i++) {
            let f = rows[i][0], n = rows[i][1];
            let half = treeW / 2 * (1 - f * 0.92) * 0.78;
            for (let j = 0; j < n; j++) {
                let s = n === 1 ? 0.5 : j / (n - 1);
                let ox = -half + 2 * half * s + (r() - 0.5) * 2;
                out.push({ ox: ox, oy: treeH * f + ox * 0.12 + (r() - 0.5) * 1.6, c: palette[k % palette.length], period: 500 + Math.floor(r() * 1500) });
                k++;
            }
        }
        return out;
    }

    Canvas {
        id: moon
        readonly property real r: 5 * sc.u
        width: r * 6
        height: width
        x: sc.px(332) - width / 2
        y: 27 * sc.u - height / 2
        property color cream: Festive.cream
        property bool lit: sc.lit
        onLitChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let cx = width / 2, cy = height / 2, r = moon.r;
            let halo = ctx.createRadialGradient(cx, cy, r * 0.8, cx, cy, r * 3);
            halo.addColorStop(0, Qt.rgba(cream.r, cream.g, cream.b, lit ? 0.22 : 0.1));
            halo.addColorStop(1, Qt.rgba(cream.r, cream.g, cream.b, 0));
            ctx.fillStyle = halo;
            ctx.fillRect(0, 0, width, height);
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2);
            ctx.fillStyle = Qt.rgba(cream.r, cream.g, cream.b, 0.95);
            ctx.fill();
            ctx.fillStyle = Qt.rgba(0.75, 0.72, 0.62, 0.35);
            let craters = [[-1.6, -1.2, 0.9], [-2.4, 1.6, 0.6], [-0.6, 2.4, 0.45]];
            for (let i = 0; i < craters.length; i++) {
                ctx.beginPath();
                ctx.arc(cx + craters[i][0] * sc.u, cy + craters[i][1] * sc.u, craters[i][2] * sc.u, 0, Math.PI * 2);
                ctx.fill();
            }
            ctx.globalCompositeOperation = "destination-out";
            ctx.beginPath();
            ctx.arc(cx + r * 0.62, cy - r * 0.28, r * 0.88, 0, Math.PI * 2);
            ctx.fill();
        }
    }

    Repeater {
        model: [[262, 26, 2.6, 1900], [288, 33, 1.8, 1300], [356, 20, 2.2, 2300], [376, 35, 1.6, 1100], [404, 26, 2.8, 1700], [226, 30, 1.6, 2600], [440, 37, 1.4, 1500], [318, 18, 1.5, 2000], [470, 22, 1.8, 2800], [196, 22, 1.3, 1200]]
        delegate: Item {
            id: twinkleStar
            required property var modelData
            readonly property real sz: modelData[2] * sc.u
            x: sc.px(modelData[0]) - sz * 1.5
            y: modelData[1] * sc.u - sz * 1.5
            width: sz * 3
            height: width
            property real tw: 0.5
            opacity: sc.lit ? 0.3 + 0.6 * tw : 0.22
            SequentialAnimation on tw {
                running: sc.running
                loops: Animation.Infinite
                NumberAnimation { to: 1; duration: twinkleStar.modelData[3]; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0; duration: twinkleStar.modelData[3]; easing.type: Easing.InOutSine }
            }
            Rectangle { anchors.centerIn: parent; width: parent.width; height: Math.max(1, 0.35 * sc.u); color: Festive.snow; radius: height / 2 }
            Rectangle { anchors.centerIn: parent; height: parent.height; width: Math.max(1, 0.35 * sc.u); color: Festive.snow; radius: width / 2 }
            Rectangle { anchors.centerIn: parent; width: twinkleStar.sz * 0.7; height: width; radius: width / 2; color: Festive.snow }
        }
    }

    Item {
        id: shootingStar
        property real t: 0
        visible: sc.running && t > 0 && t < 1
        x: sc.px(250 + 120 * t)
        y: (12 + 10 * t) * sc.u
        width: 16 * sc.u
        height: Math.max(1, 0.7 * sc.u)
        rotation: 180 + Math.atan2(10, 120) * 180 / Math.PI
        transformOrigin: Item.Left
        opacity: Math.sin(t * Math.PI)
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Festive.snow }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
        SequentialAnimation on t {
            running: sc.running
            loops: Animation.Infinite
            PropertyAction { value: 0 }
            PauseAnimation { duration: 9500 }
            NumberAnimation { from: 0; to: 1; duration: 900; easing.type: Easing.InQuad }
            PropertyAction { value: 0 }
            PauseAnimation { duration: 14000 }
        }
    }

    Canvas {
        id: land
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: sc.stableWidth
        property color pine: Festive.green
        property color red: Festive.red
        property color gold: Festive.gold
        property color blue: Festive.blue
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        property color cream: Festive.cream
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPineChanged: requestPaint()
        onRedChanged: requestPaint()
        property real radius: sc.radius
        onRadiusChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let W = width, H = height, u = sc.u;
            if (W <= 0 || H <= 0) return;
            function X(dx) { return W - dx * u; }
            function Y(dy) { return H - dy * u; }
            function gy(dx) { return Y(sc.groundDy(dx)); }
            let wood = "#6e4a2c", woodDark = "#4a301b", woodLight = "#a07448", iron = "#2a2a30";
            ctx.lineCap = "round";
            ctx.lineJoin = "round";

            function ridge(from, base, a1, f1, a2, f2, ph, col, alphaFar, alphaNear) {
                let g = ctx.createLinearGradient(X(from), 0, X(from - 180), 0);
                g.addColorStop(0, Qt.rgba(col.r, col.g, col.b, alphaFar));
                g.addColorStop(1, Qt.rgba(col.r, col.g, col.b, alphaNear));
                ctx.beginPath();
                ctx.moveTo(X(from), H);
                for (let dx = from; dx >= -4; dx -= 3) {
                    let dy = base + a1 * Math.sin(dx * f1 + ph) + a2 * Math.sin(dx * f2 + ph * 2);
                    ctx.lineTo(X(dx), Y(dy));
                }
                ctx.lineTo(W, H);
                ctx.closePath();
                ctx.fillStyle = g;
                ctx.fill();
            }
            ridge(480, 15, 6, 0.021, 3.5, 0.057, 1.3, shade, 0, 0.13);
            let farPine = Qt.darker(pine, 2.4);

            let rf = Festive.rng(91);
            for (let dx = 440; dx > 236; dx -= 4 + rf() * 7) {
                let base = 10 + 4.5 * Math.sin(dx * 0.03 + 1.3) + 2.5 * Math.sin(dx * 0.071 + 2.6);
                let h = 5 + rf() * 9 + (rf() < 0.15 ? 5 : 0);
                let fade = Math.min(1, (440 - dx) / 120);
                ctx.globalAlpha = 0.18 + 0.32 * fade;
                let x = X(dx), b = Y(base - 1.5);
                ctx.fillStyle = farPine;
                ctx.beginPath();
                ctx.moveTo(x, b - h * u);
                ctx.lineTo(x + h * 0.32 * u, b);
                ctx.lineTo(x - h * 0.32 * u, b);
                ctx.closePath();
                ctx.fill();
                ctx.fillStyle = shade;
                ctx.beginPath();
                ctx.moveTo(x, b - h * u);
                ctx.lineTo(x + h * 0.1 * u, b - h * 0.72 * u);
                ctx.lineTo(x - h * 0.1 * u, b - h * 0.72 * u);
                ctx.closePath();
                ctx.fill();
            }
            ctx.globalAlpha = 1;
            ridge(470, 10, 4.5, 0.03, 2.5, 0.071, 1.3, Qt.darker(pine, 2.8), 0, 0.55);

            function qp(a, c, b, t) {
                let m = 1 - t;
                return [m * m * a[0] + 2 * m * t * c[0] + t * t * b[0], m * m * a[1] + 2 * m * t * c[1] + t * t * b[1]];
            }

            function fir(cx, by, h, w, o) {
                let r = Festive.rng(o.seed);
                ctx.globalAlpha = o.alpha;
                let trunkH = h * 0.12;
                ctx.fillStyle = woodDark;
                ctx.fillRect(cx - h * 0.03, by - trunkH, h * 0.06, trunkH + u);
                let tiers = o.tiers;
                let body = h - trunkH * 0.5;
                let col = o.pine;
                for (let i = 0; i < tiers; i++) {
                    let f0 = i / tiers;
                    let b = by - trunkH * 0.5 - body * f0 * 0.92;
                    let t = i === tiers - 1 ? by - h : by - trunkH * 0.5 - body * Math.min(1, (i + 1.6) / tiers * 0.92);
                    let hw = w * 0.5 * Math.pow(1 - f0 * 0.9, 1.05) * (0.9 + r() * 0.2);
                    let ax = cx + o.lean * (by - t);
                    let bx = cx + o.lean * (by - b);
                    let droop = (b - t) * (0.1 + r() * 0.12);
                    let lx = bx - hw * (0.92 + r() * 0.14), rx = bx + hw * (0.92 + r() * 0.14);
                    let apex = [ax, t], cR = [ax + hw * 0.32, t + (b - t) * 0.55], cL = [ax - hw * 0.32, t + (b - t) * 0.55];
                    let tipR = [rx, b + droop], tipL = [lx, b + droop * (0.7 + r() * 0.6)];
                    function edgeY(s) { return b + droop * Math.pow(Math.abs(1 - 2 * s), 1.6) - (b - t) * 0.1 * Math.sin(Math.PI * s); }
                    ctx.beginPath();
                    ctx.moveTo(apex[0], apex[1]);
                    ctx.quadraticCurveTo(cR[0], cR[1], tipR[0], tipR[1]);
                    let teeth = Math.max(4, Math.round((rx - lx) / (1.6 * u)));
                    for (let k = 1; k <= teeth; k++) {
                        let sm = (k - 0.5) / teeth, s = k / teeth;
                        ctx.lineTo(rx + (lx - rx) * sm, edgeY(sm) - u * (0.5 + r() * 0.9));
                        if (k === teeth) ctx.lineTo(tipL[0], tipL[1]);
                        else ctx.lineTo(rx + (lx - rx) * s, edgeY(s) + u * r() * 1.0);
                    }
                    ctx.quadraticCurveTo(cL[0], cL[1], apex[0], apex[1]);
                    ctx.closePath();
                    let g = ctx.createLinearGradient(lx, 0, rx, 0);
                    g.addColorStop(0, Qt.lighter(col, 1.3));
                    g.addColorStop(0.55, col);
                    g.addColorStop(1, Qt.darker(col, 1.7));
                    ctx.fillStyle = g;
                    ctx.fill();
                    ctx.strokeStyle = Qt.lighter(col, 1.5);
                    ctx.lineWidth = Math.max(0.4, 0.4 * u);
                    let needles = Math.round(hw / u * 1.2);
                    ctx.globalAlpha = o.alpha * 0.35;
                    ctx.beginPath();
                    for (let n = 0; n < needles; n++) {
                        let s = r();
                        let ex = bx + (r() - 0.5) * hw * 1.4 * (1 - s * 0.3);
                        let ey = t + (b - t) * (0.35 + s * 0.6);
                        ctx.moveTo(ex, ey);
                        ctx.lineTo(ex + (ex < bx ? -1 : 1) * 1.4 * u, ey + 0.9 * u);
                    }
                    ctx.stroke();
                    ctx.globalAlpha = o.alpha;
                    if (o.snow > 0) {
                        ctx.strokeStyle = snow;
                        ctx.lineWidth = (0.9 + r() * 0.8) * u * o.snow;
                        ctx.beginPath();
                        let p0 = qp(apex, cL, tipL, 0.06);
                        ctx.moveTo(p0[0], p0[1]);
                        let reach = 0.55 + r() * 0.35;
                        for (let q = 0.1; q <= reach; q += 0.06) {
                            let p = qp(apex, cL, tipL, q);
                            ctx.lineTo(p[0], p[1] - 0.3 * u);
                        }
                        ctx.stroke();
                        ctx.strokeStyle = shade;
                        ctx.lineWidth = 0.8 * u * o.snow;
                        ctx.beginPath();
                        p0 = qp(apex, cR, tipR, 0.08);
                        ctx.moveTo(p0[0], p0[1]);
                        for (let q = 0.12; q <= 0.4 + r() * 0.2; q += 0.07) {
                            let p = qp(apex, cR, tipR, q);
                            ctx.lineTo(p[0], p[1] - 0.3 * u);
                        }
                        ctx.stroke();
                        ctx.fillStyle = snow;
                        for (let k = 0; k < teeth; k++) {
                            if (r() < 0.22 * o.snow) {
                                let s = (k + 0.5) / teeth;
                                ctx.beginPath();
                                ctx.ellipse(rx + (lx - rx) * s - 1.1 * u, edgeY(s) - 2.4 * u, 2.2 * u, (1 + r() * 0.6) * u);
                                ctx.fill();
                            }
                        }
                    }
                }
                ctx.globalAlpha = 1;
            }

            function birch(cx, by, h) {
                let r = Festive.rng(57);
                function branch(x, y, len, ang, wdt, depth) {
                    let x2 = x + Math.cos(ang) * len, y2 = y + Math.sin(ang) * len;
                    ctx.strokeStyle = depth >= 3 ? "#e6e1d5" : "#7d7368";
                    ctx.lineWidth = wdt;
                    ctx.beginPath();
                    ctx.moveTo(x, y);
                    ctx.quadraticCurveTo((x + x2) / 2 + (r() - 0.5) * len * 0.25, (y + y2) / 2, x2, y2);
                    ctx.stroke();
                    if (depth >= 2 && wdt > 0.6 * u) {
                        ctx.strokeStyle = snow;
                        ctx.lineWidth = wdt * 0.55;
                        ctx.beginPath();
                        ctx.moveTo(x + (x2 - x) * 0.2, y + (y2 - y) * 0.2 - wdt * 0.5);
                        ctx.lineTo(x + (x2 - x) * 0.7, y + (y2 - y) * 0.7 - wdt * 0.5);
                        ctx.stroke();
                    }
                    if (depth <= 0) return;
                    let n = depth > 2 ? 2 : 2 + (r() < 0.45 ? 1 : 0);
                    for (let i = 0; i < n; i++) {
                        let spread = (i - (n - 1) / 2) * (0.5 + r() * 0.3) + (r() - 0.5) * 0.25;
                        branch(x2, y2, len * (0.6 + r() * 0.16), ang + spread, wdt * 0.66, depth - 1);
                    }
                }
                ctx.globalAlpha = 0.85;
                branch(cx, by, h * 0.42, -Math.PI / 2 + 0.04, 1.6 * u, 4);
                ctx.fillStyle = "#2b2622";
                for (let i = 0; i < 5; i++) {
                    let yy = by - h * (0.06 + i * 0.07);
                    ctx.fillRect(cx - 0.8 * u + r() * 0.4 * u, yy, (0.5 + r() * 0.6) * u, 0.35 * u);
                }
                ctx.globalAlpha = 1;
            }

            function mound(dx0, dx1, lift, col, alpha) {
                ctx.beginPath();
                ctx.moveTo(X(dx0), H);
                for (let dx = dx0; dx >= dx1; dx -= 2) ctx.lineTo(X(dx), Y(sc.groundDy(dx) + lift + 0.6 * Math.sin(dx * 0.21)));
                ctx.lineTo(X(dx1), H);
                ctx.closePath();
                ctx.fillStyle = Qt.rgba(col.r, col.g, col.b, alpha);
                ctx.fill();
            }
            mound(480, -4, 2.6, shade, 0.5);

            fir(X(248), gy(248) + 1 * u, 30 * u, 20 * u, { seed: 11, tiers: 6, lean: 0.02, pine: Qt.darker(pine, 1.5), alpha: 0.75, snow: 0.8 });
            fir(X(289), gy(289) + 1 * u, 26 * u, 15 * u, { seed: 13, tiers: 5, lean: -0.03, pine: Qt.darker(pine, 1.7), alpha: 0.62, snow: 0.7 });
            birch(X(305), gy(305) + 1 * u, 40 * u);
            fir(X(266), gy(266) + 1 * u, 40 * u, 23 * u, { seed: 17, tiers: 7, lean: -0.015, pine: Qt.darker(pine, 1.35), alpha: 0.85, snow: 1 });
            fir(X(334), gy(334) + 1 * u, 17 * u, 10 * u, { seed: 19, tiers: 4, lean: 0.04, pine: Qt.darker(pine, 1.9), alpha: 0.5, snow: 0.6 });

            let rabX = X(352), rabY = gy(352) + 0.6 * u;
            ctx.save();
            ctx.translate(rabX, rabY);
            ctx.scale(u, u);
            ctx.fillStyle = "#b9ab9b";
            ctx.beginPath(); ctx.ellipse(-3.2, -5.4, 6, 5.4); ctx.fill();
            ctx.beginPath(); ctx.arc(2.6, -6.2, 2.1, 0, Math.PI * 2); ctx.fill();
            ctx.beginPath(); ctx.ellipse(1.6, -12.2, 1.3, 5); ctx.fill();
            ctx.beginPath(); ctx.ellipse(2.9, -11.8, 1.2, 4.6); ctx.fill();
            ctx.fillStyle = "#d9a8a0";
            ctx.beginPath(); ctx.ellipse(1.95, -11.4, 0.6, 3.6); ctx.fill();
            ctx.fillStyle = "#f6f4ee";
            ctx.beginPath(); ctx.arc(-3.3, -2.4, 1.5, 0, Math.PI * 2); ctx.fill();
            ctx.fillStyle = "#2a2220";
            ctx.beginPath(); ctx.arc(3.3, -6.8, 0.42, 0, Math.PI * 2); ctx.fill();
            ctx.fillStyle = "#a39380";
            ctx.beginPath(); ctx.ellipse(-0.4, -1.4, 3.4, 1.4); ctx.fill();
            ctx.restore();

            let cl = X(208), cr = X(168), cb = gy(188) + 1 * u, wallTop = cb - 17 * u, peak = wallTop - 12 * u, cm = (cl + cr) / 2;
            ctx.fillStyle = "#6f6b70";
            ctx.fillRect(X(178), peak - 2 * u, 4 * u, (wallTop - peak) + 2 * u);
            ctx.fillStyle = "#56535a";
            for (let i = 0; i < 4; i++) ctx.fillRect(X(178) + (i % 2) * 1.8 * u, peak - 1.4 * u + i * 2.2 * u, 2 * u, 0.5 * u);
            ctx.fillStyle = snow;
            ctx.beginPath(); ctx.ellipse(X(178) - 0.8 * u, peak - 3.6 * u, 5.6 * u, 2.2 * u); ctx.fill();

            ctx.fillStyle = wood;
            ctx.fillRect(cl, wallTop, cr - cl, cb - wallTop);
            for (let i = 0; i < 6; i++) {
                let y = wallTop + i * (17 * u / 6);
                ctx.fillStyle = woodDark;
                ctx.fillRect(cl, y, cr - cl, 0.55 * u);
                ctx.fillStyle = Qt.rgba(1, 1, 1, 0.06);
                ctx.fillRect(cl, y + 0.7 * u, cr - cl, 0.8 * u);
                for (let side = 0; side < 2; side++) {
                    let ex = side === 0 ? cl - 0.6 * u : cr + 0.6 * u;
                    ctx.fillStyle = woodLight;
                    ctx.beginPath(); ctx.arc(ex, y + 1.4 * u, 1.35 * u, 0, Math.PI * 2); ctx.fill();
                    ctx.strokeStyle = woodDark;
                    ctx.lineWidth = 0.3 * u;
                    ctx.beginPath(); ctx.arc(ex, y + 1.4 * u, 0.7 * u, 0, Math.PI * 2); ctx.stroke();
                }
            }

            ctx.fillStyle = Qt.darker(red, 2.3);
            ctx.beginPath();
            ctx.moveTo(cl - 3.5 * u, wallTop + 1.5 * u);
            ctx.lineTo(cm, peak - 1.2 * u);
            ctx.lineTo(cr + 3.5 * u, wallTop + 1.5 * u);
            ctx.closePath();
            ctx.fill();
            ctx.fillStyle = Qt.darker(wood, 1.12);
            ctx.beginPath();
            ctx.moveTo(cl + 0.4 * u, wallTop);
            ctx.lineTo(cm, peak + 2 * u);
            ctx.lineTo(cr - 0.4 * u, wallTop);
            ctx.closePath();
            ctx.fill();
            ctx.strokeStyle = woodDark;
            ctx.lineWidth = 0.4 * u;
            for (let i = 1; i < 4; i++) {
                let yy = wallTop - i * 2.4 * u;
                let half = (yy - (peak + 2 * u)) / (wallTop - (peak + 2 * u)) * (cr - cl) / 2;
                ctx.beginPath(); ctx.moveTo(cm - half, yy); ctx.lineTo(cm + half, yy); ctx.stroke();
            }
            ctx.beginPath(); ctx.arc(cm, wallTop - 5 * u, 1.8 * u, 0, Math.PI * 2);
            ctx.fillStyle = "#2b2a38"; ctx.fill();
            ctx.strokeStyle = woodLight; ctx.lineWidth = 0.5 * u; ctx.stroke();
            ctx.beginPath(); ctx.moveTo(cm - 1.8 * u, wallTop - 5 * u); ctx.lineTo(cm + 1.8 * u, wallTop - 5 * u); ctx.stroke();

            let rr = Festive.rng(303);
            function roofSnow(a, b) {
                let n = 14;
                ctx.beginPath();
                ctx.moveTo(a[0], a[1]);
                for (let i = 0; i <= n; i++) {
                    let t = i / n;
                    ctx.lineTo(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t - (1.6 + rr() * 1.1) * u);
                }
                ctx.lineTo(b[0], b[1]);
                ctx.lineTo(b[0], b[1] + 0.8 * u);
                for (let i = n; i >= 0; i--) {
                    let t = i / n;
                    ctx.lineTo(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t + 0.6 * u);
                }
                ctx.closePath();
                ctx.fillStyle = snow;
                ctx.fill();
            }
            let eaveL = [cl - 4.2 * u, wallTop + 2 * u], eaveR = [cr + 4.2 * u, wallTop + 2 * u], top = [cm, peak - 1.4 * u];
            roofSnow(eaveL, top);
            roofSnow(top, eaveR);
            ctx.fillStyle = snow;
            ctx.beginPath(); ctx.arc(eaveL[0] + 0.6 * u, eaveL[1] + 0.4 * u, 1.3 * u, 0, Math.PI * 2); ctx.fill();
            ctx.beginPath(); ctx.arc(eaveR[0] - 0.6 * u, eaveR[1] + 0.4 * u, 1.3 * u, 0, Math.PI * 2); ctx.fill();
            let icicleXs = [[eaveL, [0.5, 1.6, 3.2, 5.0]], [eaveR, [-0.6, -2.1, -3.4, -5.2]]];
            for (let s = 0; s < icicleXs.length; s++) {
                let e = icicleXs[s][0], offs = icicleXs[s][1];
                for (let i = 0; i < offs.length; i++) {
                    let ix = e[0] + offs[i] * u, iy = e[1] + 0.8 * u - Math.abs(offs[i]) * 0.55 * u;
                    let len = (1.6 + rr() * 2.6) * u;
                    ctx.beginPath();
                    ctx.moveTo(ix - 0.5 * u, iy);
                    ctx.lineTo(ix, iy + len);
                    ctx.lineTo(ix + 0.5 * u, iy);
                    ctx.closePath();
                    ctx.fillStyle = Qt.rgba(0.9, 0.96, 1, 0.8);
                    ctx.fill();
                }
            }

            let winL = X(183), winR = X(175), winT = wallTop + 4 * u, winB = wallTop + 11 * u;
            ctx.fillStyle = woodLight;
            ctx.fillRect(winL - 0.8 * u, winT - 0.8 * u, (winR - winL) + 1.6 * u, (winB - winT) + 1.6 * u);
            ctx.fillStyle = "#23283a";
            ctx.fillRect(winL, winT, winR - winL, winB - winT);
            ctx.fillStyle = woodLight;
            ctx.fillRect((winL + winR) / 2 - 0.35 * u, winT, 0.7 * u, winB - winT);
            ctx.fillRect(winL, (winT + winB) / 2 - 0.35 * u, winR - winL, 0.7 * u);
            ctx.fillStyle = snow;
            ctx.beginPath(); ctx.ellipse(winL - 1.2 * u, winB + 0.1 * u, (winR - winL) + 2.4 * u, 1.6 * u); ctx.fill();
            ctx.fillStyle = Qt.rgba(1, 1, 1, 0.55);
            ctx.beginPath(); ctx.ellipse(winL + 0.2 * u, winT + 0.2 * u, 2.4 * u, 1.3 * u); ctx.fill();

            let dL = X(203), dR = X(196), dT = cb - 12 * u;
            ctx.fillStyle = woodDark;
            ctx.fillRect(dL, dT, dR - dL, cb - dT);
            ctx.strokeStyle = Qt.rgba(0, 0, 0, 0.35);
            ctx.lineWidth = 0.35 * u;
            for (let i = 1; i < 3; i++) { ctx.beginPath(); ctx.moveTo(dL + i * (dR - dL) / 3, dT); ctx.lineTo(dL + i * (dR - dL) / 3, cb); ctx.stroke(); }
            ctx.fillStyle = gold;
            ctx.beginPath(); ctx.arc(dR - 1.2 * u, dT + 6.5 * u, 0.45 * u, 0, Math.PI * 2); ctx.fill();
            let wcx = (dL + dR) / 2, wcy = dT + 4 * u;
            ctx.strokeStyle = Qt.darker(pine, 1.2);
            ctx.lineWidth = 1.3 * u;
            ctx.beginPath(); ctx.arc(wcx, wcy, 2.1 * u, 0, Math.PI * 2); ctx.stroke();
            ctx.strokeStyle = Qt.lighter(pine, 1.3);
            ctx.lineWidth = 0.4 * u;
            for (let i = 0; i < 10; i++) {
                let a = i / 10 * Math.PI * 2;
                ctx.beginPath();
                ctx.moveTo(wcx + Math.cos(a) * 1.6 * u, wcy + Math.sin(a) * 1.6 * u);
                ctx.lineTo(wcx + Math.cos(a + 0.4) * 2.7 * u, wcy + Math.sin(a + 0.4) * 2.7 * u);
                ctx.stroke();
            }
            ctx.fillStyle = red;
            let wb = [[0.8, -1.9], [-1.9, 0.6], [1.6, 1.3]];
            for (let i = 0; i < wb.length; i++) { ctx.beginPath(); ctx.arc(wcx + wb[i][0] * u, wcy + wb[i][1] * u, 0.45 * u, 0, Math.PI * 2); ctx.fill(); }
            ctx.beginPath();
            ctx.moveTo(wcx, wcy + 2 * u); ctx.lineTo(wcx - 1.3 * u, wcy + 1.2 * u); ctx.lineTo(wcx - 1.2 * u, wcy + 2.8 * u); ctx.closePath();
            ctx.moveTo(wcx, wcy + 2 * u); ctx.lineTo(wcx + 1.3 * u, wcy + 1.2 * u); ctx.lineTo(wcx + 1.2 * u, wcy + 2.8 * u); ctx.closePath();
            ctx.fill();

            ctx.save();
            ctx.translate(X(211), cb + 0.5 * u);
            ctx.rotate(-1.18);
            ctx.scale(u, u);
            ctx.strokeStyle = iron;
            ctx.lineWidth = 0.6;
            ctx.beginPath(); ctx.moveTo(0, 2.2); ctx.lineTo(11, 2.2); ctx.quadraticCurveTo(14, 2.2, 13.4, -0.4); ctx.quadraticCurveTo(12.8, -1.6, 11.8, -0.6); ctx.stroke();
            ctx.fillStyle = Qt.darker(red, 1.5);
            for (let i = 0; i < 4; i++) ctx.fillRect(1 + i * 2.6, -0.4, 2.1, 1.6);
            ctx.fillStyle = Qt.darker(red, 2);
            ctx.fillRect(0.6, 1.1, 10.4, 0.5);
            ctx.strokeStyle = "#c9b48a";
            ctx.lineWidth = 0.35;
            ctx.beginPath(); ctx.moveTo(11.8, -0.4); ctx.quadraticCurveTo(14.5, 3, 12, 5.5); ctx.stroke();
            ctx.restore();

            ctx.fillStyle = iron;
            let lx = X(228), lb = gy(228) + 1 * u;
            ctx.fillRect(lx - 0.55 * u, lb - 20 * u, 1.1 * u, 20 * u);
            ctx.fillRect(lx - 1.4 * u, lb - 1.2 * u, 2.8 * u, 1.2 * u);
            ctx.fillRect(lx - 2.1 * u, lb - 20.6 * u, 4.2 * u, 0.7 * u);
            ctx.strokeStyle = iron;
            ctx.lineWidth = 0.5 * u;
            ctx.strokeRect(lx - 1.8 * u, lb - 25 * u, 3.6 * u, 4.4 * u);
            ctx.fillStyle = "#4b412c";
            ctx.fillRect(lx - 1.55 * u, lb - 24.75 * u, 3.1 * u, 3.9 * u);
            ctx.fillStyle = iron;
            ctx.beginPath(); ctx.moveTo(lx - 2.6 * u, lb - 25 * u); ctx.lineTo(lx, lb - 27.6 * u); ctx.lineTo(lx + 2.6 * u, lb - 25 * u); ctx.closePath(); ctx.fill();
            ctx.fillStyle = snow;
            ctx.beginPath(); ctx.ellipse(lx - 2.2 * u, lb - 27.4 * u, 4.4 * u, 1.6 * u); ctx.fill();
            ctx.strokeStyle = red;
            ctx.lineWidth = 0.9 * u;
            ctx.beginPath(); ctx.moveTo(lx - 0.6 * u, lb - 17.5 * u); ctx.lineTo(lx + 0.6 * u, lb - 17.5 * u); ctx.stroke();
            ctx.fillStyle = red;
            ctx.beginPath(); ctx.moveTo(lx + 0.4 * u, lb - 17.5 * u); ctx.lineTo(lx + 2 * u, lb - 14.6 * u); ctx.lineTo(lx + 1 * u, lb - 14.9 * u); ctx.closePath(); ctx.fill();

            let wpx = X(166), wpb = gy(162) + 0.8 * u;
            let logs = [[0, 0], [2.6, 0], [5.2, 0], [1.3, -2.4], [3.9, -2.4], [2.6, -4.8]];
            for (let i = 0; i < logs.length; i++) {
                let x = wpx + logs[i][0] * u, y = wpb - 1.3 * u + logs[i][1] * u;
                ctx.fillStyle = "#b48a5a";
                ctx.beginPath(); ctx.arc(x, y, 1.3 * u, 0, Math.PI * 2); ctx.fill();
                ctx.strokeStyle = "#7a5432";
                ctx.lineWidth = 0.3 * u;
                ctx.beginPath(); ctx.arc(x, y, 0.65 * u, 0, Math.PI * 2); ctx.stroke();
                ctx.beginPath(); ctx.arc(x, y, 1.3 * u, 0, Math.PI * 2); ctx.stroke();
            }
            ctx.fillStyle = snow;
            ctx.beginPath(); ctx.ellipse(wpx + 0.6 * u, wpb - 8.4 * u, 4 * u, 1.8 * u); ctx.fill();
            ctx.save();
            ctx.translate(wpx + 6.8 * u, wpb - 0.4 * u);
            ctx.rotate(-0.5);
            ctx.fillStyle = "#6b6b70";
            ctx.beginPath(); ctx.moveTo(0, 0); ctx.lineTo(2.6 * u, -0.9 * u); ctx.lineTo(2.6 * u, 0.5 * u); ctx.closePath(); ctx.fill();
            ctx.fillStyle = woodLight;
            ctx.fillRect(1.8 * u, -0.25 * u, 6 * u, 0.6 * u);
            ctx.restore();

            let sx = X(150), sb = gy(150) + 0.8 * u;
            function ball(cx, cy, r) {
                let g = ctx.createRadialGradient(cx - r * 0.35, cy - r * 0.4, r * 0.15, cx, cy, r);
                g.addColorStop(0, "#ffffff");
                g.addColorStop(0.7, snow);
                g.addColorStop(1, shade);
                ctx.fillStyle = g;
                ctx.beginPath(); ctx.arc(cx, cy, r, 0, Math.PI * 2); ctx.fill();
            }
            ctx.strokeStyle = "#5a3d24";
            ctx.lineWidth = 0.55 * u;
            ctx.beginPath();
            ctx.moveTo(sx - 3.6 * u, sb - 15.5 * u); ctx.lineTo(sx - 8.6 * u, sb - 21 * u);
            ctx.moveTo(sx - 7.4 * u, sb - 19.6 * u); ctx.lineTo(sx - 9.2 * u, sb - 19.4 * u);
            ctx.moveTo(sx - 8.4 * u, sb - 20.8 * u); ctx.lineTo(sx - 8.2 * u, sb - 22.8 * u);
            ctx.moveTo(sx + 3.8 * u, sb - 15 * u); ctx.lineTo(sx + 8.4 * u, sb - 12.6 * u);
            ctx.moveTo(sx + 7 * u, sb - 13.3 * u); ctx.lineTo(sx + 8 * u, sb - 15 * u);
            ctx.stroke();
            ball(sx, sb - 6.4 * u, 6.6 * u);
            ball(sx + 0.3 * u, sb - 15.4 * u, 4.7 * u);
            ball(sx + 0.2 * u, sb - 22.4 * u, 3.4 * u);
            ctx.fillStyle = "#1d1d22";
            let coal = [[0.3, -17.2], [0.4, -15.2], [0.5, -13.2], [-0.9, -23.1], [1.3, -23.2]];
            for (let i = 0; i < coal.length; i++) { ctx.beginPath(); ctx.arc(sx + coal[i][0] * u, sb + coal[i][1] * u, (i < 3 ? 0.55 : 0.42) * u, 0, Math.PI * 2); ctx.fill(); }
            let smile = [[-1.3, -21.3], [-0.5, -20.8], [0.4, -20.7], [1.3, -21.1]];
            for (let i = 0; i < smile.length; i++) { ctx.beginPath(); ctx.arc(sx + smile[i][0] * u, sb + smile[i][1] * u, 0.25 * u, 0, Math.PI * 2); ctx.fill(); }
            ctx.fillStyle = "#e5812f";
            ctx.beginPath(); ctx.moveTo(sx + 0.2 * u, sb - 22.5 * u); ctx.lineTo(sx - 3.6 * u, sb - 21.8 * u); ctx.lineTo(sx + 0.2 * u, sb - 21.6 * u); ctx.closePath(); ctx.fill();
            ctx.fillStyle = red;
            ctx.beginPath(); ctx.ellipse(sx - 3.6 * u, sb - 20 * u, 7.8 * u, 2 * u); ctx.fill();
            ctx.beginPath();
            ctx.moveTo(sx + 1.8 * u, sb - 19.4 * u); ctx.quadraticCurveTo(sx + 4.6 * u, sb - 17.6 * u, sx + 5.4 * u, sb - 14.6 * u);
            ctx.lineTo(sx + 3.8 * u, sb - 14.4 * u); ctx.quadraticCurveTo(sx + 3.4 * u, sb - 17 * u, sx + 1 * u, sb - 18.6 * u); ctx.closePath(); ctx.fill();
            ctx.strokeStyle = gold;
            ctx.lineWidth = 0.45 * u;
            ctx.beginPath();
            ctx.moveTo(sx - 1.8 * u, sb - 20 * u); ctx.lineTo(sx - 1.4 * u, sb - 18.4 * u);
            ctx.moveTo(sx + 0.6 * u, sb - 19.8 * u); ctx.lineTo(sx + 0.8 * u, sb - 18.3 * u);
            ctx.moveTo(sx + 3.1 * u, sb - 17.4 * u); ctx.lineTo(sx + 4.4 * u, sb - 17.2 * u);
            ctx.stroke();
            ctx.strokeStyle = red;
            ctx.lineWidth = 0.35 * u;
            ctx.beginPath();
            for (let i = 0; i < 3; i++) { ctx.moveTo(sx + (3.9 + i * 0.6) * u, sb - 14.5 * u); ctx.lineTo(sx + (3.8 + i * 0.6) * u, sb - 13.4 * u); }
            ctx.stroke();
            ctx.fillStyle = "#18181c";
            ctx.fillRect(sx - 4.2 * u, sb - 25.5 * u, 8.6 * u, 0.9 * u);
            ctx.fillRect(sx - 2.6 * u, sb - 30.5 * u, 5.4 * u, 5.2 * u);
            ctx.fillStyle = Qt.darker(pine, 1.1);
            ctx.fillRect(sx - 2.6 * u, sb - 26.9 * u, 5.4 * u, 1.1 * u);
            ctx.fillStyle = red;
            ctx.beginPath(); ctx.arc(sx + 2 * u, sb - 26.4 * u, 0.55 * u, 0, Math.PI * 2); ctx.arc(sx + 2.8 * u, sb - 26.8 * u, 0.5 * u, 0, Math.PI * 2); ctx.fill();
            ctx.fillStyle = snow;
            ctx.beginPath(); ctx.ellipse(sx - 2.7 * u, sb - 31.2 * u, 5.6 * u, 1.2 * u); ctx.fill();

            let tx = X(sc.treeDx), tb = gy(sc.treeDx) + 1 * u;
            fir(tx, tb, sc.treeH * u, sc.treeW * u, { seed: 23, tiers: 8, lean: 0, pine: pine, alpha: 1, snow: 0.9 });
            let tr = Festive.rng(777);
            ctx.lineWidth = 0.55 * u;
            for (let k = 0; k < 4; k++) {
                let f = 0.2 + k * 0.17;
                let y0 = tb - sc.treeH * u * f;
                let half = sc.treeW / 2 * u * (1 - f * 0.92) * 0.85;
                ctx.strokeStyle = k % 2 === 0 ? gold : Qt.rgba(1, 1, 1, 0.75);
                ctx.beginPath();
                for (let s = 0; s <= 1.0001; s += 0.08) {
                    let x = tx - half + 2 * half * s;
                    let y = y0 - half * 0.25 + half * 0.5 * s + 1.4 * u * Math.sin(Math.PI * s);
                    if (s === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y);
                }
                ctx.stroke();
            }
            let ornCols = [red, blue, gold, Qt.lighter(red, 1.3), cream, Qt.darker(blue, 1.2)];
            for (let k = 0; k < 16; k++) {
                let f = 0.1 + tr() * 0.72;
                let half = sc.treeW / 2 * u * (1 - f * 0.92) * 0.82;
                let x = tx + (tr() * 2 - 1) * half;
                let y = tb - sc.treeH * u * f + tr() * 1.5 * u;
                let rad = (0.9 + tr() * 0.5) * u;
                let c = ornCols[k % ornCols.length];
                let og = ctx.createRadialGradient(x - rad * 0.35, y - rad * 0.35, rad * 0.1, x, y, rad);
                og.addColorStop(0, Qt.lighter(c, 1.6));
                og.addColorStop(1, Qt.darker(c, 1.4));
                ctx.fillStyle = og;
                ctx.beginPath(); ctx.arc(x, y, rad, 0, Math.PI * 2); ctx.fill();
                ctx.fillStyle = gold;
                ctx.fillRect(x - 0.3 * u, y - rad - 0.4 * u, 0.6 * u, 0.5 * u);
            }
            function candyMini(x, y) {
                ctx.strokeStyle = cream; ctx.lineWidth = 0.6 * u;
                ctx.beginPath(); ctx.moveTo(x, y + 2.6 * u); ctx.lineTo(x, y); ctx.arc(x + 0.8 * u, y, 0.8 * u, Math.PI, 0); ctx.stroke();
                ctx.strokeStyle = red;
                ctx.beginPath(); ctx.moveTo(x, y + 2.2 * u); ctx.lineTo(x, y + 1.6 * u); ctx.moveTo(x, y + 0.9 * u); ctx.lineTo(x, y + 0.3 * u); ctx.stroke();
            }
            candyMini(tx - 6 * u, tb - 20 * u);
            candyMini(tx + 7.5 * u, tb - 13 * u);

            function gift(x, b, w, h, box, ribbon, bowCol, tag) {
                let g = ctx.createLinearGradient(x, 0, x + w, 0);
                g.addColorStop(0, Qt.lighter(box, 1.2));
                g.addColorStop(1, Qt.darker(box, 1.35));
                ctx.fillStyle = g;
                ctx.fillRect(x, b - h, w, h);
                ctx.fillStyle = Qt.darker(box, 1.2);
                ctx.fillRect(x - 0.4 * u, b - h - 1 * u, w + 0.8 * u, 1.2 * u);
                ctx.fillStyle = ribbon;
                ctx.fillRect(x + w * 0.42, b - h - 1 * u, w * 0.16, h + 1 * u);
                ctx.fillRect(x - 0.4 * u, b - h * 0.55, w + 0.8 * u, 0.8 * u);
                ctx.fillStyle = bowCol;
                ctx.beginPath();
                let bx = x + w * 0.5, by = b - h - 1 * u;
                ctx.ellipse(bx - 2.4 * u, by - 1.4 * u, 2.4 * u, 1.6 * u);
                ctx.ellipse(bx, by - 1.4 * u, 2.4 * u, 1.6 * u);
                ctx.fill();
                ctx.fillStyle = snow;
                ctx.beginPath(); ctx.ellipse(x + w * 0.05, b - h - 1.6 * u, w * 0.4, 0.9 * u); ctx.fill();
                if (tag) {
                    ctx.fillStyle = cream;
                    ctx.save();
                    ctx.translate(x + w * 0.2, b - h * 0.4);
                    ctx.rotate(0.3);
                    ctx.fillRect(0, 0, 2 * u, 1.3 * u);
                    ctx.restore();
                }
            }
            gift(X(118), tb + 0.2 * u, 7 * u, 5 * u, red, gold, gold, true);
            gift(X(109), tb + 0.4 * u, 6 * u, 7.4 * u, blue, cream, red, false);
            gift(X(89), tb + 0.2 * u, 5 * u, 3.8 * u, Qt.darker(pine, 1.1), red, red, false);
            gift(X(84.5), tb + 0.1 * u, 4.4 * u, 3.4 * u, cream, red, Qt.darker(pine, 0.9), false);

            fir(X(14), gy(14) + 1 * u, 46 * u, 30 * u, { seed: 29, tiers: 8, lean: 0.01, pine: Qt.darker(pine, 1.25), alpha: 1, snow: 1.1 });

            let ccx = X(63), ccb = gy(63) + 0.6 * u;
            let cpts = [[0, 0], [0, -6], [0, -8.4], [0.6, -9.6], [1.8, -9.9], [2.9, -9.3], [3.2, -8.1]];
            ctx.lineWidth = 1.2 * u;
            ctx.strokeStyle = cream;
            ctx.beginPath();
            for (let i = 0; i < cpts.length; i++) { let p = [ccx + cpts[i][0] * u, ccb + cpts[i][1] * u]; if (i === 0) ctx.moveTo(p[0], p[1]); else ctx.lineTo(p[0], p[1]); }
            ctx.stroke();
            ctx.strokeStyle = red;
            for (let i = 0; i < cpts.length - 1; i++) {
                let a = cpts[i], b = cpts[i + 1];
                let n = Math.max(1, Math.round(Math.hypot(b[0] - a[0], b[1] - a[1]) / 1.4));
                for (let k = 0; k < n; k++) {
                    let t0 = k / n, t1 = t0 + 0.45 / n;
                    ctx.beginPath();
                    ctx.moveTo(ccx + (a[0] + (b[0] - a[0]) * t0) * u, ccb + (a[1] + (b[1] - a[1]) * t0) * u);
                    ctx.lineTo(ccx + (a[0] + (b[0] - a[0]) * t1) * u, ccb + (a[1] + (b[1] - a[1]) * t1) * u);
                    ctx.stroke();
                }
            }

            function L(x) { return x * u; }
            function lgy(x) { return gy(W / u - x); }

            let mbx = L(28), mbb = lgy(28) + 0.8 * u;
            ctx.fillStyle = woodDark;
            ctx.fillRect(mbx - 0.6 * u, mbb - 6 * u, 1.2 * u, 6 * u);
            ctx.fillRect(mbx - 1.6 * u, mbb - 6.4 * u, 3.2 * u, 0.6 * u);
            let mg = ctx.createLinearGradient(0, mbb - 11 * u, 0, mbb - 6 * u);
            mg.addColorStop(0, Qt.lighter(red, 1.2));
            mg.addColorStop(1, Qt.darker(red, 1.4));
            ctx.fillStyle = mg;
            ctx.beginPath();
            ctx.moveTo(mbx - 4.2 * u, mbb - 6.4 * u);
            ctx.lineTo(mbx - 4.2 * u, mbb - 9 * u);
            ctx.arc(mbx - 2 * u, mbb - 9 * u, 2.2 * u, Math.PI, 0);
            ctx.lineTo(mbx + 4.2 * u, mbb - 9 * u);
            ctx.lineTo(mbx + 4.2 * u, mbb - 6.4 * u);
            ctx.closePath();
            ctx.fill();
            ctx.fillStyle = Qt.darker(red, 1.9);
            ctx.beginPath(); ctx.ellipse(mbx - 4.2 * u, mbb - 11.2 * u, 4.4 * u, 4.8 * u); ctx.fill();
            ctx.fillStyle = cream;
            ctx.save();
            ctx.translate(mbx - 3.6 * u, mbb - 9.4 * u);
            ctx.rotate(-0.25);
            ctx.fillRect(-2.6 * u, 0, 3 * u, 2 * u);
            ctx.fillStyle = red;
            ctx.beginPath(); ctx.arc(-1.1 * u, 1 * u, 0.45 * u, 0, Math.PI * 2); ctx.fill();
            ctx.restore();
            ctx.fillStyle = iron;
            ctx.fillRect(mbx + 3.4 * u, mbb - 12.6 * u, 0.5 * u, 4 * u);
            ctx.fillStyle = gold;
            ctx.fillRect(mbx + 3.9 * u, mbb - 12.6 * u, 2.2 * u, 1.4 * u);
            ctx.fillStyle = snow;
            ctx.beginPath(); ctx.ellipse(mbx - 2.4 * u, mbb - 12 * u, 6.2 * u, 1.8 * u); ctx.fill();
            ctx.beginPath(); ctx.ellipse(mbx + 2.2 * u, mbb - 9.7 * u, 2.8 * u, 1.1 * u); ctx.fill();

            ctx.save();
            ctx.translate(L(55), lgy(55) + 0.4 * u);
            ctx.rotate(-0.22);
            ctx.scale(u, u);
            let gb = "#b4733c";
            ctx.fillStyle = gb;
            ctx.beginPath(); ctx.arc(0, -8.6, 1.9, 0, Math.PI * 2); ctx.fill();
            ctx.beginPath();
            ctx.moveTo(-1.5, -6.8); ctx.lineTo(-4.2, -6); ctx.lineTo(-4, -4.8); ctx.lineTo(-1.6, -5.2);
            ctx.lineTo(-2.6, -0.2); ctx.lineTo(-1.2, 0); ctx.lineTo(0, -3); ctx.lineTo(1.2, 0); ctx.lineTo(2.6, -0.2);
            ctx.lineTo(1.6, -5.2); ctx.lineTo(4, -4.8); ctx.lineTo(4.2, -6); ctx.lineTo(1.5, -6.8);
            ctx.closePath();
            ctx.fill();
            ctx.strokeStyle = "#fff8ee";
            ctx.lineWidth = 0.3;
            ctx.beginPath();
            ctx.moveTo(-3.6, -6.1); ctx.lineTo(-3.2, -5.2); ctx.lineTo(-2.8, -6.1);
            ctx.moveTo(3.6, -6.1); ctx.lineTo(3.2, -5.2); ctx.lineTo(2.8, -6.1);
            ctx.moveTo(-2.2, -1.2); ctx.lineTo(-1.6, -0.8);
            ctx.moveTo(2.2, -1.2); ctx.lineTo(1.6, -0.8);
            ctx.stroke();
            ctx.beginPath(); ctx.arc(0, -8.4, 1.0, 0.3, Math.PI - 0.3); ctx.stroke();
            ctx.fillStyle = "#2a1a10";
            ctx.beginPath(); ctx.arc(-0.65, -9.1, 0.25, 0, Math.PI * 2); ctx.arc(0.65, -9.1, 0.25, 0, Math.PI * 2); ctx.fill();
            ctx.fillStyle = red;
            ctx.beginPath(); ctx.arc(0, -5.6, 0.4, 0, Math.PI * 2); ctx.fill();
            ctx.fillStyle = pine;
            ctx.beginPath(); ctx.arc(0, -4.3, 0.4, 0, Math.PI * 2); ctx.fill();
            ctx.restore();

            let trackY = lgy(100) + 0.6 * u;
            ctx.fillStyle = woodDark;
            for (let x = 66; x < 136; x += 3) ctx.fillRect(L(x), trackY - 0.3 * u, 1.4 * u, 0.8 * u);
            ctx.fillStyle = "#8d949c";
            ctx.fillRect(L(64), trackY - 0.7 * u, 74 * u, 0.45 * u);

            function wheel(x, r) {
                ctx.fillStyle = "#26262c";
                ctx.beginPath(); ctx.arc(x, trackY - r - 0.7 * u, r, 0, Math.PI * 2); ctx.fill();
                ctx.fillStyle = gold;
                ctx.beginPath(); ctx.arc(x, trackY - r - 0.7 * u, r * 0.38, 0, Math.PI * 2); ctx.fill();
            }
            let wy = trackY - 2.2 * u;

            let w2 = L(72);
            ctx.fillStyle = Qt.darker(pine, 1.2);
            ctx.fillRect(w2, wy - 4 * u, 13 * u, 4 * u);
            ctx.fillStyle = Qt.lighter(pine, 1.25);
            ctx.fillRect(w2, wy - 4 * u, 13 * u, 0.7 * u);
            let cargo = [[0.8, 4, 3.4, blue, cream], [5.2, 3.6, 4.4, red, gold], [9.2, 3.2, 2.6, gold, red]];
            for (let i = 0; i < cargo.length; i++) {
                let c = cargo[i], bx = w2 + c[0] * u, bh = c[2] * u;
                ctx.fillStyle = c[3];
                ctx.fillRect(bx, wy - 4 * u - bh, c[1] * u, bh);
                ctx.fillStyle = c[4];
                ctx.fillRect(bx + c[1] * u * 0.42, wy - 4 * u - bh, c[1] * u * 0.16, bh);
                ctx.fillRect(bx, wy - 4 * u - bh * 0.55, c[1] * u, 0.5 * u);
            }
            ctx.fillStyle = snow;
            ctx.beginPath(); ctx.ellipse(w2 + 5 * u, wy - 9 * u, 4.4 * u, 1.1 * u); ctx.fill();
            wheel(w2 + 2.6 * u, 1.5 * u);
            wheel(w2 + 10.4 * u, 1.5 * u);
            ctx.fillStyle = iron;
            ctx.fillRect(w2 + 13 * u, wy - 2 * u, 2.2 * u, 0.6 * u);

            let t0 = L(87.2);
            ctx.fillStyle = "#2f2f36";
            ctx.fillRect(t0, wy - 4.6 * u, 8 * u, 4.6 * u);
            ctx.fillStyle = "#121216";
            ctx.beginPath(); ctx.ellipse(t0 + 0.6 * u, wy - 6 * u, 6.8 * u, 2.4 * u); ctx.fill();
            ctx.fillStyle = gold;
            ctx.fillRect(t0, wy - 2.6 * u, 8 * u, 0.5 * u);
            wheel(t0 + 2 * u, 1.4 * u);
            wheel(t0 + 6 * u, 1.4 * u);
            ctx.fillStyle = iron;
            ctx.fillRect(t0 + 8 * u, wy - 2 * u, 2 * u, 0.6 * u);

            let e0 = L(97.2);
            ctx.fillStyle = blue;
            ctx.fillRect(e0, wy - 10 * u, 7 * u, 10 * u);
            ctx.fillStyle = Qt.darker(blue, 1.6);
            ctx.fillRect(e0 - 0.8 * u, wy - 11 * u, 8.6 * u, 1.4 * u);
            ctx.fillStyle = "#23283a";
            ctx.fillRect(e0 + 1.6 * u, wy - 8.4 * u, 3.8 * u, 3.4 * u);
            let bg = ctx.createLinearGradient(0, wy - 7 * u, 0, wy);
            bg.addColorStop(0, Qt.lighter(red, 1.25));
            bg.addColorStop(1, Qt.darker(red, 1.5));
            ctx.fillStyle = bg;
            ctx.fillRect(e0 + 7 * u, wy - 6.6 * u, 12 * u, 6.6 * u);
            ctx.beginPath(); ctx.arc(e0 + 19 * u, wy - 3.3 * u, 3.3 * u, -Math.PI / 2, Math.PI / 2); ctx.fill();
            ctx.fillStyle = gold;
            for (let i = 0; i < 3; i++) ctx.fillRect(e0 + (9.5 + i * 3.6) * u, wy - 6.6 * u, 0.7 * u, 6.6 * u);
            ctx.fillStyle = "#18181c";
            ctx.fillRect(e0 + 15.2 * u, wy - 10.6 * u, 2.4 * u, 4 * u);
            ctx.fillRect(e0 + 14.6 * u, wy - 11.4 * u, 3.6 * u, 1 * u);
            ctx.fillStyle = gold;
            ctx.beginPath(); ctx.arc(e0 + 11.4 * u, wy - 7.4 * u, 1.3 * u, Math.PI, 0); ctx.fill();
            ctx.fillStyle = iron;
            ctx.beginPath(); ctx.moveTo(e0 + 21 * u, wy - 2 * u); ctx.lineTo(e0 + 24 * u, wy + 0.2 * u); ctx.lineTo(e0 + 21 * u, wy + 0.2 * u); ctx.closePath(); ctx.fill();
            ctx.fillRect(e0 + 21 * u, wy - 5.2 * u, 1.2 * u, 1.8 * u);
            wheel(e0 + 2.6 * u, 2 * u);
            wheel(e0 + 9.6 * u, 1.6 * u);
            wheel(e0 + 14.4 * u, 1.6 * u);
            wheel(e0 + 19 * u, 1.3 * u);
            ctx.strokeStyle = gold;
            ctx.lineWidth = 0.45 * u;
            ctx.beginPath(); ctx.moveTo(e0 + 2.6 * u, wy + 0.5 * u); ctx.lineTo(e0 + 14.4 * u, wy + 0.5 * u); ctx.stroke();
            ctx.fillStyle = snow;
            ctx.beginPath(); ctx.ellipse(e0 - 1 * u, wy - 12.2 * u, 7.6 * u, 1.6 * u); ctx.fill();
            ctx.fillStyle = Qt.darker(pine, 1.1);
            ctx.beginPath(); ctx.arc(e0 + 3.5 * u, wy - 2.6 * u, 1.4 * u, 0, Math.PI * 2); ctx.fill();
            ctx.fillStyle = red;
            ctx.beginPath(); ctx.arc(e0 + 3.2 * u, wy - 2.1 * u, 0.35 * u, 0, Math.PI * 2); ctx.arc(e0 + 3.9 * u, wy - 2.3 * u, 0.35 * u, 0, Math.PI * 2); ctx.fill();

            ctx.beginPath();
            ctx.moveTo(0, H);
            for (let dx = (W / u) + 2; dx >= -2; dx -= 2) ctx.lineTo(X(dx), Y(sc.groundDy(dx) + 0.9 + 0.7 * Math.sin(dx * 0.13 + 0.8) + 0.4 * Math.sin(dx * 0.41)));
            ctx.lineTo(W, H);
            ctx.closePath();
            let gg = ctx.createLinearGradient(0, H - 10 * u, 0, H);
            gg.addColorStop(0, snow);
            gg.addColorStop(1, shade);
            ctx.globalAlpha = 0.95;
            ctx.fillStyle = gg;
            ctx.fill();
            ctx.globalAlpha = 1;
            ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.8);
            ctx.lineWidth = 0.5 * u;
            ctx.stroke();

            let fr = Festive.rng(515);
            ctx.fillStyle = Qt.rgba(shade.r * 0.8, shade.g * 0.85, shade.b, 0.55);
            for (let dx = 200, i = 0; dx < Math.min(470, W / u - 20); dx += 4.4 + fr() * 0.8, i++) {
                let side = i % 2 === 0 ? 1 : -1;
                let fade = Math.max(0, 1 - (dx - 200) / 270);
                ctx.globalAlpha = 0.25 + 0.6 * fade;
                ctx.beginPath();
                ctx.ellipse(X(dx) - 0.9 * u, Y(sc.groundDy(dx) - 0.6) + side * 0.9 * u, 1.8 * u, 0.8 * u);
                ctx.fill();
            }
            ctx.globalAlpha = 1;

            let mx = W * 0.31, my = H - 4.2 * u;
            ctx.save();
            ctx.translate(mx, my);
            ctx.rotate(-0.35);
            ctx.fillStyle = red;
            ctx.beginPath(); ctx.ellipse(-1.8 * u, -1.6 * u, 3.6 * u, 3 * u); ctx.fill();
            ctx.beginPath(); ctx.ellipse(1 * u, -2.2 * u, 1.4 * u, 2 * u); ctx.fill();
            ctx.fillStyle = cream;
            ctx.fillRect(-1.9 * u, 1 * u, 3.8 * u, 1.2 * u);
            ctx.fillStyle = gold;
            ctx.beginPath(); ctx.arc(-0.4 * u, -0.2 * u, 0.4 * u, 0, Math.PI * 2); ctx.fill();
            ctx.restore();
            ctx.fillStyle = snow;
            ctx.beginPath(); ctx.ellipse(mx - 3.2 * u, my + 1.4 * u, 4 * u, 1.2 * u); ctx.fill();

            ctx.strokeStyle = "#5a4430";
            ctx.lineWidth = 0.45 * u;
            let twigs = [[0.2, -0.6], [0.47, 0.5], [0.58, -0.3]];
            for (let i = 0; i < twigs.length; i++) {
                let x = W * twigs[i][0], y = H - 3.6 * u;
                ctx.beginPath();
                ctx.moveTo(x, y + 1.6 * u); ctx.lineTo(x + twigs[i][1] * 3 * u, y - 2.4 * u);
                ctx.moveTo(x + twigs[i][1] * 1.4 * u, y - 0.4 * u); ctx.lineTo(x + twigs[i][1] * 1.4 * u + 1.4 * u, y - 1.6 * u);
                ctx.stroke();
            }

            let gr = Festive.rng(64);
            ctx.fillStyle = "white";
            for (let i = 0; i < Math.floor(W / u / 18); i++) {
                let x = gr() * W, dx = (W - x) / u;
                let y = Y(sc.groundDy(dx) + 0.2) + gr() * 2.4 * u;
                let s = (0.25 + gr() * 0.35) * u;
                ctx.globalAlpha = 0.55 + gr() * 0.45;
                ctx.fillRect(x - s * 2, y - s * 0.25, s * 4, s * 0.5);
                ctx.fillRect(x - s * 0.25, y - s * 2, s * 0.5, s * 4);
            }
            ctx.globalAlpha = 1;
            if (radius > 0) {
                ctx.globalCompositeOperation = "destination-out";
                ctx.fillStyle = "#000000";
                ctx.fillRule = Qt.OddEvenFill;
                ctx.beginPath();
                ctx.rect(0, 0, W, H);
                ctx.roundedRect(0, 0, W, H, radius, radius);
                ctx.fill();
            }
        }
    }

    readonly property real trainY: py(groundDy(width / u - 100)) + 0.6 * u - 2.2 * u

    Item {
        visible: sc.lit
        x: (97.2 + 21.6) * sc.u - width / 2
        y: sc.trainY - 4.3 * sc.u - height / 2
        width: 9 * sc.u
        height: width
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Qt.rgba(1, 0.86, 0.5, 0.2 * cabinWindow.fire)
        }
        Rectangle {
            anchors.centerIn: parent
            width: 1.4 * sc.u
            height: width
            radius: width / 2
            color: "#fff3cf"
        }
    }

    Rectangle {
        visible: sc.lit
        x: (97.2 + 1.6) * sc.u
        y: sc.trainY - 8.4 * sc.u
        width: 3.8 * sc.u
        height: 3.4 * sc.u
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 0.86, 0.5, 0.9 * cabinWindow.fire) }
            GradientStop { position: 1.0; color: Qt.rgba(0.96, 0.56, 0.22, 0.9 * cabinWindow.fire) }
        }
    }

    Repeater {
        model: 3
        delegate: Rectangle {
            required property int index
            readonly property real t: (sc.smoke * 1.6 + index / 3) % 1
            visible: sc.running
            width: (1.6 + 3 * t) * sc.u
            height: width
            radius: width / 2
            x: (97.2 + 16.4 - 4 * t) * sc.u - width / 2
            y: sc.trainY - 11.6 * sc.u - 8 * t * sc.u - height / 2
            color: Qt.rgba(0.9, 0.92, 0.95, 0.4 * (1 - t))
        }
    }

    Item {
        id: cabinWindow
        x: sc.px(183) - 6 * sc.u
        y: sc.cabinBase + sc.u - 13 * sc.u - 6 * sc.u
        width: 8 * sc.u + 12 * sc.u
        height: 7 * sc.u + 12 * sc.u
        visible: sc.lit
        property real fire: 1
        SequentialAnimation on fire {
            running: sc.running
            loops: Animation.Infinite
            NumberAnimation { to: 0.78; duration: 230 }
            NumberAnimation { to: 0.95; duration: 170 }
            NumberAnimation { to: 0.7; duration: 310 }
            NumberAnimation { to: 1; duration: 260 }
        }
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 1.3
            height: parent.height * 1.1
            radius: height / 2
            color: Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.12 * cabinWindow.fire)
        }
        Repeater {
            model: 4
            delegate: Rectangle {
                required property int index
                x: 6 * sc.u + (index % 2) * 4.35 * sc.u
                y: 6 * sc.u + Math.floor(index / 2) * 3.85 * sc.u
                width: 3.65 * sc.u
                height: 3.15 * sc.u
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 0.86, 0.5, 0.9 * cabinWindow.fire) }
                    GradientStop { position: 1.0; color: Qt.rgba(0.96, 0.56, 0.22, 0.9 * cabinWindow.fire) }
                }
            }
        }
    }

    Rectangle {
        visible: sc.lit
        x: sc.px(183) - 4 * sc.u
        y: sc.cabinBase - 1 * sc.u
        width: 12 * sc.u
        height: 3 * sc.u
        radius: height / 2
        color: Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.22 * cabinWindow.fire)
    }

    Rectangle {
        visible: sc.lit
        x: (sc.px(208) + sc.px(168)) / 2 - 1.8 * sc.u
        y: sc.cabinBase + sc.u - 17 * sc.u - 6.8 * sc.u
        width: 3.6 * sc.u
        height: width
        radius: width / 2
        color: Qt.rgba(1, 0.8, 0.45, 0.75 * cabinWindow.fire)
    }

    Repeater {
        model: 4
        delegate: Rectangle {
            id: puff
            required property int index
            readonly property real t: (sc.smoke + index / 4) % 1
            readonly property real baseX: sc.px(176)
            readonly property real baseY: sc.cabinBase + sc.u - 17 * sc.u - 12 * sc.u - 4 * sc.u
            visible: sc.running
            width: (2 + 3.5 * t) * sc.u
            height: width
            radius: width / 2
            x: baseX - width / 2 + (5 * t + Math.sin(t * 5 + index) * 1.2) * sc.u
            y: baseY - height / 2 - 14 * t * sc.u
            color: Qt.rgba(0.85, 0.87, 0.9, 0.32 * (1 - t))
        }
    }

    Item {
        visible: sc.lit
        x: sc.px(228) - 8 * sc.u
        y: sc.lanternBase + sc.u - 22.8 * sc.u - 8 * sc.u
        width: 16 * sc.u
        height: 16 * sc.u
        property real flick: 1
        SequentialAnimation on flick {
            running: sc.running
            loops: Animation.Infinite
            NumberAnimation { to: 0.8; duration: 400 }
            NumberAnimation { to: 1; duration: 300 }
            NumberAnimation { to: 0.88; duration: 500 }
            NumberAnimation { to: 1; duration: 350 }
        }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.16 * parent.flick)
        }
        Rectangle {
            anchors.centerIn: parent
            width: 3.1 * sc.u
            height: 3.9 * sc.u
            color: Qt.rgba(1, 0.85, 0.5, parent.flick)
        }
    }

    Repeater {
        model: sc.treeLights
        delegate: Rectangle {
            id: tl
            required property var modelData
            property real g: 1
            width: 1.3 * sc.u
            height: width
            radius: width / 2
            x: sc.px(sc.treeDx) + modelData.ox * sc.u - width / 2
            y: sc.py(sc.groundDy(sc.treeDx)) + sc.u - modelData.oy * sc.u - height / 2
            color: sc.lit ? Qt.lighter(modelData.c, 1 + 0.4 * g) : Qt.rgba(0.6, 0.62, 0.6, 0.5)
            SequentialAnimation on g {
                running: sc.running
                loops: Animation.Infinite
                NumberAnimation { to: 0.2; duration: tl.modelData.period }
                NumberAnimation { to: 1; duration: tl.modelData.period }
            }
            Rectangle {
                visible: sc.lit
                anchors.centerIn: parent
                width: parent.width * 3.2
                height: width
                radius: width / 2
                color: tl.modelData.c
                opacity: 0.3 * tl.g
            }
        }
    }

    Item {
        id: treeStar
        width: 9 * sc.u
        height: width
        x: sc.px(sc.treeDx) - width / 2
        y: sc.py(sc.groundDy(sc.treeDx)) + sc.u - sc.treeH * sc.u - height / 2
        property real glow: 1
        SequentialAnimation on glow {
            running: sc.running
            loops: Animation.Infinite
            NumberAnimation { to: 0.5; duration: 1300; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 1300; easing.type: Easing.InOutSine }
        }
        Rectangle {
            visible: sc.lit
            anchors.centerIn: parent
            width: parent.width * 1.8
            height: width
            radius: width / 2
            color: Festive.gold
            opacity: 0.25 * treeStar.glow
        }
        Canvas {
            anchors.fill: parent
            property color gold: Festive.gold
            property bool lit: sc.lit
            onLitChanged: requestPaint()
            onGoldChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let cx = width / 2, cy = height / 2, R = width * 0.42;
                ctx.beginPath();
                for (let i = 0; i < 10; i++) {
                    let rr = i % 2 === 0 ? R : R * 0.42;
                    let a = -Math.PI / 2 + i * Math.PI / 5;
                    if (i === 0) ctx.moveTo(cx + Math.cos(a) * rr, cy + Math.sin(a) * rr);
                    else ctx.lineTo(cx + Math.cos(a) * rr, cy + Math.sin(a) * rr);
                }
                ctx.closePath();
                let g = ctx.createRadialGradient(cx, cy - R * 0.2, 0, cx, cy, R);
                g.addColorStop(0, lit ? "#fffbe6" : Qt.lighter(gold, 1.1));
                g.addColorStop(1, lit ? gold : Qt.darker(gold, 1.6));
                ctx.fillStyle = g;
                ctx.fill();
                ctx.strokeStyle = Qt.darker(gold, 1.8);
                ctx.lineWidth = Math.max(0.5, sc.u * 0.4);
                ctx.stroke();
            }
        }
    }

    Loader {
        anchors.fill: parent
        anchors.leftMargin: sc.radius * 0.4
        anchors.rightMargin: sc.radius * 0.4
        anchors.bottomMargin: 5 * sc.u
        active: sc.lit
        visible: active
        sourceComponent: Item {
            anchors.fill: parent
            clip: true

            ParticleSystem {
                id: snowSystem
                anchors.fill: parent
                running: sc.running
            }

            ImageParticle {
                system: snowSystem
                anchors.fill: parent
                source: "qrc:///particleresources/fuzzydot.png"
                color: Festive.snow
                entryEffect: ImageParticle.Fade
            }

            Emitter {
                system: snowSystem
                x: sc.radius
                width: Math.max(0, parent.width - 2 * sc.radius)
                height: 1
                enabled: sc.running
                emitRate: Math.max(2, sc.width / (90 * sc.u))
                lifeSpan: 5000
                size: 3 * sc.u
                sizeVariation: 1.5 * sc.u
                velocity: AngleDirection {
                    angle: 90
                    angleVariation: 14
                    magnitude: 14 * sc.u
                    magnitudeVariation: 6 * sc.u
                }
            }

            Wander {
                system: snowSystem
                anchors.fill: parent
                xVariance: 14 * sc.u
                pace: 20 * sc.u
            }
        }
    }
}
