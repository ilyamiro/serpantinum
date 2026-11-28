import QtQuick
import "../../"

Item {
    id: decor
    required property var card
    anchors.fill: parent

    readonly property int seed: 1 + Math.floor(card.timestamp) % 9973
    readonly property real iconBoxX: I18n.rtl ? width - card.s(10) - card.s(40) : card.s(10)
    readonly property real iconBoxY: card.contentTopPad

    readonly property real garlandInset: card.s(22)
    readonly property real garlandHookY: card.s(6)
    readonly property real garlandSag: card.s(7)
    readonly property int garlandSwags: Math.max(2, Math.round((width - 2 * garlandInset) / card.s(95)))

    function garlandPoint(i, t) {
        let span = (width - 2 * garlandInset) / garlandSwags;
        return {
            x: garlandInset + span * (i + t),
            y: garlandHookY + garlandSag * 4 * t * (1 - t),
            a: Math.atan2(garlandSag * 4 * (1 - 2 * t), span)
        };
    }

    readonly property var garlandBulbs: {
        let out = [];
        if (width <= 0) return out;
        let palette = [Festive.red, Festive.gold, Festive.green, Festive.blue];
        let r = Festive.rng(seed + 7);
        let k = 0;
        for (let i = 0; i < garlandSwags; i++) {
            let ts = [0.2, 0.5, 0.8];
            for (let j = 0; j < ts.length; j++) {
                let p = garlandPoint(i, ts[j]);
                out.push({ x: p.x, y: p.y, c: palette[k % palette.length], period: 700 + Math.floor(r() * 1500), tilt: (r() - 0.5) * 24 });
                k++;
            }
        }
        return out;
    }

    component Bulb: Item {
        id: bulb
        property real u: 1
        property color bulbColor: "red"
        property int period: 1200
        property bool running: false
        property real glow: 1.0
        width: 5 * u
        height: 8 * u

        SequentialAnimation on glow {
            running: bulb.running
            loops: Animation.Infinite
            NumberAnimation { to: 0.25; duration: bulb.period; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1.0; duration: bulb.period; easing.type: Easing.InOutSine }
        }

        Rectangle {
            anchors.centerIn: bulbGlass
            width: bulb.width * 4.2
            height: width
            radius: width / 2
            color: Qt.rgba(bulb.bulbColor.r, bulb.bulbColor.g, bulb.bulbColor.b, 0.12 * bulb.glow)
        }

        Rectangle {
            anchors.centerIn: bulbGlass
            width: bulb.width * 2.4
            height: width
            radius: width / 2
            color: Qt.rgba(bulb.bulbColor.r, bulb.bulbColor.g, bulb.bulbColor.b, 0.3 * bulb.glow)
        }

        Rectangle {
            id: bulbGlass
            y: 2 * bulb.u
            width: bulb.width
            height: bulb.height - 2 * bulb.u
            radius: width / 2
            color: Qt.lighter(bulb.bulbColor, 0.7 + 0.5 * bulb.glow)

            Rectangle {
                x: parent.width * 0.22
                y: parent.height * 0.18
                width: parent.width * 0.3
                height: parent.height * 0.32
                radius: width / 2
                color: "white"
                opacity: 0.35 + 0.4 * bulb.glow
            }
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: bulb.width * 0.72
            height: 2.6 * bulb.u
            radius: 0.8 * bulb.u
            color: "#8a7346"
            border.width: Math.max(0.5, 0.4 * bulb.u)
            border.color: "#5c4a28"
        }
    }

    component Holly: Canvas {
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

    Canvas {
        id: candyFrame
        anchors.fill: parent
        property real phase: 0
        property color stripe: Festive.red
        property bool marching: decor.card.decorActive && (decor.card.isHovered || decor.card.urgency === 2)
        NumberAnimation on phase {
            running: candyFrame.marching
            from: 0
            to: 1
            duration: decor.card.urgency === 2 ? 900 : 2400
            loops: Animation.Infinite
        }
        onPhaseChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onStripeChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height, rad = decor.card.cardRadius;
            if (w <= 0 || h <= 0) return;
            let bw = decor.card.s(2.8);
            let step = decor.card.s(12);
            ctx.fillStyle = Festive.cream;
            ctx.fillRect(0, 0, w, h);
            ctx.fillStyle = stripe;
            let off = phase * step;
            for (let x = -h - step + off; x < w + step; x += step) {
                ctx.beginPath();
                ctx.moveTo(x, h);
                ctx.lineTo(x + h, 0);
                ctx.lineTo(x + h + step * 0.5, 0);
                ctx.lineTo(x + step * 0.5, h);
                ctx.closePath();
                ctx.fill();
            }
            ctx.fillStyle = "#000000";
            ctx.globalCompositeOperation = "destination-in";
            ctx.beginPath();
            ctx.roundedRect(0, 0, w, h, rad, rad);
            ctx.fill();
            ctx.globalCompositeOperation = "destination-out";
            ctx.beginPath();
            ctx.roundedRect(bw, bw, w - 2 * bw, h - 2 * bw, Math.max(0, rad - bw), Math.max(0, rad - bw));
            ctx.fill();
            ctx.globalCompositeOperation = "source-over";
            ctx.lineWidth = Math.max(1, decor.card.s(0.8));
            ctx.strokeStyle = Qt.rgba(0, 0, 0, 0.28);
            ctx.beginPath();
            ctx.roundedRect(bw, bw, w - 2 * bw, h - 2 * bw, Math.max(0, rad - bw), Math.max(0, rad - bw));
            ctx.stroke();
        }
    }

    Canvas {
        anchors.fill: parent
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let r = Festive.rng(decor.seed + 31);
            let base = decor.card.s(3.6);
            let amp = decor.card.s(1.8);
            let edge = [];
            let px = w;
            edge.push([w, base]);
            while (px > 0) {
                px = Math.max(0, px - decor.card.s(7) * (0.7 + r() * 0.8));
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
                ctx.quadraticCurveTo((a[0] + b[0]) / 2, Math.max(a[1], b[1]) + amp * 0.9, b[0], b[1]);
            }
            ctx.closePath();
            ctx.fillStyle = g;
            ctx.fill();
            let count = Math.floor(w / decor.card.s(15));
            for (let i = 0; i < count; i++) {
                let ix = decor.card.s(10) + r() * (w - decor.card.s(20));
                let iw = decor.card.s(1.1 + r() * 1.1);
                let il = decor.card.s(3 + r() * 7);
                let top = base + decor.card.s(0.6);
                let ig = ctx.createLinearGradient(0, top, 0, top + il);
                ig.addColorStop(0, Qt.rgba(1, 1, 1, 0.95));
                ig.addColorStop(1, Qt.rgba(0.75, 0.88, 1.0, 0.15));
                ctx.beginPath();
                ctx.moveTo(ix - iw, top);
                ctx.quadraticCurveTo(ix - iw * 0.3, top + il * 0.6, ix + iw * 0.15, top + il);
                ctx.quadraticCurveTo(ix + iw * 0.4, top + il * 0.5, ix + iw, top);
                ctx.closePath();
                ctx.fillStyle = ig;
                ctx.fill();
            }
            ctx.fillStyle = "#000000";
            ctx.globalCompositeOperation = "destination-in";
            ctx.beginPath();
            ctx.roundedRect(0, 0, w, h, decor.card.cardRadius, decor.card.cardRadius);
            ctx.fill();
        }
    }

    Canvas {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: decor.garlandHookY + decor.garlandSag + decor.card.s(8)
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
            if (width <= 0) return;
            let r = Festive.rng(decor.seed + 41);
            let dark = Qt.darker(pine, 1.7), mid = pine, light = Qt.lighter(pine, 1.35);
            let needle = decor.card.s(3.4);
            ctx.lineCap = "round";
            for (let i = 0; i < swags; i++) {
                ctx.beginPath();
                for (let t = 0; t <= 1.0001; t += 0.02) {
                    let p = decor.garlandPoint(i, t);
                    if (t === 0) ctx.moveTo(p.x, p.y); else ctx.lineTo(p.x, p.y);
                }
                ctx.strokeStyle = dark;
                ctx.lineWidth = decor.card.s(2.6);
                ctx.stroke();
                let span = (width - 2 * decor.garlandInset) / swags;
                let n = Math.ceil(span / decor.card.s(1.6));
                for (let k = 0; k <= n; k++) {
                    let p = decor.garlandPoint(i, k / n);
                    let side = (k % 2 === 0) ? 1 : -1;
                    let ang = p.a + side * (0.9 + r() * 0.5) + (r() < 0.5 ? Math.PI : 0);
                    let len = needle * (0.7 + r() * 0.5);
                    ctx.strokeStyle = (k % 3 === 0) ? light : (k % 3 === 1 ? mid : dark);
                    ctx.lineWidth = Math.max(0.8, decor.card.s(0.85));
                    ctx.beginPath();
                    ctx.moveTo(p.x, p.y);
                    ctx.lineTo(p.x + Math.cos(ang) * len, p.y + Math.sin(ang) * len);
                    ctx.stroke();
                }
            }
            function drawBow(cx, cy) {
                let u = decor.card.s(1);
                ctx.save();
                ctx.translate(cx, cy);
                ctx.scale(u, u);
                ctx.fillStyle = Qt.darker(bow, 1.25);
                ctx.beginPath();
                ctx.moveTo(-0.6, 0.5); ctx.lineTo(-3.2, 6.5); ctx.lineTo(-1.6, 5.8); ctx.lineTo(-0.6, 7.2); ctx.lineTo(0, 1);
                ctx.moveTo(0.6, 0.5); ctx.lineTo(3.2, 6.5); ctx.lineTo(1.6, 5.8); ctx.lineTo(0.6, 7.2); ctx.lineTo(0, 1);
                ctx.fill();
                ctx.fillStyle = bow;
                ctx.beginPath();
                ctx.moveTo(0, 0); ctx.bezierCurveTo(-2, -3.6, -6, -2.6, -5, 0.4); ctx.bezierCurveTo(-4.4, 2.4, -1.6, 1.4, 0, 0);
                ctx.moveTo(0, 0); ctx.bezierCurveTo(2, -3.6, 6, -2.6, 5, 0.4); ctx.bezierCurveTo(4.4, 2.4, 1.6, 1.4, 0, 0);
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
        delegate: Bulb {
            u: decor.card.s(1)
            x: modelData.x - width / 2
            y: modelData.y + decor.card.s(0.6)
            rotation: modelData.tilt
            transformOrigin: Item.Top
            bulbColor: decor.card.urgency === 2 ? Festive.red : modelData.c
            period: decor.card.urgency === 2 ? 380 : modelData.period
            running: decor.card.decorActive
        }
    }

    Holly {
        u: decor.card.s(1.2)
        x: decor.card.s(4)
        y: decor.card.s(2)
        leafColor: Festive.green
        berryColor: Festive.red
    }

    Holly {
        u: decor.card.s(1.2)
        mirrored: true
        x: decor.width - width - decor.card.s(4)
        y: decor.card.s(2)
        leafColor: Festive.green
        berryColor: Festive.red
    }

    Canvas {
        id: santaHat
        readonly property real u: decor.card.s(1)
        width: 28 * u
        height: 24 * u
        visible: decor.card.showIcon
        x: decor.iconBoxX + decor.card.s(40) - width * 0.66
        y: decor.iconBoxY - height * 0.62
        transformOrigin: Item.Bottom
        property real sway: 0
        SequentialAnimation on sway {
            running: decor.card.decorActive && santaHat.visible
            loops: Animation.Infinite
            NumberAnimation { to: 1; duration: 1900; easing.type: Easing.InOutSine }
            NumberAnimation { to: -1; duration: 1900; easing.type: Easing.InOutSine }
        }
        rotation: 17 + sway * 4
        property color felt: Festive.red
        onUChanged: requestPaint()
        onFeltChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            ctx.scale(u, u);
            let g = ctx.createLinearGradient(4, 4, 22, 18);
            g.addColorStop(0, Qt.lighter(felt, 1.25));
            g.addColorStop(1, Qt.darker(felt, 1.45));
            ctx.beginPath();
            ctx.moveTo(4.5, 18);
            ctx.bezierCurveTo(5, 9, 11, 2.5, 22.5, 4.2);
            ctx.bezierCurveTo(19.5, 7.5, 19.6, 12, 22.5, 18);
            ctx.closePath();
            ctx.fillStyle = g;
            ctx.fill();
            ctx.strokeStyle = Qt.darker(felt, 1.9);
            ctx.lineWidth = 0.6;
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(9, 15);
            ctx.bezierCurveTo(10, 10, 13.5, 7, 18.5, 6.2);
            ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.22);
            ctx.lineWidth = 1.1;
            ctx.stroke();
            function fluff(x, y, rad) {
                let fg = ctx.createRadialGradient(x - rad * 0.3, y - rad * 0.35, rad * 0.1, x, y, rad);
                fg.addColorStop(0, "#ffffff");
                fg.addColorStop(1, "#d6e0ef");
                ctx.beginPath();
                ctx.arc(x, y, rad, 0, Math.PI * 2);
                ctx.fillStyle = fg;
                ctx.fill();
            }
            let puffs = [[4.5, 19.2, 2.9], [8.2, 19.8, 3.0], [12, 20, 3.1], [15.8, 19.9, 3.0], [19.6, 19.6, 2.9], [23, 19, 2.7]];
            for (let i = 0; i < puffs.length; i++) fluff(puffs[i][0], puffs[i][1], puffs[i][2]);
            fluff(23.2, 4.4, 3.4);
        }
    }
}
