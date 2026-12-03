import QtQuick
import QtQuick.Particles
import "../../"
import "../../reusables"

Item {
    id: decor
    required property var card
    anchors.fill: parent

    readonly property int seed: 1 + Math.floor(card.timestamp) % 9973
    readonly property real iconBoxX: I18n.rtl ? width - card.s(10) - card.s(40) : card.s(10)
    readonly property real iconBoxY: card.contentTopPad

    readonly property var sparkleSpots: {
        let r = Festive.rng(seed + 13);
        let out = [];
        for (let i = 0; i < 5; i++) {
            out.push({ fx: 0.12 + r() * 0.8, fy: 0.3 + r() * 0.5, size: 5 + r() * 5, period: 900 + Math.floor(r() * 1600) });
        }
        return out;
    }

    Rectangle {
        anchors.fill: parent
        radius: decor.card.cardRadius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.12) }
            GradientStop { position: 0.55; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.10) }
        }
    }

    SettledCanvas {
        id: etchCanvas
        targetWidth: parent.width
        targetHeight: parent.height
        property color ink: ThemeBackend.text
        onInkChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || height <= 0) return;
            let r = Festive.rng(decor.seed + 3);
            let step = decor.card.s(34);
            ctx.strokeStyle = Qt.rgba(ink.r, ink.g, ink.b, 0.06);
            ctx.lineWidth = Math.max(0.8, decor.card.s(0.8));
            ctx.lineCap = "round";
            for (let gy = step * 0.5; gy < height; gy += step) {
                for (let gx = step * 0.5; gx < width; gx += step) {
                    let cx = gx + (r() - 0.5) * step * 0.6;
                    let cy = gy + (r() - 0.5) * step * 0.6;
                    let L = decor.card.s(3 + r() * 4);
                    let rot = r() * Math.PI;
                    ctx.beginPath();
                    for (let a = 0; a < 6; a++) {
                        let ang = rot + a * Math.PI / 3;
                        let ex = cx + Math.cos(ang) * L, ey = cy + Math.sin(ang) * L;
                        ctx.moveTo(cx, cy);
                        ctx.lineTo(ex, ey);
                        let bx = cx + Math.cos(ang) * L * 0.6, by = cy + Math.sin(ang) * L * 0.6;
                        ctx.moveTo(bx, by);
                        ctx.lineTo(bx + Math.cos(ang + 0.7) * L * 0.35, by + Math.sin(ang + 0.7) * L * 0.35);
                        ctx.moveTo(bx, by);
                        ctx.lineTo(bx + Math.cos(ang - 0.7) * L * 0.35, by + Math.sin(ang - 0.7) * L * 0.35);
                    }
                    ctx.stroke();
                }
            }
        }
    }

    Repeater {
        model: decor.sparkleSpots
        delegate: Item {
            x: decor.width * modelData.fx - width / 2
            y: decor.height * modelData.fy - height / 2
            width: decor.card.s(modelData.size)
            height: width
            property real tw: 0.2
            SequentialAnimation on tw {
                running: decor.card.decorActive
                loops: Animation.Infinite
                NumberAnimation { to: 1.0; duration: modelData.period; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.2; duration: modelData.period; easing.type: Easing.InOutSine }
                PauseAnimation { duration: modelData.period }
            }
            opacity: 0.55 * tw
            scale: 0.5 + 0.5 * tw
            rotation: 45 * tw
            Rectangle { anchors.centerIn: parent; width: parent.width; height: Math.max(1, parent.width * 0.14); radius: height / 2; color: Festive.gold }
            Rectangle { anchors.centerIn: parent; width: Math.max(1, parent.width * 0.14); height: parent.width; radius: width / 2; color: Festive.gold }
            Rectangle { anchors.centerIn: parent; width: parent.width * 0.32; height: width; radius: width / 2; color: Qt.lighter(Festive.gold, 1.3) }
        }
    }

    ParticleSystem {
        id: snowSystem
        anchors.fill: parent
        running: decor.card.decorActive
    }

    ImageParticle {
        system: snowSystem
        anchors.fill: parent
        source: "qrc:///particleresources/fuzzydot.png"
        color: Festive.snow
        alpha: 1.0
        entryEffect: ImageParticle.Fade
    }

    Emitter {
        system: snowSystem
        anchors.fill: parent
        emitRate: Math.max(4, decor.width * decor.height / (decor.card.s(30) * decor.card.s(30)) / 4)
        lifeSpan: 4000
        lifeSpanVariation: 1000
        size: decor.card.s(6)
        sizeVariation: decor.card.s(3)
        velocity: AngleDirection {
            angle: 90
            angleVariation: 16
            magnitude: decor.card.s(15)
            magnitudeVariation: decor.card.s(7)
        }
    }

    Wander {
        system: snowSystem
        anchors.fill: parent
        xVariance: decor.card.s(16)
        pace: decor.card.s(24)
    }

    Repeater {
        model: 3
        delegate: Text {
            property real fallRaw: index / 3
            readonly property real fall: fallRaw % 1
            NumberAnimation on fallRaw {
                running: decor.card.decorActive
                from: index / 3
                to: index / 3 + 1
                duration: 11000 + index * 2700
                loops: Animation.Infinite
            }
            x: decor.width * (0.2 + index * 0.3) + Math.sin(fall * Math.PI * 3 + index) * decor.card.s(14) - width / 2
            y: -decor.card.s(18) + (decor.height + decor.card.s(36)) * fall
            rotation: fall * 300 * (index % 2 === 0 ? 1 : -1)
            text: ""
            font.family: ThemeBackend.iconFont
            font.pixelSize: decor.card.s(9 + index * 3)
            color: Festive.snow
            opacity: 0.2
        }
    }

    Canvas {
        id: snowman
        readonly property real u: decor.card.s(1)
        width: 30 * u
        height: 28 * u
        x: decor.iconBoxX + decor.card.s(20) - width / 2
        y: decor.height - height - decor.card.s(1)
        readonly property real room: decor.height - (decor.iconBoxY + decor.card.s(40)) - decor.card.s(2)
        visible: decor.card.showIcon && opacity > 0
        opacity: Math.max(0, Math.min(1, (room - height * 0.55) / (height * 0.25)))
        transformOrigin: Item.Bottom
        property real wobble: 0
        SequentialAnimation on wobble {
            running: decor.card.decorActive && snowman.visible
            loops: Animation.Infinite
            NumberAnimation { to: 1; duration: 1600; easing.type: Easing.InOutSine }
            NumberAnimation { to: -1; duration: 1600; easing.type: Easing.InOutSine }
        }
        rotation: wobble * 3
        property color scarf: Festive.red
        onUChanged: requestPaint()
        onScarfChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            ctx.scale(u, u);
            function ball(x, y, rad) {
                let g = ctx.createRadialGradient(x - rad * 0.35, y - rad * 0.4, rad * 0.1, x, y, rad);
                g.addColorStop(0, "#ffffff");
                g.addColorStop(0.7, "#eef3fb");
                g.addColorStop(1, "#b9c8e0");
                ctx.beginPath();
                ctx.arc(x, y, rad, 0, Math.PI * 2);
                ctx.fillStyle = g;
                ctx.fill();
            }
            ctx.strokeStyle = "#6b4a2e";
            ctx.lineWidth = 1.1;
            ctx.lineCap = "round";
            ctx.beginPath();
            ctx.moveTo(10.5, 14.5); ctx.lineTo(3.5, 10.5); ctx.moveTo(5.5, 11.6); ctx.lineTo(4.2, 8.8);
            ctx.moveTo(19.5, 14.5); ctx.lineTo(26.5, 11); ctx.moveTo(24.4, 12); ctx.lineTo(26.2, 9.4);
            ctx.stroke();
            ball(15, 21.5, 6.5);
            ball(15, 13.8, 4.9);
            ball(15, 7.6, 3.7);
            ctx.fillStyle = scarf;
            ctx.beginPath();
            ctx.moveTo(11.2, 10.3); ctx.quadraticCurveTo(15, 12.2, 18.8, 10.3); ctx.lineTo(18.8, 11.9); ctx.quadraticCurveTo(15, 13.6, 11.2, 11.9);
            ctx.closePath(); ctx.fill();
            ctx.beginPath();
            ctx.moveTo(17, 11.4); ctx.lineTo(19.4, 16.2); ctx.lineTo(17.6, 16.4); ctx.lineTo(16, 12);
            ctx.closePath(); ctx.fill();
            ctx.fillStyle = "#1c1c22";
            ctx.fillRect(11.2, 3.6, 7.6, 1.1);
            ctx.fillRect(12.4, -0.6, 5.2, 4.4);
            ctx.fillStyle = scarf;
            ctx.fillRect(12.4, 2.6, 5.2, 0.9);
            ctx.fillStyle = "#1c1c22";
            let dots = [[13.7, 7], [16.3, 7], [15, 13.4], [15, 15.6], [15, 19.6], [15, 22.2]];
            for (let i = 0; i < dots.length; i++) {
                ctx.beginPath();
                ctx.arc(dots[i][0], dots[i][1], i < 2 ? 0.55 : 0.65, 0, Math.PI * 2);
                ctx.fill();
            }
            ctx.fillStyle = "#f08a24";
            ctx.beginPath();
            ctx.moveTo(15, 7.9); ctx.lineTo(18.8, 8.7); ctx.lineTo(15, 9.1);
            ctx.closePath(); ctx.fill();
        }
    }

    SettledCanvas {
        id: driftCanvas
        targetWidth: parent.width
        targetHeight: parent.height
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            function drift(seed, baseH, amp, fill) {
                let r = Festive.rng(seed);
                let step = decor.card.s(16);
                let top = h - baseH;
                ctx.beginPath();
                ctx.moveTo(0, h);
                let px = 0, py = top + (r() - 0.5) * amp;
                ctx.lineTo(px, py);
                while (px < w) {
                    let nx = Math.min(w, px + step * (0.7 + r() * 0.7));
                    let ny = top + (r() - 0.5) * amp;
                    ctx.quadraticCurveTo((px + nx) / 2, Math.min(py, ny) - amp * (0.4 + r() * 0.6), nx, ny);
                    px = nx; py = ny;
                }
                ctx.lineTo(w, h);
                ctx.closePath();
                ctx.fillStyle = fill;
                ctx.fill();
            }
            drift(decor.seed + 21, decor.card.s(11), decor.card.s(3), Qt.rgba(shade.r, shade.g, shade.b, 0.55));
            let g = ctx.createLinearGradient(0, h - decor.card.s(12), 0, h);
            g.addColorStop(0, snow);
            g.addColorStop(1, shade);
            drift(decor.seed + 22, decor.card.s(7), decor.card.s(2.6), g);
            let r2 = Festive.rng(decor.seed + 23);
            ctx.fillStyle = "#ffffff";
            for (let i = 0; i < w / decor.card.s(12); i++) {
                ctx.beginPath();
                ctx.arc(r2() * w, h - decor.card.s(1.5) - r2() * decor.card.s(4), decor.card.s(0.5 + r2() * 0.6), 0, Math.PI * 2);
                ctx.fill();
            }
            ctx.globalCompositeOperation = "destination-in";
            ctx.beginPath();
            ctx.roundedRect(0, 0, w, h, decor.card.cardRadius, decor.card.cardRadius);
            ctx.fillStyle = "#000000";
            ctx.fill();
        }
    }
}
