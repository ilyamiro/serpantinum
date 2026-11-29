import QtQuick
import "../"

Item {
    id: decor
    property real u: 1
    property bool horizontal: false
    property bool running: false
    property real handleWidth: 3.5
    property real handleHeight: 20
    property real handleRadius: 2
    anchors.fill: parent
    enabled: false

    property real twinkle: 1.0
    SequentialAnimation on twinkle {
        running: decor.running && decor.visible
        loops: Animation.Infinite
        NumberAnimation { to: 0.3; duration: 1100; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.0; duration: 1100; easing.type: Easing.InOutSine }
    }

    Canvas {
        id: handleGlow
        anchors.centerIn: parent
        width: decor.handleWidth + 10 * decor.u
        height: decor.handleHeight + 10 * decor.u
        opacity: 0.55 + 0.45 * decor.twinkle
        property color tint: Festive.gold
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onTintChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            ctx.save();
            ctx.translate(w / 2, h / 2);
            ctx.scale(w / h, 1);
            let g = ctx.createRadialGradient(0, 0, 0, 0, 0, h / 2);
            g.addColorStop(0, Qt.rgba(tint.r, tint.g, tint.b, 0.38));
            g.addColorStop(0.5, Qt.rgba(tint.r, tint.g, tint.b, 0.14));
            g.addColorStop(1, Qt.rgba(tint.r, tint.g, tint.b, 0));
            ctx.fillStyle = g;
            ctx.beginPath();
            ctx.arc(0, 0, h / 2, 0, Math.PI * 2);
            ctx.fill();
            ctx.restore();
        }
    }

    Canvas {
        id: candyHandle
        anchors.centerIn: parent
        width: decor.handleWidth
        height: decor.handleHeight
        property real rad: decor.handleRadius
        property color stripe: Festive.red
        property color cream: Festive.cream
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onRadChanged: requestPaint()
        onStripeChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let r = Math.min(rad, w / 2, h / 2);
            ctx.save();
            ctx.beginPath();
            ctx.roundedRect(0, 0, w, h, r, r);
            ctx.clip();
            ctx.fillStyle = cream;
            ctx.fillRect(0, 0, w, h);
            ctx.fillStyle = stripe;
            let step = Math.max(4, Math.min(w, h) * 1.9);
            let span = w + h;
            for (let d = -span; d < span; d += step) {
                ctx.beginPath();
                ctx.moveTo(d, h);
                ctx.lineTo(d + h, 0);
                ctx.lineTo(d + h + step * 0.5, 0);
                ctx.lineTo(d + step * 0.5, h);
                ctx.closePath();
                ctx.fill();
            }
            ctx.restore();
        }
    }

    Rectangle {
        readonly property real dotSize: Math.max(2, 2.4 * decor.u)
        width: dotSize
        height: dotSize
        radius: dotSize / 2
        x: decor.horizontal ? decor.width * 0.18 - width / 2 : (decor.width - width) / 2
        y: decor.horizontal ? (decor.height - height) / 2 : decor.height * 0.18 - height / 2
        color: Festive.gold
        opacity: 0.45 + 0.55 * decor.twinkle
    }

    Rectangle {
        readonly property real dotSize: Math.max(2, 2.4 * decor.u)
        width: dotSize
        height: dotSize
        radius: dotSize / 2
        x: decor.horizontal ? decor.width * 0.82 - width / 2 : (decor.width - width) / 2
        y: decor.horizontal ? (decor.height - height) / 2 : decor.height * 0.82 - height / 2
        color: Festive.green
        opacity: 0.45 + 0.55 * (1.3 - decor.twinkle)
    }
}
