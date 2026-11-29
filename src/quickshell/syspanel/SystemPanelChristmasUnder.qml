pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Particles
import "../"
import "../reusables"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var panel
    required property var sidebar
    anchors.fill: parent
    enabled: false

    readonly property bool running: panel.visible && visible
    readonly property real u: panel.s(1)
    readonly property real tlRad: sidebar ? sidebar.topLeftRadius : 0
    readonly property real trRad: sidebar ? sidebar.topRightRadius : 0
    readonly property real brRad: sidebar ? sidebar.bottomRightRadius : 0
    readonly property real blRad: sidebar ? sidebar.bottomLeftRadius : 0

    function panelPath(ctx, x, y, w, h, tl, tr, br, bl) {
        let maxR = Math.min(w, h) / 2;
        let rtl = Math.max(0, Math.min(tl, maxR));
        let rtr = Math.max(0, Math.min(tr, maxR));
        let rbr = Math.max(0, Math.min(br, maxR));
        let rbl = Math.max(0, Math.min(bl, maxR));
        ctx.beginPath();
        ctx.moveTo(x + rtl, y);
        ctx.lineTo(x + w - rtr, y);
        if (rtr > 0) ctx.arcTo(x + w, y, x + w, y + rtr, rtr);
        ctx.lineTo(x + w, y + h - rbr);
        if (rbr > 0) ctx.arcTo(x + w, y + h, x + w - rbr, y + h, rbr);
        ctx.lineTo(x + rbl, y + h);
        if (rbl > 0) ctx.arcTo(x, y + h, x, y + h - rbl, rbl);
        ctx.lineTo(x, y + rtl);
        if (rtl > 0) ctx.arcTo(x, y, x + rtl, y, rtl);
        ctx.closePath();
    }

    readonly property var starSpots: {
        let r = Festive.rng(2025);
        let out = [];
        for (let i = 0; i < 8; i++) {
            out.push({
                fx: 0.08 + r() * 0.84,
                fy: 0.1 + (i / 8) * 0.78 + r() * 0.06,
                size: 4 + r() * 4,
                period: 1100 + Math.floor(r() * 1700),
                gold: r() > 0.4
            });
        }
        return out;
    }

    Rectangle {
        anchors.fill: parent
        topLeftRadius: decor.tlRad
        topRightRadius: decor.trRad
        bottomRightRadius: decor.brRad
        bottomLeftRadius: decor.blRad
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Festive.blue.r, Festive.blue.g, Festive.blue.b, 0.07) }
            GradientStop { position: 0.52; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.08) }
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
        anchors.margins: 10 * decor.u
        enabled: decor.running
        emitRate: Math.max(3, decor.width * decor.height / (230 * decor.u * 230 * decor.u))
        lifeSpan: 5200
        lifeSpanVariation: 1500
        size: 3.6 * decor.u
        sizeVariation: 1.5 * decor.u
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
        xVariance: 16 * decor.u
        pace: 22 * decor.u
    }

    Repeater {
        model: [
            { lane: 0.12, size: 10, dur: 15000, rot: 1, phase: 0.15 },
            { lane: 0.36, size: 8, dur: 17500, rot: -1, phase: 0.62 },
            { lane: 0.68, size: 9, dur: 16200, rot: 1, phase: 0.38 },
            { lane: 0.89, size: 11, dur: 14200, rot: -1, phase: 0.81 }
        ]
        delegate: Item {
            id: flakeHost
            required property var modelData
            required property int index
            property real fallRaw: modelData.phase
            readonly property real fall: fallRaw % 1
            width: modelData.size * decor.u
            height: width
            x: decor.width * modelData.lane + Math.sin(fall * Math.PI * 3 + index * 1.4) * 12 * decor.u - width / 2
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
        property real tl: decor.tlRad
        property real tr: decor.trRad
        property real br: decor.brRad
        property real bl: decor.blRad
        onSnowChanged: requestPaint()
        onShadeChanged: requestPaint()
        onTlChanged: requestPaint()
        onTrChanged: requestPaint()
        onBrChanged: requestPaint()
        onBlChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let u = decor.u;

            ctx.save();
            decor.panelPath(ctx, 0, h - 10000, w, 10000, tl, tr, br, bl);
            ctx.clip();

            function drawDrift(seed, baseH, amp, fill, outline) {
                let r = Festive.rng(seed);
                let step = 32 * u;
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

            drawDrift(2041, 10 * u, 3.0 * u, Qt.rgba(shade.r, shade.g, shade.b, 0.36), false);
            let g = ctx.createLinearGradient(0, h - 9 * u, 0, h);
            g.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.72));
            g.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.78));
            drawDrift(2042, 6.5 * u, 2.2 * u, g, true);

            let r2 = Festive.rng(2043);
            ctx.fillStyle = Qt.rgba(snow.r, snow.g, snow.b, 0.85);
            for (let i = 0; i < w / (18 * u); i++) {
                ctx.beginPath();
                ctx.arc(r2() * w, h - 1.2 * u - r2() * 4.2 * u, (0.55 + r2() * 0.65) * u, 0, Math.PI * 2);
                ctx.fill();
            }

            ctx.restore();
        }
    }
}
