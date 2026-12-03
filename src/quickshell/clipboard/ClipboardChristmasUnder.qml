pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Particles
import "../"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var host
    anchors.fill: parent
    enabled: false

    readonly property bool running: host.christmasRunning && visible
    readonly property real u: host.s(1)
    readonly property real restWidth: host.baseLauncherWidth
    readonly property real rTL: host.cornerTopLeft
    readonly property real rTR: host.cornerTopRight
    readonly property real rBL: host.cornerBottomLeft
    readonly property real rBR: host.cornerBottomRight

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

    Rectangle {
        anchors.fill: parent
        radius: decor.host.panelRadius
        topLeftRadius: decor.rTL
        topRightRadius: decor.rTR
        bottomLeftRadius: decor.rBL
        bottomRightRadius: decor.rBR
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Festive.blue.r, Festive.blue.g, Festive.blue.b, 0.06) }
            GradientStop { position: 0.55; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.06) }
            GradientStop { position: 1.0; color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.04) }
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
        alpha: 0.28
        entryEffect: ImageParticle.Fade
    }

    Emitter {
        system: snowSystem
        anchors.fill: parent
        anchors.margins: 12 * decor.u
        enabled: decor.running
        emitRate: Math.max(2, decor.width * decor.height / (290 * decor.u * 290 * decor.u))
        lifeSpan: 5000
        lifeSpanVariation: 1200
        size: 3.2 * decor.u
        sizeVariation: 1.2 * decor.u
        velocity: AngleDirection {
            angle: 90
            angleVariation: 16
            magnitude: 12 * decor.u
            magnitudeVariation: 4 * decor.u
        }
    }

    Wander {
        system: snowSystem
        anchors.fill: parent
        xVariance: 14 * decor.u
        pace: 18 * decor.u
    }

    Repeater {
        model: [
            { lane: 0.12, size: 9.5, dur: 15600, rot: 1, phase: 0.15 },
            { lane: 0.54, size: 8.5, dur: 17200, rot: -1, phase: 0.62 },
            { lane: 0.88, size: 10.0, dur: 14600, rot: 1, phase: 0.38 }
        ]
        delegate: Item {
            id: flakeHost
            required property var modelData
            required property int index
            property real fallRaw: modelData.phase
            readonly property real fall: fallRaw % 1
            width: modelData.size * decor.u
            height: width
            x: decor.width * modelData.lane + Math.sin(fall * Math.PI * 3 + index * 1.6) * 11 * decor.u - width / 2
            y: -height + (decor.height + height * 2) * fall
            opacity: 0.16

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
                rotation: flakeHost.fall * 240 * flakeHost.modelData.rot
            }
        }
    }

    Canvas {
        id: bottomDrift
        width: decor.restWidth
        height: 24 * decor.u
        y: decor.height - height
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
                    pts.push([nx, ny, (px + nx) / 2, Math.min(py, ny) - amp * (0.4 + r() * 0.5)]);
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
                    ctx.strokeStyle = Qt.rgba(edgeCol.r, edgeCol.g, edgeCol.b, 0.22);
                    ctx.lineWidth = Math.max(0.6, 0.55 * u);
                    ctx.stroke();
                }
            }

            drawDrift(4121, 4.2 * u, 1.4 * u, Qt.rgba(shade.r, shade.g, shade.b, 0.22), false);
            let g = ctx.createLinearGradient(0, h - 4.2 * u, 0, h);
            g.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.48));
            g.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.52));
            drawDrift(4122, 2.8 * u, 1.1 * u, g, true);

            let r2 = Festive.rng(4123);
            ctx.fillStyle = Qt.rgba(snow.r, snow.g, snow.b, 0.55);
            for (let i = 0; i < w / (48 * u); i++) {
                ctx.beginPath();
                ctx.arc(r2() * w, h - 0.8 * u - r2() * 1.8 * u, (0.38 + r2() * 0.4) * u, 0, Math.PI * 2);
                ctx.fill();
            }

            ctx.restore();
        }
    }
}
