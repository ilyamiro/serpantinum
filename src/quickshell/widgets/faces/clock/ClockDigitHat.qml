pragma ComponentBehavior: Bound
import QtQuick
import "../../../"

Item {
    id: hatHost
    enabled: false

    property string digit: "0"
    property real digitX: 0
    property real digitY: 0
    property real digitWidth: 20
    property real digitHeight: 40
    property bool stretched: false
    property bool mirrored: false
    property bool running: false
    property real minY: 0
    property real boundsWidth: parent ? parent.width : 9999
    property real boundsHeight: parent ? parent.height : 9999

    readonly property var shapeProfile: {
        let d = digit && digit.length > 0 ? digit.charAt(0) : "0";
        if (stretched) {
            switch (d) {
            case "1": return { ax: 0.76, tilt: -20, arch: 0.08, wMul: 0.96, sink: 0.26 };
            case "4": return { ax: 0.66, tilt: -16, arch: 0.06, wMul: 0.94, sink: 0.26 };
            case "5": return { ax: 0.50, tilt: -4,  arch: 0.03, wMul: 0.98, sink: 0.28 };
            case "7": return { ax: 0.52, tilt: 5,   arch: 0.03, wMul: 0.98, sink: 0.28 };
            case "6": return { ax: 0.56, tilt: 7,   arch: 0.14, wMul: 0.96, sink: 0.26 };
            case "2": return { ax: 0.52, tilt: 6,   arch: 0.18, wMul: 0.98, sink: 0.26 };
            case "3": return { ax: 0.52, tilt: -5,  arch: 0.18, wMul: 0.98, sink: 0.26 };
            default:  return { ax: 0.50, tilt: -6,  arch: 0.18, wMul: 0.98, sink: 0.26 };
            }
        }
        switch (d) {
        case "1": return { ax: 0.56, tilt: -15, arch: 0.06, wMul: 1.06, sink: 0.24 };
        case "4": return { ax: 0.62, tilt: -14, arch: 0.06, wMul: 0.86, sink: 0.24 };
        case "5": return { ax: 0.50, tilt: -4,  arch: 0.03, wMul: 0.92, sink: 0.26 };
        case "7": return { ax: 0.52, tilt: 5,   arch: 0.03, wMul: 0.94, sink: 0.26 };
        case "2": return { ax: 0.52, tilt: 6,   arch: 0.16, wMul: 0.90, sink: 0.26 };
        case "3": return { ax: 0.52, tilt: -5,  arch: 0.16, wMul: 0.90, sink: 0.26 };
        case "6": return { ax: 0.55, tilt: 7,   arch: 0.14, wMul: 0.88, sink: 0.26 };
        case "9": return { ax: 0.50, tilt: -6,  arch: 0.16, wMul: 0.90, sink: 0.26 };
        default:  return { ax: 0.50, tilt: -7,  arch: 0.16, wMul: 0.92, sink: 0.26 };
        }
    }

    readonly property real targetW: Math.max(12, Math.min(digitHeight * 0.74, digitWidth * shapeProfile.wMul * 1.12))
    readonly property real targetH: targetW * 0.76
    readonly property real anchorLocalX: digitX + digitWidth * (mirrored ? (1 - shapeProfile.ax) : shapeProfile.ax)
    readonly property real brimCenterFrac: mirrored ? 0.55 : 0.45
    readonly property real desiredX: anchorLocalX - targetW * brimCenterFrac
    readonly property real desiredY: digitY - targetH * (0.86 - shapeProfile.sink)
    readonly property real clampedX: Math.max(0, Math.min(Math.max(0, boundsWidth - targetW), desiredX))
    readonly property real clampedY: Math.max(minY, Math.min(Math.max(minY, boundsHeight - targetH), desiredY))

    x: clampedX
    y: clampedY
    width: targetW
    height: targetH
    visible: digitWidth >= 4 && digitHeight >= 10

    property real sway: 0
    SequentialAnimation on sway {
        running: hatHost.running && hatHost.visible
        loops: Animation.Infinite
        NumberAnimation { to: 1; duration: 1900; easing.type: Easing.InOutSine }
        NumberAnimation { to: -1; duration: 1900; easing.type: Easing.InOutSine }
    }

    transformOrigin: Item.Bottom
    rotation: (mirrored ? -shapeProfile.tilt : shapeProfile.tilt) + sway * 3.2

    Canvas {
        id: hatCanvas
        anchors.fill: parent
        property color felt: Festive.red
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        property real archAmount: hatHost.shapeProfile.arch
        property bool flipX: hatHost.mirrored

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onFeltChanged: requestPaint()
        onSnowChanged: requestPaint()
        onShadeChanged: requestPaint()
        onArchAmountChanged: requestPaint()
        onFlipXChanged: requestPaint()

        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 2 || h <= 2) return;

            ctx.save();
            if (flipX) {
                ctx.translate(w, 0);
                ctx.scale(-1, 1);
            }

            let brimY = h * 0.80;
            let archDrop = h * archAmount * 0.65;
            let brimLeft = w * 0.10;
            let brimRight = w * 0.80;
            let brimSpan = brimRight - brimLeft;

            let g = ctx.createLinearGradient(brimLeft, h * 0.14, brimRight, brimY);
            g.addColorStop(0, Qt.lighter(felt, 1.25));
            g.addColorStop(1, Qt.darker(felt, 1.45));

            ctx.beginPath();
            ctx.moveTo(brimLeft + brimSpan * 0.04, brimY + archDrop * 0.45);
            ctx.bezierCurveTo(
                brimLeft + brimSpan * 0.08, h * 0.24,
                brimLeft + brimSpan * 0.46, h * 0.04,
                w * 0.84, h * 0.18
            );
            ctx.bezierCurveTo(
                w * 0.72, h * 0.34,
                brimRight - brimSpan * 0.06, h * 0.56,
                brimRight - brimSpan * 0.02, brimY + archDrop * 0.45
            );
            ctx.quadraticCurveTo(
                brimLeft + brimSpan * 0.50, brimY - archDrop * 0.55,
                brimLeft + brimSpan * 0.04, brimY + archDrop * 0.45
            );
            ctx.closePath();
            ctx.fillStyle = g;
            ctx.fill();
            ctx.strokeStyle = Qt.darker(felt, 1.9);
            ctx.lineWidth = Math.max(0.55, w * 0.022);
            ctx.stroke();

            ctx.beginPath();
            ctx.moveTo(brimLeft + brimSpan * 0.22, brimY - h * 0.14);
            ctx.bezierCurveTo(
                brimLeft + brimSpan * 0.28, h * 0.36,
                brimLeft + brimSpan * 0.46, h * 0.22,
                w * 0.68, h * 0.24
            );
            ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.24);
            ctx.lineWidth = Math.max(0.75, w * 0.036);
            ctx.lineCap = "round";
            ctx.stroke();

            function fluff(cx, cy, rad) {
                let fg = ctx.createRadialGradient(cx - rad * 0.28, cy - rad * 0.32, rad * 0.1, cx, cy, rad);
                fg.addColorStop(0, snow);
                fg.addColorStop(1, shade);
                ctx.beginPath();
                ctx.arc(cx, cy, rad, 0, Math.PI * 2);
                ctx.fillStyle = fg;
                ctx.fill();
            }

            let puffCount = 6;
            let basePuffR = Math.max(1.8, h * 0.125);
            for (let i = 0; i < puffCount; i++) {
                let t = i / (puffCount - 1);
                let px = brimLeft + brimSpan * t;
                let curve = 4 * t * (1 - t);
                let py = brimY + archDrop * (0.45 - curve * 0.95);
                let pr = basePuffR * (0.9 + 0.16 * curve);
                fluff(px, py, pr);
            }

            fluff(w * 0.86, h * 0.21, Math.max(2.1, h * 0.145));
            ctx.restore();
        }
    }
}
