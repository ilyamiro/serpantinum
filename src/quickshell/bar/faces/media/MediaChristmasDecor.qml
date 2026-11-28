import QtQuick
import "../../../"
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
    property real sideInset: 0

    readonly property real swagSpan: 46 * u
    readonly property int swags: Math.max(1, Math.round(width / swagSpan))
    readonly property real sag: 3 * u
    readonly property real hookY: 1 * u
    readonly property real barHeight: Math.max(2, 2.4 * u)
    readonly property real barInset: Math.max(0, sideInset)

    readonly property var bulbs: {
        let out = [];
        if (width <= 0 || swags <= 0) return out;
        let palette = [Festive.red, Festive.gold, Festive.blue, Festive.green];
        let span = width / swags;
        let k = 0;
        for (let i = 0; i < swags; i++) {
            let ts = [0.27, 0.73];
            for (let j = 0; j < ts.length; j++) {
                let t = ts[j];
                out.push({ x: span * (i + t), y: hookY + sag * 4 * t * (1 - t), c: palette[k % palette.length], period: 700 + (k * 313) % 900 });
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
        height: 7 * decor.u
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Connections {
            target: Festive
            function onGreenChanged() { garland.requestPaint(); }
        }
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let u = decor.u;
            let span = width / decor.swags;
            let base = Festive.green;
            ctx.lineCap = "round";
            for (let i = 0; i < decor.swags; i++) {
                let x0 = span * i, x1 = span * (i + 1);
                let y0 = decor.hookY, yc = decor.hookY + decor.sag * 2;
                ctx.beginPath();
                ctx.moveTo(x0, y0);
                ctx.quadraticCurveTo((x0 + x1) / 2, yc, x1, y0);
                ctx.strokeStyle = Qt.darker(base, 1.5);
                ctx.lineWidth = 1.7 * u;
                ctx.stroke();
                let steps = Math.max(6, Math.round(span / (2.3 * u)));
                for (let n = 0; n <= steps; n++) {
                    let t = n / steps;
                    let px = (1 - t) * (1 - t) * x0 + 2 * t * (1 - t) * (x0 + x1) / 2 + t * t * x1;
                    let py = (1 - t) * (1 - t) * y0 + 2 * t * (1 - t) * yc + t * t * y0;
                    let dir = n % 2 === 0 ? 1 : -1;
                    ctx.beginPath();
                    ctx.moveTo(px, py);
                    ctx.lineTo(px + dir * 1.3 * u, py + 1.9 * u);
                    ctx.strokeStyle = n % 3 === 0 ? Qt.lighter(base, 1.3) : base;
                    ctx.lineWidth = 0.9 * u;
                    ctx.stroke();
                }
            }
            for (let i = 0; i <= decor.swags; i++) {
                let x = span * i;
                ctx.beginPath();
                ctx.arc(x, decor.hookY - 0.3 * u, 1.5 * u, 0, Math.PI * 2);
                ctx.fillStyle = Festive.snow;
                ctx.fill();
            }
        }
    }

    Repeater {
        model: decor.showGarland ? decor.bulbs : []
        FestiveBulb {
            required property var modelData
            u: decor.u * 0.8
            x: modelData.x - width / 2
            y: modelData.y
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
        property real phase: 0

        NumberAnimation on phase {
            running: decor.running && decor.snowMoving
            from: 0
            to: 1
            duration: 9000
            loops: Animation.Infinite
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
