import QtQuick
import "../"

Item {
    id: decor
    property real cornerRadius: 8
    property bool playing: false
    property bool running: false
    property bool mirrored: false
    readonly property real cu: height > 0 ? height / 43 : 1
    enabled: false

    Canvas {
        id: snowCap
        x: Math.min(decor.cornerRadius * 0.35, decor.width * 0.2)
        y: -2.6 * decor.cu
        width: Math.max(0, decor.width - x * 2)
        height: 8.5 * decor.cu
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onSnowChanged: requestPaint()
        onShadeChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let r = Festive.rng(2601);
            let g = ctx.createLinearGradient(0, 0, 0, h);
            g.addColorStop(0, snow);
            g.addColorStop(1, shade);
            ctx.beginPath();
            ctx.moveTo(0, h * 0.56);
            ctx.quadraticCurveTo(w * 0.08, h * 0.1, w * 0.24, h * 0.2);
            for (let i = 1; i <= 3; i++) {
                let px = w * (0.24 + i * 0.22);
                ctx.quadraticCurveTo(px - w * 0.11, -h * 0.04 + r() * h * 0.2, Math.min(w, px), h * (0.14 + r() * 0.16));
            }
            ctx.lineTo(w, h * 0.56);
            ctx.quadraticCurveTo(w * 0.82, h * 0.64, w * 0.72, h * 0.52);
            ctx.quadraticCurveTo(w * 0.68, h * 0.94, w * 0.64, h * 0.52);
            ctx.quadraticCurveTo(w * 0.42, h * 0.62, w * 0.32, h * 0.52);
            ctx.quadraticCurveTo(w * 0.28, h * 0.86, w * 0.24, h * 0.52);
            ctx.quadraticCurveTo(w * 0.12, h * 0.64, 0, h * 0.56);
            ctx.closePath();
            ctx.fillStyle = g;
            ctx.fill();
            let edge = Qt.darker(shade, 1.3);
            ctx.lineWidth = Math.max(0.5, 0.5 * decor.cu);
            ctx.strokeStyle = Qt.rgba(edge.r, edge.g, edge.b, 0.45);
            ctx.stroke();
        }
    }

    Item {
        id: bowBell
        width: 15 * decor.cu
        height: 15 * decor.cu
        x: decor.mirrored ? -3.5 * decor.cu : decor.width - width + 3.5 * decor.cu
        y: -4.5 * decor.cu
        transformOrigin: Item.Top
        property real sway: 0
        rotation: (decor.mirrored ? -10 : 10) + sway * 7

        SequentialAnimation on sway {
            running: decor.running && decor.playing && decor.visible
            loops: Animation.Infinite
            NumberAnimation { to: 1; duration: 950; easing.type: Easing.InOutSine }
            NumberAnimation { to: -1; duration: 950; easing.type: Easing.InOutSine }
        }

        Canvas {
            anchors.fill: parent
            property color bowColor: Festive.red
            property color bellColor: Festive.gold
            property real u: decor.cu
            onUChanged: requestPaint()
            onBowColorChanged: requestPaint()
            onBellColorChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                if (width <= 0 || height <= 0) return;
                ctx.scale(u, u);

                ctx.beginPath();
                ctx.moveTo(7.5, 5.2);
                ctx.bezierCurveTo(4.6, 5.2, 4.7, 9.2, 3.4, 12.2);
                ctx.lineTo(11.6, 12.2);
                ctx.bezierCurveTo(10.3, 9.2, 10.4, 5.2, 7.5, 5.2);
                ctx.closePath();
                let bg = ctx.createLinearGradient(3.4, 0, 11.6, 0);
                bg.addColorStop(0, Qt.lighter(bellColor, 1.3));
                bg.addColorStop(0.55, bellColor);
                bg.addColorStop(1, Qt.darker(bellColor, 1.4));
                ctx.fillStyle = bg;
                ctx.fill();
                ctx.lineWidth = 0.65;
                ctx.strokeStyle = Qt.darker(bellColor, 1.85);
                ctx.stroke();

                ctx.beginPath();
                ctx.arc(7.5, 12.8, 1.25, 0, Math.PI * 2);
                ctx.fillStyle = Qt.darker(bellColor, 1.55);
                ctx.fill();

                ctx.fillStyle = bowColor;
                ctx.beginPath();
                ctx.moveTo(7.5, 4.4);
                ctx.bezierCurveTo(5.6, 1.2, 2.2, 2.1, 3.0, 4.7);
                ctx.bezierCurveTo(3.6, 6.4, 6.0, 5.6, 7.5, 4.4);
                ctx.moveTo(7.5, 4.4);
                ctx.bezierCurveTo(9.4, 1.2, 12.8, 2.1, 12.0, 4.7);
                ctx.bezierCurveTo(11.4, 6.4, 9.0, 5.6, 7.5, 4.4);
                ctx.fill();
                ctx.strokeStyle = Qt.darker(bowColor, 1.65);
                ctx.lineWidth = 0.5;
                ctx.stroke();

                ctx.beginPath();
                ctx.arc(7.5, 4.4, 1.35, 0, Math.PI * 2);
                ctx.fillStyle = Qt.lighter(bowColor, 1.2);
                ctx.fill();
            }
        }
    }
}
