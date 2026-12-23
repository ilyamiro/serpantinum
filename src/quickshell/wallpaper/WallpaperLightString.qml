pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../reusables"
import "../bar/faces/christmas"

Item {
    id: lights
    required property var host
    property var wirePoints: []
    property var bulbPoints: []
    property int seed: 7301
    property real bulbScale: 0.85
    enabled: false

    readonly property bool running: host.christmasRunning && visible
    readonly property real u: host.s(1)

    readonly property var bulbs: {
        let out = [];
        let palette = [Festive.red, Festive.gold, Festive.green, Festive.blue];
        let r = Festive.rng(lights.seed);
        for (let i = 0; i < lights.bulbPoints.length; i++) {
            let p = lights.bulbPoints[i];
            out.push({
                x: p.x,
                y: p.y,
                a: p.a || 0,
                c: palette[i % palette.length],
                period: 850 + Math.floor(r() * 1400),
                tilt: (r() - 0.5) * 16
            });
        }
        return out;
    }

    Canvas {
        id: wireCanvas
        anchors.fill: parent
        property var pts: lights.wirePoints
        property color wire: Qt.darker(Festive.green, 2.2)
        property real unit: lights.u
        onPtsChanged: requestPaint()
        onWireChanged: requestPaint()
        onUnitChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (!pts || pts.length < 2) return;
            ctx.lineCap = "round";
            ctx.lineJoin = "round";
            ctx.beginPath();
            ctx.moveTo(pts[0].x, pts[0].y);
            for (let i = 1; i < pts.length; i++) ctx.lineTo(pts[i].x, pts[i].y);
            ctx.strokeStyle = Qt.rgba(0, 0, 0, 0.35);
            ctx.lineWidth = 2.6 * unit;
            ctx.stroke();
            ctx.strokeStyle = wire;
            ctx.lineWidth = 1.4 * unit;
            ctx.stroke();
        }
    }

    Repeater {
        model: lights.bulbs
        delegate: FestiveBulb {
            required property var modelData
            u: lights.bulbScale * lights.u
            x: modelData.x - width / 2
            y: modelData.y
            rotation: modelData.a + modelData.tilt
            transformOrigin: Item.Top
            bulbColor: modelData.c
            period: modelData.period
            running: lights.running
        }
    }
}
