import QtQuick
import "../"
import "../bar/faces/christmas"

Item {
    id: decor
    property real cornerRadius: 10
    property bool outerOnLeft: I18n.rtl

    readonly property real cu: Math.max(0.5, height / 32)
    enabled: false

    Canvas {
        id: snowCap
        readonly property real inset: Math.min(decor.width * 0.18, Math.max(decor.cornerRadius * 0.5, 5 * decor.cu))
        x: inset
        y: -2.0 * decor.cu
        width: Math.max(0, decor.width - inset * 2)
        height: 6.0 * decor.cu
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
            let r = Festive.rng(5453);
            let g = ctx.createLinearGradient(0, 0, 0, h * 0.72);
            g.addColorStop(0, snow);
            g.addColorStop(1, shade);
            ctx.beginPath();
            ctx.moveTo(0, h * 0.48);
            ctx.quadraticCurveTo(w * 0.14, h * 0.1, w * 0.34, h * 0.22);
            ctx.quadraticCurveTo(w * 0.54, h * (0.04 + r() * 0.14), w * 0.74, h * 0.2);
            ctx.quadraticCurveTo(w * 0.88, h * 0.1, w, h * 0.48);
            ctx.quadraticCurveTo(w * 0.82, h * 0.56, w * 0.72, h * 0.46);
            ctx.quadraticCurveTo(w * 0.68, h * 0.86, w * 0.64, h * 0.46);
            ctx.quadraticCurveTo(w * 0.42, h * 0.56, w * 0.28, h * 0.48);
            ctx.quadraticCurveTo(w * 0.24, h * 0.8, w * 0.2, h * 0.46);
            ctx.quadraticCurveTo(w * 0.08, h * 0.56, 0, h * 0.48);
            ctx.closePath();
            ctx.fillStyle = g;
            ctx.fill();
        }
    }

    FestiveHolly {
        u: 0.44 * decor.cu
        mirrored: !decor.outerOnLeft
        leafColor: Festive.green
        berryColor: Festive.red
        x: decor.outerOnLeft ? -width * 0.32 : decor.width - width * 0.68
        y: decor.height - height * 0.58
    }
}
