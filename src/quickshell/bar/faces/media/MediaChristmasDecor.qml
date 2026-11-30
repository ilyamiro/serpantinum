import QtQuick
import "../../../"
import "../../../reusables"
import "../christmas"

Item {
    id: decor

    property real u: 1
    property bool running: false
    property bool snowVisible: false
    property bool snowMoving: false
    property bool showProgress: true
    property bool showGarland: true
    property real progress: 0
    property real cornerInset: 0
    property real sideInset: 0

    readonly property real hookY: 2 * u
    readonly property real barHeight: Math.max(2, 2.4 * u)
    readonly property real barInset: Math.max(0, sideInset)

    function rnd(i) {
        let x = Math.sin(i * 12.9898 + 78.233) * 43758.5453;
        return x - Math.floor(x);
    }

    readonly property var swagList: {
        let left = Math.max(0, cornerInset);
        let w = width - left * 2;
        let out = [];
        if (w <= 0) return out;
        let n = Math.max(1, Math.round(w / (44 * u)));
        let weights = [];
        let total = 0;
        for (let i = 0; i < n; i++) {
            let wt = 0.6 + rnd(i * 3 + 1) * 0.8;
            weights.push(wt);
            total += wt;
        }
        let x = left;
        for (let i = 0; i < n; i++) {
            let span = w * weights[i] / total;
            let sag = Math.min(span * 0.12, (1.8 + rnd(i * 5 + 2) * 2.6) * u);
            out.push({ x0: x, x1: x + span, sag: sag });
            x += span;
        }
        return out;
    }

    readonly property var bulbs: {
        let out = [];
        let palette = [Festive.red, Festive.gold, Festive.blue, Festive.green];
        let last = -1;
        let k = 0;
        for (let i = 0; i < swagList.length; i++) {
            let sw = swagList[i];
            let span = sw.x1 - sw.x0;
            let count = Math.max(1, Math.min(Math.floor(span / (14 * u)), 1 + Math.floor(rnd(i * 7 + 3) * 3)));
            for (let j = 0; j < count; j++) {
                let t = (j + 0.5) / count + (rnd(k * 11 + 4) - 0.5) * 0.3 / count;
                let c = Math.floor(rnd(k * 13 + 5) * palette.length);
                if (c === last) c = (c + 1) % palette.length;
                last = c;
                let slope = sw.sag * 4 * (1 - 2 * t) / span;
                out.push({
                    x: sw.x0 + span * t,
                    y: hookY + sw.sag * 4 * t * (1 - t),
                    c: palette[c],
                    scale: 0.66 + rnd(k * 17 + 6) * 0.24,
                    tilt: Math.atan(slope) * 180 / Math.PI * 0.6 + (rnd(k * 19 + 7) - 0.5) * 14,
                    period: 650 + Math.floor(rnd(k * 23 + 8) * 1100)
                });
                k++;
            }
        }
        return out;
    }

    Canvas {
        id: garland
        visible: decor.showGarland
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 10 * decor.u
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: decor
            function onSwagListChanged() { garland.requestPaint(); }
        }
        Connections {
            target: Festive
            function onGreenChanged() { garland.requestPaint(); }
        }
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let u = decor.u;
            let base = Festive.green;
            let list = decor.swagList;
            if (list.length === 0)
                return;
            ctx.lineCap = "round";
            let seed = 0;
            for (let i = 0; i < list.length; i++) {
                let sw = list[i];
                let x0 = sw.x0, x1 = sw.x1;
                let y0 = decor.hookY, yc = decor.hookY + sw.sag * 2;
                ctx.beginPath();
                ctx.moveTo(x0, y0);
                ctx.quadraticCurveTo((x0 + x1) / 2, yc, x1, y0);
                ctx.strokeStyle = Qt.darker(base, 1.5);
                ctx.lineWidth = (1.4 + decor.rnd(i * 29 + 9) * 0.6) * u;
                ctx.stroke();
                let steps = Math.max(6, Math.round((x1 - x0) / (2.1 * u)));
                for (let n = 0; n <= steps; n++) {
                    seed++;
                    let t = n / steps;
                    let px = (1 - t) * (1 - t) * x0 + 2 * t * (1 - t) * (x0 + x1) / 2 + t * t * x1;
                    let py = (1 - t) * (1 - t) * y0 + 2 * t * (1 - t) * yc + t * t * y0;
                    let r = decor.rnd(seed * 31 + 10);
                    let dir = n % 2 === 0 ? 1 : -1;
                    let len = (1.3 + r * 1.3) * u;
                    ctx.beginPath();
                    ctx.moveTo(px, py);
                    ctx.lineTo(px + dir * len * 0.65, py + len);
                    ctx.strokeStyle = r > 0.78 ? Qt.lighter(base, 1.35) : (r < 0.2 ? Qt.darker(base, 1.2) : base);
                    ctx.lineWidth = (0.7 + r * 0.4) * u;
                    ctx.stroke();
                }
            }
            for (let i = 0; i <= list.length; i++) {
                let x = i < list.length ? list[i].x0 : list[list.length - 1].x1;
                let y = decor.hookY;
                let kind = Math.floor(decor.rnd(i * 37 + 11) * 3);
                if (kind === 0) {
                    ctx.beginPath();
                    ctx.arc(x, y, 1.4 * u, 0, Math.PI * 2);
                    ctx.fillStyle = Festive.snow;
                    ctx.fill();
                } else if (kind === 1) {
                    let offs = [[-0.9, 0.4], [0.9, 0.4], [0, -0.5]];
                    for (let b = 0; b < offs.length; b++) {
                        ctx.beginPath();
                        ctx.arc(x + offs[b][0] * u, y + offs[b][1] * u, 0.95 * u, 0, Math.PI * 2);
                        ctx.fillStyle = b === 2 ? Qt.lighter(Festive.red, 1.2) : Festive.red;
                        ctx.fill();
                    }
                } else {
                    ctx.beginPath();
                    ctx.arc(x, y + 0.3 * u, 1.3 * u, 0, Math.PI * 2);
                    ctx.fillStyle = Festive.gold;
                    ctx.fill();
                    ctx.beginPath();
                    ctx.arc(x - 0.4 * u, y - 0.1 * u, 0.45 * u, 0, Math.PI * 2);
                    ctx.fillStyle = Festive.snow;
                    ctx.fill();
                }
            }
        }
    }

    Repeater {
        model: decor.showGarland ? decor.bulbs : []
        FestiveBulb {
            required property var modelData
            u: decor.u * modelData.scale
            x: modelData.x - width / 2
            y: modelData.y
            transformOrigin: Item.Top
            rotation: modelData.tilt
            bulbColor: modelData.c
            period: modelData.period
            running: decor.running
        }
    }

    Item {
        id: snowLayer
        anchors.fill: parent
        visible: decor.snowVisible
        clip: true
        property real phase: (snowTimeline.elapsed / 9) % 1

        FestiveTimeline {
            id: snowTimeline
            running: decor.running && decor.snowMoving
            hold: true
        }

        Repeater {
            model: 9
            Rectangle {
                required property int index
                readonly property real seedA: ((index * 7919) % 100) / 100
                readonly property real seedB: ((index * 4271 + 13) % 100) / 100
                readonly property real fall: (snowLayer.phase * (1 + (index % 3)) + seedB) % 1
                width: (1.1 + seedA * 1.1) * decor.u
                height: width
                radius: width / 2
                color: Festive.snow
                opacity: 0.35 + 0.4 * seedA
                x: seedA * (snowLayer.width - width) + Math.sin((fall + seedB) * 6.283) * 2.5 * decor.u
                y: fall * snowLayer.height
            }
        }
    }

    Item {
        id: candy
        visible: decor.showProgress
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: decor.barInset
        anchors.rightMargin: decor.barInset
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 1 * decor.u
        height: decor.barHeight

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: ThemeBackend.surface1
            opacity: 0.55
        }

        Item {
            id: candyFill
            height: parent.height
            width: parent.width * Math.max(0, Math.min(1, decor.progress))
            x: I18n.rtl ? parent.width - width : 0
            clip: true
            Behavior on width { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

            Rectangle {
                anchors.fill: parent
                color: Festive.snow
            }

            Canvas {
                id: stripes
                width: candy.width
                height: parent.height
                x: I18n.rtl ? candyFill.width - width : 0
                property real period: decor.barHeight * 1.8
                onPeriodChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onPaint: {
                    let ctx = getContext("2d");
                    ctx.reset();
                    let w = width, h = height;
                    ctx.fillStyle = Festive.red;
                    for (let x = -h; x < w + h; x += period) {
                        ctx.beginPath();
                        ctx.moveTo(x, h);
                        ctx.lineTo(x + period / 2, h);
                        ctx.lineTo(x + period / 2 + h, 0);
                        ctx.lineTo(x + h, 0);
                        ctx.closePath();
                        ctx.fill();
                    }
                }
            }
        }
    }
}
