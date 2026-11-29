pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Particles
import "../"
import "../reusables"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var popup
    anchors.fill: parent
    enabled: false

    readonly property bool running: popup.visible && visible
    readonly property real u: popup.s(1)
    readonly property real cardRadius: ThemeBackend.borderRadius

    readonly property var starSpots: {
        let r = Festive.rng(3119);
        let out = [];
        for (let i = 0; i < 6; i++) {
            out.push({
                fx: 0.1 + r() * 0.8,
                fy: 0.14 + (i / 6) * 0.72 + (r() - 0.5) * 0.08,
                size: 3.6 + r() * 3.8,
                period: 1200 + Math.floor(r() * 1600),
                gold: r() > 0.35
            });
        }
        return out;
    }

    Rectangle {
        anchors.fill: parent
        radius: decor.cardRadius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, ThemeBackend.glassActive ? 0.06 : 0.10) }
            GradientStop { position: 0.55; color: "transparent" }
            GradientStop { position: 1.0; color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, ThemeBackend.glassActive ? 0.04 : 0.07) }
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

            opacity: 0.38 * tw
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
        alpha: 0.34
        entryEffect: ImageParticle.Fade
    }

    Emitter {
        system: snowSystem
        anchors.fill: parent
        anchors.margins: Math.max(decor.cardRadius * 0.5, 10 * decor.u)
        enabled: decor.running
        emitRate: Math.max(2.5, decor.width * decor.height / (220 * decor.u * 220 * decor.u))
        lifeSpan: 4800
        lifeSpanVariation: 1400
        size: 3.5 * decor.u
        sizeVariation: 1.4 * decor.u
        velocity: AngleDirection {
            angle: 90
            angleVariation: 16
            magnitude: 13 * decor.u
            magnitudeVariation: 5 * decor.u
        }
    }

    Wander {
        system: snowSystem
        anchors.fill: parent
        xVariance: 16 * decor.u
        pace: 20 * decor.u
    }

    Repeater {
        model: [
            { lane: 0.08, size: 10, dur: 15200, rot: 1, phase: 0.14 },
            { lane: 0.52, size: 8, dur: 17800, rot: -1, phase: 0.56 },
            { lane: 0.92, size: 11, dur: 14400, rot: 1, phase: 0.82 }
        ]
        delegate: Item {
            id: flakeHost
            required property var modelData
            required property int index
            property real fallRaw: modelData.phase
            readonly property real fall: fallRaw % 1
            width: modelData.size * decor.u
            height: width
            x: decor.width * modelData.lane + Math.sin(fall * Math.PI * 3 + index * 1.6) * 12 * decor.u - width / 2
            y: -height + (decor.height + height * 2) * fall
            opacity: 0.22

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

    SettledCanvas {
        id: bottomDrift
        targetWidth: decor.width
        targetHeight: 24 * decor.u
        y: decor.height - targetHeight
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        property real rad: decor.cardRadius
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
            ctx.roundedRect(0, h - 10000, w, 10000, rad, rad);
            ctx.clip();

            function drawDrift(seed, baseH, amp, fill, outline) {
                let r = Festive.rng(seed);
                let step = 30 * u;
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
                    ctx.strokeStyle = Qt.rgba(edgeCol.r, edgeCol.g, edgeCol.b, 0.34);
                    ctx.lineWidth = Math.max(0.7, 0.75 * u);
                    ctx.stroke();
                }
            }

            drawDrift(3137, 11.5 * u, 3.0 * u, Qt.rgba(shade.r, shade.g, shade.b, 0.34), false);
            let g = ctx.createLinearGradient(0, h - 10 * u, 0, h);
            g.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.68));
            g.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.74));
            drawDrift(3163, 7.5 * u, 2.4 * u, g, true);

            let r2 = Festive.rng(3181);
            ctx.fillStyle = Qt.rgba(snow.r, snow.g, snow.b, 0.8);
            for (let i = 0; i < w / (20 * u); i++) {
                ctx.beginPath();
                ctx.arc(r2() * w, h - 1.5 * u - r2() * 4.5 * u, (0.55 + r2() * 0.6) * u, 0, Math.PI * 2);
                ctx.fill();
            }

            ctx.restore();
        }
    }
}
