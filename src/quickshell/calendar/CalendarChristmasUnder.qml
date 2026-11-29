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
    readonly property real rTL: popup.cornerTopLeft
    readonly property real rTR: popup.cornerTopRight
    readonly property real rBL: popup.cornerBottomLeft
    readonly property real rBR: popup.cornerBottomRight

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

    readonly property var starSpots: {
        let r = Festive.rng(2512);
        let out = [];
        let count = popup.vertical ? 10 : 12;
        for (let i = 0; i < count; i++) {
            let fx = 0.06 + (i + 0.2 + r() * 0.6) / count * 0.88;
            let fy = 0.08 + r() * 0.36;
            out.push({
                fx: fx,
                fy: fy,
                size: 4 + r() * 4.5,
                period: 1200 + Math.floor(r() * 1800),
                gold: r() > 0.35
            });
        }
        return out;
    }

    Rectangle {
        anchors.fill: parent
        radius: decor.popup.panelRadius
        topLeftRadius: decor.rTL
        topRightRadius: decor.rTR
        bottomLeftRadius: decor.rBL
        bottomRightRadius: decor.rBR
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Festive.blue.r, Festive.blue.g, Festive.blue.b, 0.07) }
            GradientStop { position: 0.55; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.07) }
            GradientStop { position: 1.0; color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.05) }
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
        alpha: 0.34
        entryEffect: ImageParticle.Fade
    }

    Emitter {
        system: snowSystem
        anchors.fill: parent
        anchors.margins: 12 * decor.u
        enabled: decor.running
        emitRate: Math.max(3, decor.width * decor.height / (220 * decor.u * 220 * decor.u))
        lifeSpan: 5000
        lifeSpanVariation: 1400
        size: 3.6 * decor.u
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
            { lane: 0.07, size: 11, dur: 15200, rot: 1, phase: 0.15 },
            { lane: 0.32, size: 9, dur: 17400, rot: -1, phase: 0.62 },
            { lane: 0.68, size: 10, dur: 16100, rot: 1, phase: 0.37 },
            { lane: 0.93, size: 12, dur: 14400, rot: -1, phase: 0.81 }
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
        property real rTL: decor.rTL
        property real rTR: decor.rTR
        property real rBL: decor.rBL
        property real rBR: decor.rBR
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
            decor.traceRoundedRect(ctx, 0, h - 10000, w, 10000, rTL, rTR, rBR, rBL);
            ctx.clip();

            function drawDrift(seed, baseH, amp, fill, outline) {
                let r = Festive.rng(seed);
                let step = 40 * u;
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
                    ctx.strokeStyle = Qt.rgba(edgeCol.r, edgeCol.g, edgeCol.b, 0.24);
                    ctx.lineWidth = Math.max(0.6, 0.65 * u);
                    ctx.stroke();
                }
            }

            drawDrift(2541, 5.5 * u, 1.8 * u, Qt.rgba(shade.r, shade.g, shade.b, 0.24), false);
            let g = ctx.createLinearGradient(0, h - 5.5 * u, 0, h);
            g.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.52));
            g.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.58));
            drawDrift(2542, 3.5 * u, 1.4 * u, g, true);

            let r2 = Festive.rng(2543);
            ctx.fillStyle = Qt.rgba(snow.r, snow.g, snow.b, 0.58);
            for (let i = 0; i < w / (40 * u); i++) {
                ctx.beginPath();
                ctx.arc(r2() * w, h - 1.0 * u - r2() * 2.4 * u, (0.45 + r2() * 0.5) * u, 0, Math.PI * 2);
                ctx.fill();
            }

            ctx.restore();
        }
    }
}
