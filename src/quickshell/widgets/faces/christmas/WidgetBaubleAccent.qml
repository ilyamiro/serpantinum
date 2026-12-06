pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../../../reusables"
import "../../../bar/faces/christmas"

Item {
    id: accent
    enabled: false

    property real diameter: Math.min(width, height)
    property real u: Math.max(0.42, diameter / 120)
    property bool running: false
    property bool showCap: true
    property bool showCandyRing: false
    property real ringWidth: Math.max(1.4, 2.2 * u)
    property real ringOpacity: 0.72
    property bool showSparkle: true
    property bool showHolly: true
    property bool mirrored: I18n.rtl
    property int seed: 307

    readonly property real cx: width / 2
    readonly property real cy: height / 2
    readonly property real rad: diameter / 2

    Loader {
        active: accent.showCandyRing && accent.diameter > 16
        anchors.fill: parent
        sourceComponent: Canvas {
            id: candyRing
            anchors.fill: parent
            opacity: accent.ringOpacity
            property color stripe: Festive.red
            property color cream: Festive.cream
            property real lw: accent.ringWidth
            property real diam: accent.diameter

            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onStripeChanged: requestPaint()
            onCreamChanged: requestPaint()
            onLwChanged: requestPaint()
            onDiamChanged: requestPaint()

            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                if (width <= 0 || height <= 0 || diam <= 8) return;
                let r = diam / 2 - lw / 2;
                if (r <= 1) return;
                let cx = width / 2, cy = height / 2;
                ctx.lineWidth = lw;
                ctx.beginPath();
                ctx.arc(cx, cy, r, 0, Math.PI * 2);
                ctx.strokeStyle = cream;
                ctx.stroke();

                let dash = Math.max(2.5, 5.5 * accent.u);
                ctx.setLineDash([dash, dash]);
                ctx.beginPath();
                ctx.arc(cx, cy, r, 0, Math.PI * 2);
                ctx.strokeStyle = stripe;
                ctx.stroke();
            }
        }
    }

    Loader {
        active: accent.showCap && accent.diameter >= 36
        sourceComponent: Canvas {
            id: baubleCap
            readonly property real capW: Math.max(10, accent.diameter * 0.2)
            readonly property real capH: Math.max(3, accent.diameter * 0.065)
            readonly property real loopR: Math.max(2.2, accent.diameter * 0.04)
            width: capW + 4
            height: capH + loopR * 2 + 2
            x: accent.cx - width / 2
            y: Math.max(0, accent.cy - accent.rad - loopR * 0.5)
            property color gold: Festive.gold
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onGoldChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                if (width <= 0 || height <= 0) return;
                let cx = width / 2;
                let lr = loopR;
                ctx.beginPath();
                ctx.arc(cx, lr + 1, lr, 0, Math.PI * 2);
                ctx.lineWidth = Math.max(0.8, 1.1 * accent.u);
                ctx.strokeStyle = Qt.darker(gold, 1.25);
                ctx.stroke();

                let cyTop = lr * 1.65 + 1;
                let g = ctx.createLinearGradient(0, cyTop, 0, cyTop + capH);
                g.addColorStop(0, Qt.lighter(gold, 1.25));
                g.addColorStop(1, Qt.darker(gold, 1.35));
                ctx.beginPath();
                ctx.roundedRect(cx - capW / 2, cyTop, capW, capH, capH * 0.35, capH * 0.35);
                ctx.fillStyle = g;
                ctx.fill();
                ctx.lineWidth = Math.max(0.5, 0.55 * accent.u);
                ctx.strokeStyle = Qt.darker(gold, 1.75);
                ctx.stroke();
            }
        }
    }

    Loader {
        active: accent.showHolly && accent.diameter >= 48
        sourceComponent: FestiveHolly {
            u: accent.u * 0.62
            mirrored: accent.mirrored
            leafColor: Festive.green
            berryColor: Festive.red
            x: {
                let angle = accent.mirrored ? (Math.PI * 0.72) : (Math.PI * 0.28);
                let px = accent.cx + Math.cos(angle) * accent.rad * 0.86;
                return Math.max(0, Math.min(accent.width - width, px - width * 0.5));
            }
            y: {
                let angle = Math.PI * 0.28;
                let py = accent.cy + Math.sin(angle) * accent.rad * 0.86;
                return Math.max(0, Math.min(accent.height - height, py - height * 0.5));
            }
            rotation: accent.mirrored ? 16 : -16
        }
    }

    Loader {
        active: accent.showSparkle && accent.diameter >= 40
        sourceComponent: Item {
            id: spark
            readonly property real pauseMs: 1800 + (accent.seed * 313) % 1600
            readonly property real totalMs: pauseMs + 1120
            FestiveTimeline {
                id: sparkTimeline
                running: accent.running && accent.visible
            }
            readonly property real tw: {
                if (!sparkTimeline.running) return 0;
                let t = (sparkTimeline.elapsed * 1000) % spark.totalMs;
                if (t < spark.pauseMs) return 0;
                t -= spark.pauseMs;
                if (t < 480) return 0.5 - 0.5 * Math.cos(Math.PI * (t / 480));
                t -= 480;
                return 0.5 + 0.5 * Math.cos(Math.PI * (t / 640));
            }
            width: Math.max(5, 8.5 * accent.u)
            height: width
            x: {
                let px = accent.cx + (accent.mirrored ? 1 : -1) * accent.rad * 0.62;
                return px - width / 2;
            }
            y: accent.cy - accent.rad * 0.62 - height / 2
            opacity: accent.running ? (0.18 + 0.78 * tw) : 0.45
            scale: 0.65 + 0.45 * tw
            rotation: tw * 45

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: Math.max(1, parent.width * 0.16)
                radius: height / 2
                color: Festive.gold
            }
            Rectangle {
                anchors.centerIn: parent
                width: Math.max(1, parent.width * 0.16)
                height: parent.height
                radius: width / 2
                color: Festive.gold
            }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.36
                height: width
                radius: width / 2
                color: Festive.snow
            }
        }
    }
}
