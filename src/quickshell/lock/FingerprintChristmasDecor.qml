pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../widgets/faces/christmas"
import "../bar/faces/christmas"

Item {
    id: decor
    anchors.fill: parent
    enabled: false

    property string look: "classic"
    property real glyphSize: 56
    property bool running: false
    property real shakeOffsetX: 0

    readonly property real stageSize: Math.min(width, height)
    readonly property real u: Math.max(0.42, glyphSize / 56)
    readonly property bool showDetails: glyphSize >= 28
    readonly property bool isShader: look === "orbit" || look === "liquid"
    readonly property real frameSize: glyphSize * 1.45

    WidgetWreathRing {
        visible: decor.look === "classic"
        anchors.fill: parent
        diameter: decor.glyphSize * 1.48
        u: Math.max(0.42, decor.glyphSize / 82)
        running: decor.running && visible
        lightCount: decor.showDetails ? 6 : 0
        showBow: decor.showDetails
        bowAtBottom: true
        insetRatio: 0.02
        seed: 863
    }

    WidgetBaubleAccent {
        visible: decor.look === "ring"
        anchors.fill: parent
        diameter: decor.glyphSize * 1.54
        u: Math.max(0.42, decor.glyphSize / 72)
        running: decor.running && visible
        showCap: decor.showDetails
        showCandyRing: false
        showHolly: decor.showDetails
        showSparkle: decor.showDetails
        mirrored: I18n.rtl
        seed: 869
    }

    WidgetBaubleAccent {
        visible: decor.look === "pulse"
        anchors.fill: parent
        diameter: decor.glyphSize * 1.24
        u: Math.max(0.4, decor.glyphSize / 76)
        running: decor.running && visible
        showCap: false
        showCandyRing: false
        showHolly: decor.showDetails
        showSparkle: decor.showDetails
        mirrored: I18n.rtl
        seed: 877
    }

    Item {
        id: scannerLayer
        visible: decor.look === "scanner"
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: decor.shakeOffsetX
        width: decor.frameSize
        height: decor.frameSize

        Canvas {
            id: bracketSnow
            anchors.fill: parent
            property color snow: Festive.snow
            property color shade: Festive.snowShade
            property real gSize: decor.glyphSize
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onSnowChanged: requestPaint()
            onShadeChanged: requestPaint()
            onGSizeChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let w = width, h = height;
                if (w <= 8 || h <= 8) return;
                let lw = gSize * 0.06;
                let arm = w * 0.24;
                let o = lw / 2;
                let capH = Math.max(2.2, lw * 0.85);
                let g = ctx.createLinearGradient(0, 0, 0, o + capH);
                g.addColorStop(0, snow);
                g.addColorStop(1, shade);

                function drawCap(x0, x1) {
                    let mid = (x0 + x1) / 2;
                    ctx.beginPath();
                    ctx.moveTo(x0, o + capH * 0.35);
                    ctx.quadraticCurveTo(x0 + (x1 - x0) * 0.25, Math.max(0, o - capH * 0.55), mid, o - capH * 0.2);
                    ctx.quadraticCurveTo(x0 + (x1 - x0) * 0.75, Math.max(0, o - capH * 0.6), x1, o + capH * 0.35);
                    ctx.quadraticCurveTo(mid, o + capH * 0.72, x0, o + capH * 0.35);
                    ctx.closePath();
                    ctx.fillStyle = g;
                    ctx.fill();
                }

                drawCap(o, o + arm);
                drawCap(w - o - arm, w - o);
            }
        }

        FestiveHolly {
            visible: decor.showDetails
            u: Math.max(0.36, decor.u * 0.56)
            mirrored: !I18n.rtl
            leafColor: Festive.green
            berryColor: Festive.red
            x: I18n.rtl ? -width * 0.26 : scannerLayer.width - width * 0.74
            y: -height * 0.28
            rotation: I18n.rtl ? -14 : 14
        }
    }

    Item {
        id: shaderAccents
        visible: (decor.isShader || decor.look === "pulse") && decor.showDetails
        anchors.fill: parent

        Item {
            id: flakeA
            property real spin: 0
            width: Math.max(7, 10.5 * decor.u)
            height: width
            x: (I18n.rtl ? decor.width * 0.84 : decor.width * 0.16) - width / 2
            y: decor.height * 0.18 - height / 2
            opacity: 0.72

            NumberAnimation on spin {
                running: decor.running && shaderAccents.visible && decor.visible
                from: 0
                to: 360
                duration: 14000
                loops: Animation.Infinite
            }

            FestiveSnowflake {
                anchors.fill: parent
                size: parent.width
                rotation: flakeA.spin
            }
        }

        Item {
            id: flakeB
            property real spin: 0
            width: Math.max(6, 8.5 * decor.u)
            height: width
            x: (I18n.rtl ? decor.width * 0.18 : decor.width * 0.82) - width / 2
            y: decor.height * 0.8 - height / 2
            opacity: 0.64

            NumberAnimation on spin {
                running: decor.running && shaderAccents.visible && decor.visible
                from: 360
                to: 0
                duration: 16500
                loops: Animation.Infinite
            }

            FestiveSnowflake {
                anchors.fill: parent
                size: parent.width
                rotation: flakeB.spin
            }
        }

        FestiveHolly {
            visible: decor.isShader && decor.showDetails
            u: Math.max(0.36, decor.u * 0.52)
            mirrored: !I18n.rtl
            leafColor: Festive.green
            berryColor: Festive.red
            x: I18n.rtl ? decor.width * 0.08 : decor.width * 0.92 - width
            y: decor.height * 0.1
            rotation: I18n.rtl ? -12 : 12
        }
    }

    WidgetTwinkleStars {
        visible: decor.showDetails
        anchors.fill: parent
        u: Math.max(0.42, decor.u * 0.85)
        running: decor.running && visible
        maxOpacity: 0.62
        seed: 883
        customPoints: decor.look === "scanner"
            ? (I18n.rtl ? [
                { fx: 0.86, fy: 0.84, size: 5.0, gold: true, period: 1350 },
                { fx: 0.14, fy: 0.82, size: 4.4, gold: false, period: 1650 }
              ] : [
                { fx: 0.14, fy: 0.84, size: 5.0, gold: true, period: 1350 },
                { fx: 0.86, fy: 0.82, size: 4.4, gold: false, period: 1650 }
              ])
            : [
                { fx: 0.14, fy: 0.24, size: 4.8, gold: true, period: 1400 },
                { fx: 0.86, fy: 0.76, size: 4.6, gold: false, period: 1700 },
                { fx: 0.84, fy: 0.22, size: 4.0, gold: true, period: 1550 }
              ]
    }
}
