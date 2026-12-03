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
    readonly property real restHeight: host.targetLauncherHeight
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

    readonly property var starSpots: {
        let r = Festive.rng(3119);
        let out = [];
        for (let i = 0; i < 9; i++) {
            let fx = 0.06 + (i + 0.25 + r() * 0.5) / 9 * 0.88;
            let fy = (i % 3 === 0) ? (0.08 + r() * 0.16) : (0.28 + r() * 0.56);
            out.push({
                fx: fx,
                fy: fy,
                size: 3.6 + r() * 3.8,
                period: 1200 + Math.floor(r() * 1900),
                gold: r() > 0.35
            });
        }
        return out;
    }

    Rectangle {
        anchors.fill: parent
        radius: decor.host.panelRadius
        topLeftRadius: decor.rTL
        topRightRadius: decor.rTR
        bottomLeftRadius: decor.rBL
        bottomRightRadius: decor.rBR
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Festive.blue.r, Festive.blue.g, Festive.blue.b, 0.08) }
            GradientStop { position: 0.52; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.07) }
            GradientStop { position: 1.0; color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.05) }
        }
    }

    property real auroraBreath: 1.0
    SequentialAnimation on auroraBreath {
        running: decor.running
        loops: Animation.Infinite
        NumberAnimation { to: 0.55; duration: 3400; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.0; duration: 3400; easing.type: Easing.InOutSine }
    }

    Canvas {
        id: auroraCanvas
        width: decor.restWidth
        height: decor.restHeight
        opacity: 0.72 + 0.28 * decor.auroraBreath
        property color cGreen: Festive.green
        property color cBlue: Festive.blue
        property color cGold: Festive.gold
        property real rTL: decor.rTL
        property real rTR: decor.rTR
        property real rBL: decor.rBL
        property real rBR: decor.rBR
        onCGreenChanged: requestPaint()
        onCBlueChanged: requestPaint()
        onCGoldChanged: requestPaint()
        onRTLChanged: requestPaint()
        onRTRChanged: requestPaint()
        onRBLChanged: requestPaint()
        onRBRChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;

            ctx.save();
            decor.traceRoundedRect(ctx, 0, 0, w, h, rTL, rTR, rBR, rBL);
            ctx.clip();

            let topH = Math.min(h * 0.48, 170 * decor.u);
            let g1 = ctx.createLinearGradient(0, 0, w, topH);
            g1.addColorStop(0.0, Qt.rgba(cBlue.r, cBlue.g, cBlue.b, 0.0));
            g1.addColorStop(0.28, Qt.rgba(cGreen.r, cGreen.g, cGreen.b, 0.11));
            g1.addColorStop(0.62, Qt.rgba(cBlue.r, cBlue.g, cBlue.b, 0.09));
            g1.addColorStop(1.0, Qt.rgba(cGreen.r, cGreen.g, cGreen.b, 0.0));

            ctx.beginPath();
            ctx.moveTo(0, topH * 0.18);
            ctx.bezierCurveTo(w * 0.28, topH * 0.52, w * 0.62, topH * 0.05, w, topH * 0.34);
            ctx.lineTo(w, topH * 0.76);
            ctx.bezierCurveTo(w * 0.62, topH * 0.42, w * 0.28, topH * 0.92, 0, topH * 0.56);
            ctx.closePath();
            ctx.fillStyle = g1;
            ctx.fill();

            let g2 = ctx.createRadialGradient(w * (I18n.rtl ? 0.18 : 0.82), h * 0.14, 0, w * (I18n.rtl ? 0.18 : 0.82), h * 0.14, Math.max(w * 0.34, 80 * decor.u));
            g2.addColorStop(0.0, Qt.rgba(cGold.r, cGold.g, cGold.b, 0.07));
            g2.addColorStop(1.0, Qt.rgba(cGold.r, cGold.g, cGold.b, 0.0));
            ctx.fillStyle = g2;
            ctx.fillRect(0, 0, w, h);

            ctx.restore();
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
        alpha: 0.32
        entryEffect: ImageParticle.Fade
    }

    Emitter {
        system: snowSystem
        anchors.fill: parent
        anchors.margins: 12 * decor.u
        enabled: decor.running
        emitRate: Math.max(3, decor.width * decor.height / (240 * decor.u * 240 * decor.u))
        lifeSpan: 4800
        lifeSpanVariation: 1200
        size: 3.4 * decor.u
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
            { lane: 0.08, size: 10, dur: 14800, rot: 1, phase: 0.12 },
            { lane: 0.36, size: 8.5, dur: 16900, rot: -1, phase: 0.58 },
            { lane: 0.67, size: 9.5, dur: 15600, rot: 1, phase: 0.34 },
            { lane: 0.92, size: 11, dur: 13900, rot: -1, phase: 0.79 }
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
            opacity: 0.19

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
                rotation: flakeHost.fall * 260 * flakeHost.modelData.rot
            }
        }
    }

    Canvas {
        id: bottomDrift
        width: decor.restWidth
        height: 26 * decor.u
        y: decor.height - height
        property bool showTrees: decor.restHeight > 90 * decor.u
        onShowTreesChanged: requestPaint()
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        property color pine: Festive.green
        property color gold: Festive.gold
        property bool rtl: I18n.rtl
        property real rTL: decor.rTL
        property real rTR: decor.rTR
        property real rBL: decor.rBL
        property real rBR: decor.rBR
        onSnowChanged: requestPaint()
        onShadeChanged: requestPaint()
        onPineChanged: requestPaint()
        onGoldChanged: requestPaint()
        onRtlChanged: requestPaint()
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

            function miniTree(cx, baseY, th, tw, alpha) {
                ctx.save();
                ctx.globalAlpha = alpha;
                let tiers = 3;
                for (let i = 0; i < tiers; i++) {
                    let f0 = i / tiers;
                    let b = baseY - th * f0 * 0.65;
                    let t = b - th * 0.52;
                    let hw = tw * 0.5 * (1 - f0 * 0.34);
                    ctx.beginPath();
                    ctx.moveTo(cx, t);
                    ctx.lineTo(cx + hw, b);
                    ctx.lineTo(cx - hw, b);
                    ctx.closePath();
                    ctx.fillStyle = Qt.darker(pine, 1.4 + i * 0.15);
                    ctx.fill();
                    ctx.beginPath();
                    ctx.moveTo(cx, t);
                    ctx.lineTo(cx + hw * 0.45, t + (b - t) * 0.38);
                    ctx.lineTo(cx - hw * 0.45, t + (b - t) * 0.38);
                    ctx.closePath();
                    ctx.fillStyle = Qt.rgba(snow.r, snow.g, snow.b, 0.72);
                    ctx.fill();
                }
                ctx.restore();
            }

            if (showTrees && w > 180 * u) {
                let anchorX = rtl ? 22 * u : w - 22 * u;
                let dir = rtl ? 1 : -1;
                miniTree(anchorX + dir * 18 * u, h - 2.5 * u, 11 * u, 7.5 * u, 0.28);
                miniTree(anchorX + dir * 2 * u, h - 2.2 * u, 14.5 * u, 9.5 * u, 0.36);
                miniTree(anchorX + dir * 10 * u, h - 2.0 * u, 12.5 * u, 8.2 * u, 0.32);

                ctx.beginPath();
                ctx.arc(anchorX + dir * 2 * u, h - 17.5 * u, 1.05 * u, 0, Math.PI * 2);
                ctx.fillStyle = Qt.rgba(gold.r, gold.g, gold.b, 0.65);
                ctx.fill();
            }

            function drawDrift(seed, baseH, amp, fill, outline) {
                let r = Festive.rng(seed);
                let step = 38 * u;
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
                    ctx.lineWidth = Math.max(0.6, 0.6 * u);
                    ctx.stroke();
                }
            }

            drawDrift(3141, 5.0 * u, 1.6 * u, Qt.rgba(shade.r, shade.g, shade.b, 0.24), false);
            let g = ctx.createLinearGradient(0, h - 5.0 * u, 0, h);
            g.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.52));
            g.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.56));
            drawDrift(3142, 3.2 * u, 1.2 * u, g, true);

            let r2 = Festive.rng(3143);
            ctx.fillStyle = Qt.rgba(snow.r, snow.g, snow.b, 0.58);
            for (let i = 0; i < w / (42 * u); i++) {
                ctx.beginPath();
                ctx.arc(r2() * w, h - 0.9 * u - r2() * 2.1 * u, (0.4 + r2() * 0.45) * u, 0, Math.PI * 2);
                ctx.fill();
            }

            ctx.restore();
        }
    }
}
