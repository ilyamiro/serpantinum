pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../../../reusables"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: decor
    anchors.fill: parent
    enabled: false

    property real diameter: Math.min(width, height)
    property bool playing: false
    property bool running: false

    readonly property real u: Math.max(0.5, diameter / 160)
    readonly property real rad: diameter / 2

    WidgetBaubleAccent {
        anchors.fill: parent
        diameter: decor.diameter
        u: decor.u
        running: decor.running
        showCandyRing: true
        showCap: false
        showHolly: false
        showSparkle: false
        ringOpacity: decor.playing ? 0.88 : 0.55
        ringWidth: Math.max(1.4, 2.1 * decor.u)
    }

    Item {
        id: rimLights
        anchors.fill: parent
        opacity: decor.playing ? 0.95 : 0.45
        Behavior on opacity {
            enabled: decor.running
            NumberAnimation { duration: 350; easing.type: Easing.OutCubic }
        }

        readonly property var bulbPalette: [Festive.red, Festive.gold, Festive.green, Festive.blue]

        FestiveTimeline {
            id: rimTimeline
            running: decor.running && decor.playing && decor.visible
        }

        Repeater {
            model: 8
            delegate: Item {
                id: lightDot
                required property int index
                readonly property color lightColor: rimLights.bulbPalette[index % rimLights.bulbPalette.length]
                readonly property real angle: (index / 8) * Math.PI * 2 + 0.25
                readonly property real orbitR: Math.max(4, decor.rad - 1.4 * decor.u)
                readonly property real dotSize: Math.max(2.2, 3.2 * decor.u)
                readonly property real delayMs: (index * 310) % 1200
                readonly property real halfMs: 750 + index * 95
                readonly property real totalMs: delayMs + halfMs * 2
                readonly property real glow: {
                    if (!rimTimeline.running) return 1.0;
                    let t = (rimTimeline.elapsed * 1000) % lightDot.totalMs;
                    if (t < lightDot.delayMs) return 1.0;
                    t -= lightDot.delayMs;
                    if (t < lightDot.halfMs) return 1.0 - 0.7 * (0.5 - 0.5 * Math.cos(Math.PI * (t / lightDot.halfMs)));
                    t -= lightDot.halfMs;
                    return 0.3 + 0.7 * (0.5 - 0.5 * Math.cos(Math.PI * (t / lightDot.halfMs)));
                }

                width: dotSize * 3.0
                height: width
                x: decor.width / 2 + Math.cos(angle) * orbitR - width / 2
                y: decor.height / 2 + Math.sin(angle) * orbitR - height / 2

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: width
                    radius: width / 2
                    color: lightDot.lightColor
                    opacity: 0.26 * lightDot.glow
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
        width: Math.max(14, decor.diameter * 0.16)
        height: width
        opacity: decor.playing ? 0.9 : 0.65
        property color gold: Festive.gold
        property color snow: Festive.snow
        onWidthChanged: requestPaint()
        onGoldChanged: requestPaint()
        onSnowChanged: requestPaint()

        RotationAnimation on rotation {
            running: decor.running && decor.playing && decor.visible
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
                let r = i % 2 === 0 ? ro : ri;
                let a = -Math.PI / 2 + i * Math.PI / 8;
                let px = cx + Math.cos(a) * r;
                let py = cy + Math.sin(a) * r;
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
        id: rimWrap
        anchors.fill: parent
        transform: Scale {
            origin.x: rimWrap.width / 2
            xScale: I18n.rtl ? -1 : 1
        }

        SantaHat {
            u: decor.u * 1.05
            swaying: decor.running && decor.visible
            baseRotation: 22
            x: decor.width / 2 + decor.rad * 0.42 - width * 0.48
            y: decor.height / 2 - decor.rad * 0.84 - height * 0.38
        }

        FestiveHolly {
            u: decor.u * 0.72
            mirrored: false
            leafColor: Festive.green
            berryColor: Festive.red
            x: decor.width / 2 - decor.rad * 0.72 - width * 0.45
            y: decor.height / 2 + decor.rad * 0.62 - height * 0.48
            rotation: -14
        }
    }
}
