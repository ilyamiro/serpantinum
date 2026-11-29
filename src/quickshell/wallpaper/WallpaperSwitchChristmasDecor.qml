import QtQuick
import "../"
import "../bar/faces/christmas"

Item {
    id: decor
    property real segX: 0
    property real segW: 0
    property bool running: false
    property real cornerRadius: 8

    readonly property real cu: Math.max(0.5, height / 34)
    enabled: false

    Item {
        id: activeCapHost
        x: decor.segX
        y: 0
        width: decor.segW
        height: decor.height
        visible: width > 6 * decor.cu

        Behavior on x { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
        Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }

        Canvas {
            id: activeSnowCap
            readonly property real inset: Math.min(parent.width * 0.16, Math.max(decor.cornerRadius * 0.4, 4 * decor.cu))
            x: inset
            y: -2.2 * decor.cu
            width: Math.max(0, parent.width - inset * 2)
            height: 6.2 * decor.cu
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
                let r = Festive.rng(7353);
                let g = ctx.createLinearGradient(0, 0, 0, h * 0.72);
                g.addColorStop(0, snow);
                g.addColorStop(1, shade);
                ctx.beginPath();
                ctx.moveTo(0, h * 0.48);
                ctx.quadraticCurveTo(w * 0.12, h * 0.08, w * 0.3, h * 0.22);
                ctx.quadraticCurveTo(w * 0.5, h * (0.04 + r() * 0.14), w * 0.72, h * 0.2);
                ctx.quadraticCurveTo(w * 0.88, h * 0.08, w, h * 0.48);
                ctx.quadraticCurveTo(w * 0.84, h * 0.58, w * 0.74, h * 0.46);
                ctx.quadraticCurveTo(w * 0.7, h * 0.88, w * 0.66, h * 0.46);
                ctx.quadraticCurveTo(w * 0.44, h * 0.58, w * 0.28, h * 0.48);
                ctx.quadraticCurveTo(w * 0.24, h * 0.82, w * 0.2, h * 0.46);
                ctx.quadraticCurveTo(w * 0.08, h * 0.56, 0, h * 0.48);
                ctx.closePath();
                ctx.fillStyle = g;
                ctx.fill();
            }
        }
    }

    FestiveHolly {
        u: 0.44 * decor.cu
        mirrored: !I18n.rtl
        leafColor: Festive.green
        berryColor: Festive.red
        x: I18n.rtl ? -4 * decor.cu : decor.width - width + 4 * decor.cu
        y: decor.height - height * 0.64
    }
}
