pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Particles
import "../"
import "../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent
    enabled: false

    readonly property real u: Scaler.s(1)
    readonly property real cardRadius: ThemeBackend.clampedBorderRadius

    readonly property color holly: "#3fae5a"
    readonly property color berry: "#d62839"
    readonly property color gold: "#f6c945"
    readonly property color snow: "#fbfdff"
    readonly property color snowShade: "#c9d8ee"

    Item {
        anchors.fill: parent
        clip: true

        ParticleSystem { id: snowSystem; anchors.fill: parent; running: root.visible }
        ImageParticle {
            system: snowSystem
            anchors.fill: parent
            source: "qrc:///particleresources/fuzzydot.png"
            color: root.snow
            alpha: 0.5
            entryEffect: ImageParticle.Fade
        }
        Emitter {
            system: snowSystem
            width: parent.width
            height: 1
            y: -4 * root.u
            emitRate: 9
            lifeSpan: 7000
            size: 4.2 * root.u
            sizeVariation: 2 * root.u
            velocity: AngleDirection { angle: 90; angleVariation: 14; magnitude: 26 * root.u; magnitudeVariation: 10 * root.u }
        }
        Wander { system: snowSystem; anchors.fill: parent; xVariance: 22 * root.u; pace: 26 * root.u }

        Canvas {
            id: drift
            anchors.fill: parent
            property color s1: root.snow
            property color s2: root.snowShade
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let w = width, h = height, u = root.u;
                if (w <= 0 || h <= 0) return;
                ctx.beginPath();
                ctx.roundedRect(0, 0, w, h, root.cardRadius, root.cardRadius);
                ctx.clip();
                let r = Festive.rng(2512);
                let top = h - 8 * u;
                ctx.beginPath();
                ctx.moveTo(0, h);
                let px = 0;
                ctx.lineTo(0, top);
                while (px < w) {
                    let nx = Math.min(w, px + 44 * u * (0.7 + r() * 0.7));
                    ctx.quadraticCurveTo((px + nx) / 2, top - (2 + r() * 4) * u, nx, top + (r() - 0.5) * 2 * u);
                    px = nx;
                }
                ctx.lineTo(w, h);
                ctx.closePath();
                let g = ctx.createLinearGradient(0, top - 6 * u, 0, h);
                g.addColorStop(0, Qt.rgba(s1.r, s1.g, s1.b, 0.85));
                g.addColorStop(1, Qt.rgba(s2.r, s2.g, s2.b, 0.8));
                ctx.fillStyle = g;
                ctx.fill();
            }
        }
    }

    Item {
        id: garland
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 34 * root.u

        readonly property real inset: 30 * root.u
        readonly property real sag: 14 * root.u
        readonly property real hookY: 7 * root.u
        readonly property int swags: 4

        function point(i, t) {
            let span = (width - 2 * inset) / swags;
            return { x: inset + span * (i + t), y: hookY + sag * 4 * t * (1 - t), a: Math.atan2(sag * 4 * (1 - 2 * t), span) };
        }

        Canvas {
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                if (width <= 0) return;
                let u = root.u;
                let r = Festive.rng(2511);
                let dark = "#123d22", mid = "#2b7a3f", light = "#4fb365";
                ctx.lineCap = "round";
                for (let i = 0; i < garland.swags; i++) {
                    ctx.beginPath();
                    for (let t = 0; t <= 1.0001; t += 0.02) {
                        let p = garland.point(i, t);
                        if (t === 0) ctx.moveTo(p.x, p.y); else ctx.lineTo(p.x, p.y);
                    }
                    ctx.strokeStyle = dark;
                    ctx.lineWidth = 3.4 * u;
                    ctx.stroke();
                    let span = (width - 2 * garland.inset) / garland.swags;
                    let n = Math.ceil(span / (1.7 * u));
                    let tones = [light, mid, dark];
                    for (let c = 0; c < 3; c++) {
                        ctx.strokeStyle = tones[c];
                        ctx.lineWidth = Math.max(0.8, 0.95 * u);
                        ctx.beginPath();
                        for (let k = c; k <= n; k += 3) {
                            let p = garland.point(i, k / n);
                            let ang = p.a + (k % 2 === 0 ? 1 : -1) * (0.9 + r() * 0.5) + (r() < 0.5 ? Math.PI : 0);
                            let len = 4.4 * u * (0.7 + r() * 0.5);
                            ctx.moveTo(p.x, p.y);
                            ctx.lineTo(p.x + Math.cos(ang) * len, p.y + Math.sin(ang) * len);
                        }
                        ctx.stroke();
                    }
                }
                for (let i = 1; i < garland.swags; i++) {
                    let p = garland.point(i, 0);
                    ctx.beginPath();
                    ctx.arc(p.x, p.y, 3.2 * u, 0, Math.PI * 2);
                    ctx.fillStyle = root.berry;
                    ctx.fill();
                    ctx.beginPath();
                    ctx.arc(p.x - 0.9 * u, p.y - 0.9 * u, 1.1 * u, 0, Math.PI * 2);
                    ctx.fillStyle = Qt.rgba(1, 1, 1, 0.55);
                    ctx.fill();
                }
            }
        }

        Repeater {
            model: {
                let out = [];
                let colors = [root.berry, root.gold, root.holly, "#a8d8f0"];
                let ts = [0.2, 0.5, 0.8];
                let k = 0;
                for (let i = 0; i < garland.swags; i++) {
                    for (let j = 0; j < ts.length; j++) {
                        out.push({ i: i, t: ts[j], c: colors[k % colors.length], period: 900 + (k * 337) % 1300, tilt: ((k * 53) % 21) - 10 });
                        k++;
                    }
                }
                return out;
            }
            delegate: FestiveBulb {
                required property var modelData
                readonly property var p: garland.width > 0 ? garland.point(modelData.i, modelData.t) : ({ x: 0, y: 0 })
                u: 1.25 * root.u
                x: p.x - width / 2
                y: p.y + 0.8 * root.u
                rotation: modelData.tilt
                transformOrigin: Item.Top
                bulbColor: modelData.c
                period: modelData.period
                running: root.visible
            }
        }

        FestiveHolly {
            u: 1.4 * root.u
            x: 6 * root.u
            y: 3 * root.u
            leafColor: root.holly
            berryColor: root.berry
        }
        FestiveHolly {
            u: 1.4 * root.u
            mirrored: true
            x: garland.width - width - 6 * root.u
            y: 3 * root.u
            leafColor: root.holly
            berryColor: root.berry
        }
    }
}
