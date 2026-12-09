pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: decorRoot
    anchors.fill: parent
    enabled: false

    property string mode: "overlay"
    property real faceSize: Math.min(width, height)
    property real pillRadius: Math.min(width, height) / 2
    property bool running: false
    property real surfaceOpacity: 1.0

    readonly property real u: Math.max(0.45, faceSize / 140)
    readonly property bool isPill: mode === "pill"

    Loader {
        active: decorRoot.isPill
        anchors.fill: parent
        sourceComponent: Item {
            anchors.fill: parent

            Rectangle {
                opacity: decorRoot.surfaceOpacity
                anchors.fill: parent
                radius: decorRoot.pillRadius
                gradient: Gradient {
                    orientation: Gradient.Vertical
                    GradientStop { position: 0.0; color: Qt.rgba(Festive.blue.r, Festive.blue.g, Festive.blue.b, 0.09) }
                    GradientStop { position: 1.0; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.06) }
                }
            }

            Canvas {
                id: rimCanvas
                anchors.fill: parent
                opacity: 0.45
                property color goldCol: Festive.gold
                property color redCol: Festive.red
                property real unit: decorRoot.u
                property real rad: decorRoot.pillRadius

                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                onGoldColChanged: requestPaint()
                onRedColChanged: requestPaint()
                onUnitChanged: requestPaint()
                onRadChanged: requestPaint()

                onPaint: {
                    let ctx = getContext("2d");
                    ctx.reset();
                    if (!visible || width <= 8 || height <= 8) return;
                    let inset = Math.max(2.5, 3.0 * unit);
                    let rx = width / 2 - inset;
                    let ry = Math.max(0, Math.min(rx, rad - inset));
                    if (rx <= 2 || ry <= 2) return;
                    let straight = Math.max(0, height - 2 * inset - 2 * ry);
                    let arcLen = Math.PI * ry;
                    let perim = 2 * straight + 2 * arcLen;
                    let step = Math.max(5.5, 7.5 * unit);
                    let count = Math.max(12, Math.round(perim / step));
                    let dotR = Math.max(0.85, 1.05 * unit);
                    let cx = width / 2;
                    let topCy = inset + ry;
                    let botCy = height - inset - ry;

                    for (let i = 0; i < count; i++) {
                        let d = (i / count) * perim;
                        let px = cx;
                        let py = topCy;
                        if (d < arcLen) {
                            let a = Math.PI + (d / arcLen) * Math.PI;
                            px = cx + Math.cos(a) * ry;
                            py = topCy + Math.sin(a) * ry;
                        } else if (d < arcLen + straight) {
                            px = cx + ry;
                            py = topCy + (d - arcLen);
                        } else if (d < 2 * arcLen + straight) {
                            let a = ((d - arcLen - straight) / arcLen) * Math.PI;
                            px = cx + Math.cos(a) * ry;
                            py = botCy + Math.sin(a) * ry;
                        } else {
                            px = cx - ry;
                            py = botCy - (d - 2 * arcLen - straight);
                        }
                        ctx.beginPath();
                        ctx.arc(px, py, dotR, 0, Math.PI * 2);
                        ctx.fillStyle = (i % 2 === 0) ? goldCol : redCol;
                        ctx.fill();
                    }
                }
            }

            WidgetTwinkleStars {
                u: decorRoot.u * 0.85
                running: decorRoot.running
                seed: 721
                maxOpacity: 0.62
                customPoints: [
                    { fx: 0.17, fy: 0.49, size: 4.5, gold: true, period: 1400 },
                    { fx: 0.83, fy: 0.51, size: 4.2, gold: false, period: 1750 },
                    { fx: 0.5, fy: 0.08, size: 4.0, gold: true, period: 1550 }
                ]
            }
        }
    }

    Loader {
        active: !decorRoot.isPill && decorRoot.faceSize >= 70
        anchors.fill: parent
        sourceComponent: Item {
            anchors.fill: parent

            SantaHat {
                id: pillHat
                u: Math.max(0.42, decorRoot.faceSize / 160)
                swaying: decorRoot.running && visible
                baseRotation: 18
                felt: Festive.red
                x: Math.max(2, Math.min(decorRoot.width - width - 2, decorRoot.width / 2 + decorRoot.faceSize * 0.14 - width * 0.35))
                y: Math.max(2, Math.min(decorRoot.height - height - 2, decorRoot.height / 2 - decorRoot.faceSize * 0.42))
            }

            FestiveHolly {
                id: pillHolly
                u: Math.max(0.42, decorRoot.faceSize / 155)
                leafColor: Festive.green
                berryColor: Festive.red
                mirrored: I18n.rtl
                x: I18n.rtl
                    ? Math.max(2, Math.min(decorRoot.width - width - 2, decorRoot.width / 2 + decorRoot.faceSize * 0.38 - width))
                    : Math.max(2, Math.min(decorRoot.width - width - 2, decorRoot.width / 2 - decorRoot.faceSize * 0.38))
                y: Math.max(2, Math.min(decorRoot.height - height - 2, decorRoot.height / 2 + decorRoot.faceSize * 0.22))
            }
        }
    }
}
