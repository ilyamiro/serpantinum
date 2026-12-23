pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../../../reusables"

Item {
    id: wreath
    anchors.fill: parent
    enabled: false

    property real diameter: Math.min(width, height)
    property real u: Math.max(0.45, diameter / 140)
    property bool running: false
    property int lightCount: 8
    property bool showBow: true
    property bool bowAtBottom: false
    property real insetRatio: 0.035
    property int seed: 613

    readonly property real cx: width / 2
    readonly property real cy: height / 2
    readonly property real ringR: Math.max(8, diameter / 2 * (1 - insetRatio) - 2.6 * u)
    readonly property var lightPalette: [Festive.red, Festive.gold, Festive.blue, Festive.green]

    Canvas {
        id: pineRing
        anchors.centerIn: parent
        width: Math.min(parent.width, Math.ceil(wreath.diameter + 8 * wreath.u))
        height: Math.min(parent.height, Math.ceil(wreath.diameter + 8 * wreath.u))
        visible: wreath.diameter >= 36
        property color pine: Festive.green
        property color berry: Festive.red
        property color bow: Festive.red
        property real diam: wreath.diameter
        property real unit: wreath.u
        property bool drawBow: wreath.showBow
        property bool bowBottom: wreath.bowAtBottom

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPineChanged: requestPaint()
        onBerryChanged: requestPaint()
        onBowChanged: requestPaint()
        onDiamChanged: requestPaint()
        onUnitChanged: requestPaint()
        onDrawBowChanged: requestPaint()
        onBowBottomChanged: requestPaint()

        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || height <= 0 || diam < 36) return;
            let u = unit;
            let cx = width / 2, cy = height / 2;
            let r = wreath.ringR;
            let rnd = Festive.rng(wreath.seed);
            let dark = Qt.darker(pine, 1.75);
            let mid = pine;
            let light = Qt.lighter(pine, 1.35);

            ctx.lineCap = "round";
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2);
            ctx.strokeStyle = dark;
            ctx.lineWidth = Math.max(1.2, 2.2 * u);
            ctx.stroke();

            let n = Math.max(24, Math.min(110, Math.round((2 * Math.PI * r) / (2.5 * u))));
            let needle = 2.6 * u;
            let segs = [[], [], []];
            for (let k = 0; k < n; k++) {
                let a = (k / n) * Math.PI * 2;
                let px = cx + Math.cos(a) * r;
                let py = cy + Math.sin(a) * r;
                let tang = a + Math.PI / 2;
                let side = (k % 2 === 0) ? 1 : -1;
                let na = tang + side * (0.65 + rnd() * 0.45);
                let len = needle * (0.65 + rnd() * 0.45);
                segs[k % 3].push(px, py, px + Math.cos(na) * len, py + Math.sin(na) * len);
            }
            let cols = [light, mid, dark];
            ctx.lineWidth = Math.max(0.65, 0.78 * u);
            for (let c = 0; c < 3; c++) {
                let s = segs[c];
                ctx.strokeStyle = cols[c];
                ctx.beginPath();
                for (let j = 0; j < s.length; j += 4) {
                    ctx.moveTo(s[j], s[j + 1]);
                    ctx.lineTo(s[j + 2], s[j + 3]);
                }
                ctx.stroke();
            }

            let berryGroups = 4;
            for (let b = 0; b < berryGroups; b++) {
                let a = (b / berryGroups) * Math.PI * 2 + Math.PI / 4;
                let bx = cx + Math.cos(a) * r;
                let by = cy + Math.sin(a) * r;
                let offs = [[-1.1, -0.4], [1.1, -0.4], [0, 0.9]];
                for (let j = 0; j < offs.length; j++) {
                    ctx.beginPath();
                    ctx.arc(bx + offs[j][0] * u, by + offs[j][1] * u, Math.max(0.9, 1.05 * u), 0, Math.PI * 2);
                    ctx.fillStyle = j === 2 ? Qt.lighter(berry, 1.25) : berry;
                    ctx.fill();
                }
            }

            if (drawBow) {
                let by = bowBottom ? (cy + r) : (cy - r);
                ctx.save();
                ctx.translate(cx, by);
                ctx.scale(u * 0.85, u * 0.85);
                ctx.fillStyle = Qt.darker(bow, 1.25);
                ctx.beginPath();
                ctx.moveTo(-0.5, 0.5); ctx.lineTo(-2.8, 5.6); ctx.lineTo(-1.4, 5.0); ctx.lineTo(-0.5, 6.2); ctx.lineTo(0, 1);
                ctx.moveTo(0.5, 0.5); ctx.lineTo(2.8, 5.6); ctx.lineTo(1.4, 5.0); ctx.lineTo(0.5, 6.2); ctx.lineTo(0, 1);
                ctx.fill();
                ctx.fillStyle = bow;
                ctx.beginPath();
                ctx.moveTo(0, 0); ctx.bezierCurveTo(-1.9, -3.2, -5.2, -2.3, -4.4, 0.4); ctx.bezierCurveTo(-3.8, 2.1, -1.4, 1.3, 0, 0);
                ctx.moveTo(0, 0); ctx.bezierCurveTo(1.9, -3.2, 5.2, -2.3, 4.4, 0.4); ctx.bezierCurveTo(3.8, 2.1, 1.4, 1.3, 0, 0);
                ctx.fill();
                ctx.strokeStyle = Qt.darker(bow, 1.6);
                ctx.lineWidth = 0.48;
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(0, 0, 1.2, 0, Math.PI * 2);
                ctx.fillStyle = Qt.lighter(bow, 1.15);
                ctx.fill();
                ctx.restore();
            }
        }
    }

    FestiveTimeline {
        id: glowTimeline
        running: wreath.running && wreath.visible && wreath.diameter >= 64 && wreath.lightCount > 0
    }

    Repeater {
        model: wreath.diameter >= 64 ? Math.max(0, Math.min(12, wreath.lightCount)) : 0
        delegate: Item {
            id: rimLight
            required property int index
            readonly property int total: Math.max(1, Math.min(12, wreath.lightCount))
            readonly property color lightColor: wreath.lightPalette[index % wreath.lightPalette.length]
            readonly property real angle: (index / total) * Math.PI * 2 + Math.PI / total
            readonly property real dotSize: Math.max(2.2, 3.0 * wreath.u)
            readonly property real delayMs: (index * 370) % 1400
            readonly property real halfMs: 850 + index * 90
            readonly property real totalMs: delayMs + halfMs * 2
            readonly property real glow: {
                if (!glowTimeline.running) return 1.0;
                let t = (glowTimeline.elapsed * 1000) % rimLight.totalMs;
                if (t < rimLight.delayMs) return 1.0;
                t -= rimLight.delayMs;
                if (t < rimLight.halfMs) return 1.0 - 0.7 * (0.5 - 0.5 * Math.cos(Math.PI * (t / rimLight.halfMs)));
                t -= rimLight.halfMs;
                return 0.3 + 0.7 * (0.5 - 0.5 * Math.cos(Math.PI * (t / rimLight.halfMs)));
            }

            width: dotSize * 3.0
            height: width
            x: wreath.cx + Math.cos(angle) * wreath.ringR - width / 2
            y: wreath.cy + Math.sin(angle) * wreath.ringR - height / 2

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: width
                radius: width / 2
                color: rimLight.lightColor
                opacity: 0.25 * rimLight.glow
            }

            Rectangle {
                anchors.centerIn: parent
                width: rimLight.dotSize
                height: width
                radius: width / 2
                color: Qt.lighter(rimLight.lightColor, 0.78 + 0.45 * rimLight.glow)
            }
        }
    }
}
