pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../christmas"

Item {
    id: decor
    anchors.fill: parent
    enabled: false

    property bool running: false
    property real digitsX: 0
    property real digitsY: 0
    property real digitsWidth: 0
    property real digitsHeight: 0
    property real cw: 1
    property real gap: 0
    property real colonW: 1
    property real stroke: 1

    readonly property real u: Math.max(0.45, Math.min(width, height) / 140)
    readonly property real colonCenterX: digitsX + 2 * (cw + gap) + colonW / 2
    readonly property real dotSize: Math.max(1, stroke * 1.1)

    Canvas {
        id: snowWisps
        anchors.fill: parent

        property color snowColor: Festive.snow
        property color shadeColor: Festive.snowShade
        property real dx: decor.digitsX
        property real dy: decor.digitsY
        property real colW: decor.cw
        property real colGap: decor.gap
        property real colColon: decor.colonW
        property real strokeW: decor.stroke

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onSnowColorChanged: requestPaint()
        onShadeColorChanged: requestPaint()
        onDxChanged: requestPaint()
        onDyChanged: requestPaint()
        onColWChanged: requestPaint()
        onColGapChanged: requestPaint()
        onColColonChanged: requestPaint()
        onStrokeWChanged: requestPaint()

        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || height <= 0 || colW < 4) return;
            let offsets = [
                0,
                colW + colGap,
                2 * (colW + colGap) + colColon + colGap,
                3 * (colW + colGap) + colColon + colGap
            ];
            let capH = Math.max(2.5, Math.min(8.5, strokeW * 0.55));
            let baseY = Math.max(capH * 0.45, dy + strokeW * 0.25);

            for (let i = 0; i < offsets.length; i++) {
                let x0 = dx + offsets[i] + colW * 0.06;
                let w = colW * 0.88;
                let grad = ctx.createLinearGradient(0, baseY - capH * 0.5, 0, baseY + capH * 0.7);
                grad.addColorStop(0, Qt.rgba(snowColor.r, snowColor.g, snowColor.b, 0.92));
                grad.addColorStop(1, Qt.rgba(shadeColor.r, shadeColor.g, shadeColor.b, 0.72));

                ctx.beginPath();
                ctx.moveTo(x0, baseY + capH * 0.12);
                ctx.bezierCurveTo(
                    x0 + w * 0.22, baseY - capH * 0.58,
                    x0 + w * 0.78, baseY - capH * 0.58,
                    x0 + w, baseY + capH * 0.12
                );
                ctx.quadraticCurveTo(x0 + w * 0.75, baseY + capH * 0.56, x0 + w * 0.5, baseY + capH * 0.26);
                ctx.quadraticCurveTo(x0 + w * 0.25, baseY + capH * 0.62, x0, baseY + capH * 0.12);
                ctx.closePath();
                ctx.fillStyle = grad;
                ctx.fill();
            }
        }
    }

    Repeater {
        model: 2
        delegate: Item {
            id: colonDot
            required property int index

            readonly property color dotColor: index === 0 ? Festive.red : Festive.green
            property real glow: 1.0

            width: decor.dotSize * 2.4
            height: width
            x: decor.colonCenterX - width / 2
            y: decor.digitsY + decor.digitsHeight * (index === 0 ? 0.35 : 0.65) - height / 2

            SequentialAnimation on glow {
                running: decor.running && decor.visible
                loops: Animation.Infinite
                PauseAnimation { duration: colonDot.index * 650 }
                NumberAnimation { to: 0.45; duration: 1100; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.0; duration: 1100; easing.type: Easing.InOutSine }
            }

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: width
                radius: width / 2
                color: Qt.rgba(colonDot.dotColor.r, colonDot.dotColor.g, colonDot.dotColor.b, 0.26 * colonDot.glow)
            }

            Rectangle {
                anchors.centerIn: parent
                width: decor.dotSize
                height: width
                radius: width / 2
                color: Qt.lighter(colonDot.dotColor, 0.86 + 0.28 * colonDot.glow)
            }
        }
    }

    WidgetTwinkleStars {
        u: decor.u
        running: decor.running
        maxOpacity: 0.56
        seed: 457
        customPoints: [
            { fx: 0.12, fy: 0.04, size: 4.8, gold: true, period: 1400 },
            { fx: 0.88, fy: 0.04, size: 4.5, gold: false, period: 1650 },
            { fx: 0.50, fy: 0.96, size: 4.6, gold: true, period: 1800 }
        ]
    }
}
