pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: decor
    anchors.fill: parent
    enabled: false

    property string shape: "rect"
    property real cornerRadius: 0
    property real frameX: 0
    property real frameY: 0
    property real frameW: width
    property real frameH: height
    property bool running: false

    readonly property real minDim: Math.min(frameW, frameH)
    readonly property real u: Math.max(0.45, minDim / 140)
    readonly property bool showDetails: minDim >= 52

    Item {
        id: frameBox
        x: decor.frameX
        y: decor.frameY
        width: decor.frameW
        height: decor.frameH
        clip: decor.shape === "rect"

        Loader {
            active: decor.shape === "rect" || decor.shape === "rounded"
            anchors.fill: parent
            sourceComponent: WidgetSnowCap {
                anchors.fill: parent
                u: decor.u
                radius: decor.shape === "rounded" ? decor.cornerRadius : 0
                thickness: decor.shape === "rect" ? 0.85 : 0.9
                showIcicles: decor.showDetails
                seed: decor.shape === "rect" ? 181 : 182
            }
        }

        Loader {
            active: decor.shape === "rect" && decor.showDetails
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Math.min(frameBox.height, Math.ceil(Math.min(frameBox.width * 0.22, frameBox.height * 0.22, 20 * decor.u) + Math.max(2.5, 4.0 * decor.u) * 2 + 4))
            sourceComponent: Canvas {
                id: cornerFiligree
                anchors.fill: parent
                property color snow: Festive.snow
                property color gold: Festive.gold
                property real unit: decor.u
                property real fullH: frameBox.height
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onFullHChanged: requestPaint()
                onSnowChanged: requestPaint()
                onGoldChanged: requestPaint()
                onUnitChanged: requestPaint()

                onPaint: {
                    let ctx = getContext("2d");
                    ctx.reset();
                    let w = width, h = height, fh = fullH;
                    if (w < 52 || fh < 52 || h <= 0) return;
                    let u = unit;
                    let arm = Math.min(w * 0.22, fh * 0.22, 20 * u);
                    let pad = Math.max(2.5, 4.0 * u);

                    function drawCorner(sx, sy, dx, dy) {
                        ctx.save();
                        ctx.strokeStyle = Qt.rgba(snow.r, snow.g, snow.b, 0.72);
                        ctx.lineWidth = Math.max(1.0, 1.3 * u);
                        ctx.lineCap = "round";
                        ctx.beginPath();
                        ctx.moveTo(sx, sy + dy * arm);
                        ctx.lineTo(sx, sy);
                        ctx.lineTo(sx + dx * arm, sy);
                        ctx.stroke();

                        ctx.strokeStyle = Qt.rgba(gold.r, gold.g, gold.b, 0.65);
                        ctx.lineWidth = Math.max(0.8, 1.0 * u);
                        ctx.beginPath();
                        ctx.moveTo(sx + dx * (arm * 0.26), sy + dy * (arm * 0.65));
                        ctx.quadraticCurveTo(sx + dx * (arm * 0.24), sy + dy * (arm * 0.24), sx + dx * (arm * 0.65), sy + dy * (arm * 0.26));
                        ctx.stroke();

                        ctx.fillStyle = Qt.rgba(snow.r, snow.g, snow.b, 0.85);
                        ctx.beginPath();
                        ctx.arc(sx + dx * (arm * 0.26), sy + dy * (arm * 0.26), Math.max(1.0, 1.3 * u), 0, Math.PI * 2);
                        ctx.fill();
                        ctx.restore();
                    }

                    drawCorner(pad, h - pad, 1, -1);
                    drawCorner(w - pad, h - pad, -1, -1);
                }
            }
        }

        Loader {
            active: (decor.shape === "rect" || decor.shape === "rounded") && decor.showDetails
            sourceComponent: FestiveHolly {
                u: decor.u * 0.68
                mirrored: I18n.rtl
                leafColor: Festive.green
                berryColor: Festive.red
                readonly property real padX: decor.shape === "rounded" ? Math.max(3, decor.cornerRadius * 0.28) : Math.max(2, 3 * decor.u)
                readonly property real padY: Math.max(2, 3 * decor.u)
                x: I18n.rtl ? padX : Math.max(0, frameBox.width - width - padX)
                y: padY
                rotation: I18n.rtl ? -10 : 10
            }
        }

        Loader {
            active: decor.shape === "rounded" && decor.showDetails
            anchors.fill: parent
            sourceComponent: WidgetTwinkleStars {
                anchors.fill: parent
                u: decor.u
                running: decor.running
                maxOpacity: 0.6
                seed: 482
                customPoints: I18n.rtl
                    ? [
                        { fx: 0.88, fy: 0.88, size: 6.2, gold: true, period: 1400 },
                        { fx: 0.14, fy: 0.84, size: 5.0, gold: false, period: 1800 }
                      ]
                    : [
                        { fx: 0.12, fy: 0.88, size: 6.2, gold: true, period: 1400 },
                        { fx: 0.86, fy: 0.84, size: 5.0, gold: false, period: 1800 }
                      ]
            }
        }

        Loader {
            active: decor.shape === "round"
            anchors.fill: parent
            sourceComponent: WidgetWreathRing {
                anchors.fill: parent
                diameter: Math.min(frameBox.width, frameBox.height)
                u: Math.max(0.45, Math.min(frameBox.width, frameBox.height) / 140)
                running: decor.running
                lightCount: decor.showDetails ? 6 : 0
                showBow: decor.showDetails
                bowAtBottom: false
                insetRatio: 0.025
                seed: 681
            }
        }
    }
}
