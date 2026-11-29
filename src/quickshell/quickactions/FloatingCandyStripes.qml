import QtQuick
import "../"

Canvas {
    id: candy
    property real cornerRadius: height / 2
    property color stripeColor: Festive.red
    property color baseColor: Festive.cream
    property real stripeScale: 2.0
    enabled: false

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onCornerRadiusChanged: requestPaint()
    onStripeColorChanged: requestPaint()
    onBaseColorChanged: requestPaint()
    onStripeScaleChanged: requestPaint()

    onPaint: {
        let ctx = getContext("2d");
        ctx.reset();
        let w = width, h = height;
        if (w <= 0 || h <= 0) return;
        let r = Math.min(cornerRadius, w / 2, h / 2);
        ctx.save();
        ctx.beginPath();
        ctx.roundedRect(0, 0, w, h, r, r);
        ctx.clip();
        ctx.fillStyle = baseColor;
        ctx.fillRect(0, 0, w, h);
        ctx.fillStyle = stripeColor;
        let step = Math.max(4, h * stripeScale);
        for (let x = -h - step; x < w + h + step; x += step) {
            ctx.beginPath();
            ctx.moveTo(x, h);
            ctx.lineTo(x + h, 0);
            ctx.lineTo(x + h + step * 0.5, 0);
            ctx.lineTo(x + step * 0.5, h);
            ctx.closePath();
            ctx.fill();
        }
        ctx.restore();
    }
}
