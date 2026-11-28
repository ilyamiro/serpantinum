pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Particles
import "../"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var window
    anchors.fill: parent
    enabled: false

    readonly property bool running: window.visible && visible
    readonly property real u: window.s(1)
    readonly property real cardRadius: ThemeBackend.borderRadius

    readonly property var starSpots: {
        let r = Festive.rng(1225);
        let out = [];
        for (let i = 0; i < 10; i++) {
            let angle = (i / 10) * Math.PI * 2 + r() * 0.45;
            let dist = 0.34 + r() * 0.14;
            out.push({
                fx: 0.5 + Math.cos(angle) * dist,
                fy: 0.44 + Math.sin(angle) * dist * 0.85,
                size: 4 + r() * 4.5,
                period: 1100 + Math.floor(r() * 1700),
                gold: r() > 0.35
            });
        }
        return out;
    }

    Rectangle {
        anchors.fill: parent
        radius: decor.cardRadius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Festive.blue.r, Festive.blue.g, Festive.blue.b, 0.08) }
            GradientStop { position: 0.55; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.09) }
            GradientStop { position: 1.0; color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.06) }
        }
    }

    Canvas {
        id: orbitRings
        anchors.fill: parent
        anchors.bottomMargin: decor.window.s(65)
        opacity: decor.window.currentPower ? 1.0 : 0.0
        visible: opacity > 0.01
        Behavior on opacity { enabled: decor.window.visible; NumberAnimation { duration: 500; easing.type: Easing.InOutQuad } }

        property color frostColor: Festive.snow
        property color starColor: Festive.gold
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onFrostColorChanged: requestPaint()
        onStarColorChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let cx = w / 2, cy = h / 2;
            let u = decor.u;
            let rings = [
                { rx: 170 * u, ry: 104 * u, dash: 5 * u, gap: 7 * u, alpha: 0.14, stars: 8 },
                { rx: 256 * u, ry: 156 * u, dash: 7 * u, gap: 9 * u, alpha: 0.11, stars: 12 }
            ];
            for (let ri = 0; ri < rings.length; ri++) {
                let rg = rings[ri];
                ctx.save();
                ctx.translate(cx, cy);
                ctx.scale(1, rg.ry / rg.rx);
                ctx.beginPath();
                ctx.arc(0, 0, rg.rx, 0, Math.PI * 2);
                ctx.setLineDash([rg.dash, rg.gap]);
                ctx.lineWidth = Math.max(0.8, 1.0 * u);
                ctx.strokeStyle = Qt.rgba(frostColor.r, frostColor.g, frostColor.b, rg.alpha);
                ctx.stroke();
                ctx.restore();

                ctx.setLineDash([]);
                for (let s = 0; s < rg.stars; s++) {
                    let a = (s / rg.stars) * Math.PI * 2 + ri * 0.25;
                    let sx = cx + Math.cos(a) * rg.rx;
                    let sy = cy + Math.sin(a) * rg.ry;
                    let sr = (s % 2 === 0 ? 2.6 : 1.7) * u;
                    ctx.strokeStyle = Qt.rgba(starColor.r, starColor.g, starColor.b, s % 2 === 0 ? 0.34 : 0.22);
                    ctx.lineWidth = Math.max(0.7, 0.8 * u);
                    ctx.lineCap = "round";
                    ctx.beginPath();
                    ctx.moveTo(sx - sr, sy);
                    ctx.lineTo(sx + sr, sy);
                    ctx.moveTo(sx, sy - sr);
                    ctx.lineTo(sx, sy + sr);
                    ctx.stroke();
                }
            }
        }
    }

    Repeater {
        model: decor.starSpots
        delegate: Item {
            id: starItem
            required property var modelData
            x: decor.width * modelData.fx - width / 2
            y: decor.height * modelData.fy - height / 2
            width: modelData.size * decor.u
            height: width
            property real tw: 0.25

            SequentialAnimation on tw {
                running: decor.running
                loops: Animation.Infinite
                NumberAnimation { to: 1.0; duration: starItem.modelData.period; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.25; duration: starItem.modelData.period; easing.type: Easing.InOutSine }
                PauseAnimation { duration: starItem.modelData.period }
            }

            opacity: 0.42 * tw
            scale: 0.55 + 0.45 * tw
            rotation: 45 * tw

            readonly property color sparkColor: modelData.gold ? Festive.gold : Festive.snow

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: Math.max(1, parent.width * 0.16)
                radius: height / 2
                color: starItem.sparkColor
            }
            Rectangle {
                anchors.centerIn: parent
                width: Math.max(1, parent.width * 0.16)
                height: parent.width
                radius: width / 2
                color: starItem.sparkColor
            }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.34
                height: width
                radius: width / 2
                color: Festive.snow
            }
        }
    }

    ParticleSystem {
        id: snowSystem
        anchors.fill: parent
        running: decor.running
    }

    ImageParticle {
        system: snowSystem
        anchors.fill: parent
        source: "qrc:///particleresources/fuzzydot.png"
        color: Festive.snow
        alpha: 0.36
        entryEffect: ImageParticle.Fade
    }

    Emitter {
        system: snowSystem
        anchors.fill: parent
        anchors.margins: Math.max(decor.cardRadius * 0.6, 12 * decor.u)
        enabled: decor.running
        emitRate: Math.max(3, decor.width * decor.height / (210 * decor.u * 210 * decor.u))
        lifeSpan: 4800
        lifeSpanVariation: 1400
        size: 3.8 * decor.u
        sizeVariation: 1.6 * decor.u
        velocity: AngleDirection {
            angle: 90
            angleVariation: 16
            magnitude: 14 * decor.u
            magnitudeVariation: 6 * decor.u
        }
    }

    Wander {
        system: snowSystem
        anchors.fill: parent
        xVariance: 18 * decor.u
        pace: 22 * decor.u
    }

    Repeater {
        model: [
            { lane: 0.09, size: 11, dur: 14500, rot: 1, phase: 0.12 },
            { lane: 0.24, size: 8, dur: 17200, rot: -1, phase: 0.58 },
            { lane: 0.77, size: 9, dur: 16000, rot: 1, phase: 0.34 },
            { lane: 0.91, size: 12, dur: 13800, rot: -1, phase: 0.78 }
        ]
        delegate: Item {
            id: flakeHost
            required property var modelData
            required property int index
            property real fallRaw: modelData.phase
            readonly property real fall: fallRaw % 1
            width: modelData.size * decor.u
            height: width
            x: decor.width * modelData.lane + Math.sin(fall * Math.PI * 3 + index * 1.4) * 14 * decor.u - width / 2
            y: -height + (decor.height + height * 2) * fall
            opacity: 0.26

            NumberAnimation on fallRaw {
                running: decor.running
                from: flakeHost.modelData.phase
                to: flakeHost.modelData.phase + 1
                duration: flakeHost.modelData.dur
                loops: Animation.Infinite
            }

            FestiveSnowflake {
                anchors.fill: parent
                size: parent.width
                rotation: flakeHost.fall * 280 * flakeHost.modelData.rot
            }
        }
    }

    Canvas {
        id: bottomDrift
        anchors.fill: parent
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        property real rad: decor.cardRadius
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onSnowChanged: requestPaint()
        onShadeChanged: requestPaint()
        onRadChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let u = decor.u;

            ctx.save();
            ctx.beginPath();
            ctx.roundedRect(0, 0, w, h, rad, rad);
            ctx.clip();

            function drawDrift(seed, baseH, amp, fill, outline) {
                let r = Festive.rng(seed);
                let step = 36 * u;
                let top = h - baseH;
                let pts = [];
                let px = 0, py = top + (r() - 0.5) * amp;
                pts.push([px, py]);
                while (px < w) {
                    let nx = Math.min(w, px + step * (0.7 + r() * 0.7));
                    let ny = top + (r() - 0.5) * amp;
                    pts.push([nx, ny, (px + nx) / 2, Math.min(py, ny) - amp * (0.4 + r() * 0.55)]);
                    px = nx;
                    py = ny;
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
                    let edgeCol = Qt.darker(shade, 1.3);
                    ctx.beginPath();
                    ctx.moveTo(pts[0][0], pts[0][1]);
                    for (let i = 1; i < pts.length; i++) {
                        ctx.quadraticCurveTo(pts[i][2], pts[i][3], pts[i][0], pts[i][1]);
                    }
                    ctx.strokeStyle = Qt.rgba(edgeCol.r, edgeCol.g, edgeCol.b, 0.35);
                    ctx.lineWidth = Math.max(0.7, 0.8 * u);
                    ctx.stroke();
                }
            }

            drawDrift(1241, 14 * u, 3.8 * u, Qt.rgba(shade.r, shade.g, shade.b, 0.38), false);
            let g = ctx.createLinearGradient(0, h - 13 * u, 0, h);
            g.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.72));
            g.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.78));
            drawDrift(1242, 9 * u, 3.0 * u, g, true);

            let r2 = Festive.rng(1243);
            ctx.fillStyle = Qt.rgba(snow.r, snow.g, snow.b, 0.85);
            for (let i = 0; i < w / (20 * u); i++) {
                ctx.beginPath();
                ctx.arc(r2() * w, h - 1.5 * u - r2() * 5.5 * u, (0.6 + r2() * 0.7) * u, 0, Math.PI * 2);
                ctx.fill();
            }

            ctx.restore();
        }
    }
}
