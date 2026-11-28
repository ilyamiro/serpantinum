import QtQuick
import "../"

Item {
    id: decor
    required property var panel
    required property real cornerRadius
    property bool hovered: false

    anchors.fill: parent
    enabled: false

    readonly property bool running: panel.visible && visible
    readonly property real u: height > 0 ? height / 34 : 1

    property real sway: 0
    SequentialAnimation on sway {
        running: decor.running
        loops: Animation.Infinite
        NumberAnimation { to: 1; duration: 1500; easing.type: Easing.InOutSine }
        NumberAnimation { to: -1; duration: 1500; easing.type: Easing.InOutSine }
    }

    Canvas {
        id: snowCap
        x: decor.cornerRadius * 0.42
        y: -2.6 * decor.u
        width: Math.max(0, decor.width - decor.cornerRadius * 0.84)
        height: 6.8 * decor.u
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
            if (w <= 4 || h <= 0) return;
            let r = Festive.rng(83);
            let g = ctx.createLinearGradient(0, 0, 0, h);
            g.addColorStop(0, snow);
            g.addColorStop(1, shade);
            ctx.beginPath();
            ctx.moveTo(0, h * 0.52);
            ctx.quadraticCurveTo(w * 0.06, h * 0.12, w * 0.22, h * 0.2);
            for (let i = 1; i <= 4; i++) {
                let x = w * (0.22 + i * 0.195);
                ctx.quadraticCurveTo(x - w * 0.095, -h * 0.04 + r() * h * 0.2, Math.min(w, x), i === 4 ? h * 0.52 : h * (0.16 + r() * 0.15));
            }
            ctx.quadraticCurveTo(w * 0.84, h * 0.6, w * 0.72, h * 0.48);
            ctx.quadraticCurveTo(w * 0.695, h * 0.92, w * 0.67, h * 0.48);
            ctx.quadraticCurveTo(w * 0.42, h * 0.58, w * 0.3, h * 0.5);
            ctx.quadraticCurveTo(w * 0.275, h * 0.84, w * 0.25, h * 0.48);
            ctx.quadraticCurveTo(w * 0.12, h * 0.6, 0, h * 0.52);
            ctx.closePath();
            ctx.fillStyle = g;
            ctx.fill();
            let edgeCol = Qt.darker(shade, 1.3);
            ctx.strokeStyle = Qt.rgba(edgeCol.r, edgeCol.g, edgeCol.b, 0.42);
            ctx.lineWidth = Math.max(0.5, 0.55 * decor.u);
            ctx.stroke();
        }
    }

    Item {
        id: bell
        width: 11 * decor.u
        height: 12 * decor.u
        x: I18n.rtl ? decor.width - width * 0.62 : -width * 0.38
        y: -height * 0.28
        transformOrigin: Item.Top
        rotation: (I18n.rtl ? -14 : 14) + decor.sway * (decor.hovered ? 12 : 5)

        Canvas {
            id: bellCanvas
            anchors.fill: parent
            property color gold: Festive.gold
            property color ribbon: Festive.red
            onGoldChanged: requestPaint()
            onRibbonChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let w = width, h = height;
                if (w <= 0 || h <= 0) return;

                let topY = h * 0.22;
                let bh = h - topY;
                ctx.beginPath();
                ctx.moveTo(w * 0.5, topY);
                ctx.bezierCurveTo(w * 0.18, topY, w * 0.2, topY + bh * 0.5, w * 0.08, topY + bh * 0.8);
                ctx.lineTo(w * 0.92, topY + bh * 0.8);
                ctx.bezierCurveTo(w * 0.8, topY + bh * 0.5, w * 0.82, topY, w * 0.5, topY);
                ctx.closePath();
                let g = ctx.createLinearGradient(0, topY, w, topY);
                g.addColorStop(0, Qt.lighter(gold, 1.3));
                g.addColorStop(1, Qt.darker(gold, 1.35));
                ctx.fillStyle = g;
                ctx.fill();
                ctx.lineWidth = Math.max(0.6, 0.65 * decor.u);
                ctx.strokeStyle = Qt.darker(gold, 1.85);
                ctx.stroke();

                ctx.beginPath();
                ctx.arc(w * 0.5, topY + bh * 0.86, w * 0.13, 0, Math.PI * 2);
                ctx.fillStyle = Qt.darker(gold, 1.6);
                ctx.fill();

                ctx.fillStyle = ribbon;
                ctx.beginPath();
                ctx.moveTo(w * 0.5, topY);
                ctx.bezierCurveTo(w * 0.34, topY - h * 0.22, w * 0.12, topY - h * 0.14, w * 0.2, topY + h * 0.05);
                ctx.bezierCurveTo(w * 0.26, topY + h * 0.14, w * 0.42, topY + h * 0.08, w * 0.5, topY);
                ctx.moveTo(w * 0.5, topY);
                ctx.bezierCurveTo(w * 0.66, topY - h * 0.22, w * 0.88, topY - h * 0.14, w * 0.8, topY + h * 0.05);
                ctx.bezierCurveTo(w * 0.74, topY + h * 0.14, w * 0.58, topY + h * 0.08, w * 0.5, topY);
                ctx.fill();
                ctx.beginPath();
                ctx.arc(w * 0.5, topY, w * 0.12, 0, Math.PI * 2);
                ctx.fillStyle = Qt.lighter(ribbon, 1.2);
                ctx.fill();
            }
        }
    }
}
