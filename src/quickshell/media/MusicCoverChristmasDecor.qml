pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var root
    anchors.fill: parent
    enabled: false

    readonly property bool running: root.active && visible
    readonly property bool playing: Boolean(root.targetPlayer && root.targetPlayer.isPlaying)
    readonly property real u: root.s(1)
    readonly property real sizeScale: width > 0 ? width / (192 * u) : 1.0

    Canvas {
        id: candyRing
        anchors.fill: parent
        opacity: decor.playing ? 0.92 : 0.62
        Behavior on opacity { enabled: decor.root.active; NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
        property color stripe: Festive.red
        property color cream: Festive.cream
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onStripeChanged: requestPaint()
        onCreamChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let u = decor.u;
            let lw = Math.max(1.5, 2.2 * u);
            let r = Math.min(w, h) / 2 - lw / 2;
            if (r <= 1) return;
            let cx = w / 2, cy = h / 2;
            ctx.lineWidth = lw;
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2);
            ctx.strokeStyle = cream;
            ctx.stroke();

            let dash = Math.max(3, 6.2 * u);
            ctx.setLineDash([dash, dash]);
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2);
            ctx.strokeStyle = stripe;
            ctx.stroke();
        }
    }

    Item {
        id: rimLights
        anchors.fill: parent
        opacity: decor.playing ? 0.95 : 0.45
        Behavior on opacity { enabled: decor.root.active; NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }

        Repeater {
            model: 8
            delegate: Item {
                id: lightDot
                required property int index
                readonly property var bulbColors: [Festive.red, Festive.gold, Festive.green, Festive.blue]
                readonly property color lightColor: bulbColors[index % bulbColors.length]
                readonly property real angle: (index / 8) * Math.PI * 2 + 0.25
                readonly property real orbitR: decor.width / 2 - 1.0 * decor.u
                readonly property real dotSize: Math.max(2.6, 3.6 * decor.u * decor.sizeScale)
                property real glow: 1.0

                width: dotSize * 3.2
                height: width
                x: decor.width / 2 + Math.cos(angle) * orbitR - width / 2
                y: decor.height / 2 + Math.sin(angle) * orbitR - height / 2

                SequentialAnimation on glow {
                    running: decor.running && decor.playing
                    loops: Animation.Infinite
                    PauseAnimation { duration: (lightDot.index * 310) % 1200 }
                    NumberAnimation { to: 0.3; duration: 750 + lightDot.index * 95; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0; duration: 750 + lightDot.index * 95; easing.type: Easing.InOutSine }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: width
                    radius: width / 2
                    color: Qt.rgba(lightDot.lightColor.r, lightDot.lightColor.g, lightDot.lightColor.b, 0.26 * lightDot.glow)
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: lightDot.dotSize
                    height: width
                    radius: width / 2
                    color: Qt.lighter(lightDot.lightColor, 0.78 + 0.45 * lightDot.glow)
                }
            }
        }
    }

    Canvas {
        id: hubStar
        anchors.centerIn: parent
        width: 24 * decor.u * decor.sizeScale
        height: width
        opacity: decor.playing ? 0.9 : 0.65
        property color gold: Festive.gold
        property color snow: Festive.snow
        onWidthChanged: requestPaint()
        onGoldChanged: requestPaint()
        RotationAnimation on rotation {
            running: decor.running && decor.playing
            from: 0
            to: 360
            duration: 24000
            loops: Animation.Infinite
        }
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let cx = w / 2, cy = h / 2;
            let ro = w * 0.44, ri = w * 0.2;
            ctx.beginPath();
            for (let i = 0; i < 16; i++) {
                let rad = i % 2 === 0 ? ro : ri;
                let a = -Math.PI / 2 + i * Math.PI / 8;
                let px = cx + Math.cos(a) * rad;
                let py = cy + Math.sin(a) * rad;
                if (i === 0) ctx.moveTo(px, py);
                else ctx.lineTo(px, py);
            }
            ctx.closePath();
            let g = ctx.createRadialGradient(cx, cy, ri * 0.4, cx, cy, ro);
            g.addColorStop(0, snow);
            g.addColorStop(0.55, gold);
            g.addColorStop(1, Qt.darker(gold, 1.3));
            ctx.fillStyle = g;
            ctx.fill();

            ctx.globalCompositeOperation = "destination-out";
            ctx.beginPath();
            ctx.arc(cx, cy, w * 0.14, 0, Math.PI * 2);
            ctx.fill();
        }
    }

    Item {
        id: hatWrap
        anchors.fill: parent
        transform: Scale {
            origin.x: hatWrap.width / 2
            xScale: I18n.rtl ? -1 : 1
        }

        SantaHat {
            readonly property real rad: decor.width / 2
            u: decor.u * 1.48 * decor.sizeScale
            swaying: decor.running
            baseRotation: 24
            x: decor.width / 2 + rad * 0.42 - width * 0.48
            y: decor.height / 2 - rad * 0.88 - height * 0.62
        }

        FestiveHolly {
            readonly property real rad: decor.width / 2
            u: decor.u * 0.78 * decor.sizeScale
            mirrored: false
            leafColor: Festive.green
            berryColor: Festive.red
            x: decor.width / 2 - rad * 0.78 - width * 0.35
            y: decor.height / 2 + rad * 0.66 - height * 0.55
            rotation: -14
        }
    }
}
