import QtQuick
import "../../../"
import "../../../reusables"
import "../christmas"

Item {
    id: decor

    property string kind: "hat"
    property real u: 1
    property real iconSize: 16
    property bool running: false
    property bool hovered: false
    property color tint: Festive.red
    property int seed: 0

    width: iconSize
    height: iconSize
    enabled: false

    FestiveTimeline {
        id: swayTimeline
        running: decor.running && decor.visible
    }
    readonly property real sway: Festive.sequence(swayTimeline.elapsed * 1000, 0, [
        [null, (decor.seed % 7) * 180],
        [1, 1500 + (decor.seed % 5) * 140, 1],
        [-1, 1500 + (decor.seed % 5) * 140, 1]
    ])
    readonly property real swing: sway * (hovered ? 2.2 : 1.0)

    Loader {
        sourceComponent: {
            switch (decor.kind) {
            case "hat": return hatComp;
            case "holly": return hollyComp;
            case "snow": return snowComp;
            case "bow": return bowComp;
            case "star": return starComp;
            case "bell": return bellComp;
            default: return null;
            }
        }
    }

    Component {
        id: hatComp
        SantaHat {
            u: decor.u * 0.38
            swaying: false
            baseRotation: -16 + decor.swing * 4
            felt: Festive.red
            x: -decor.u * 3.5
            y: -height + decor.u * 4.5
        }
    }

    Component {
        id: hollyComp
        FestiveHolly {
            u: decor.u * 0.3
            mirrored: true
            leafColor: Festive.green
            berryColor: decor.tint
            x: decor.iconSize - width * 0.62
            y: decor.iconSize - height * 0.55
            rotation: decor.swing * 5
        }
    }

    Component {
        id: snowComp
        Item {
            id: snow
            x: -decor.u
            y: -decor.u * 1.8
            width: decor.iconSize + decor.u * 2
            height: decor.u * 6

            Rectangle {
                width: parent.width
                height: decor.u * 3.2
                radius: height / 2
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Festive.snow }
                    GradientStop { position: 1.0; color: Festive.snowShade }
                }
            }

            Repeater {
                model: [[0.22, 2.2], [0.5, 3.4], [0.74, 1.8]]
                Rectangle {
                    required property var modelData
                    required property int index
                    x: snow.width * modelData[0] - width / 2
                    y: decor.u * 2.4
                    width: decor.u * 1.3
                    height: decor.u * modelData[1] * (1 + 0.12 * Math.sin(decor.sway * Math.PI + index))
                    radius: width / 2
                    color: Qt.rgba(0.85, 0.94, 1.0, 0.95)
                }
            }
        }
    }

    Component {
        id: bowComp
        Item {
            id: bow
            width: decor.u * 9
            height: decor.u * 7
            x: decor.iconSize - width * 0.55
            y: -height * 0.45
            rotation: 14 + decor.swing * 6
            transformOrigin: Item.Center

            Repeater {
                model: 2
                Rectangle {
                    required property int index
                    width: bow.width * 0.52
                    height: bow.height * 0.62
                    radius: height / 2
                    x: index === 0 ? 0 : bow.width * 0.48
                    y: bow.height * 0.06
                    rotation: index === 0 ? -24 : 24
                    color: decor.tint
                    border.width: Math.max(1, decor.u * 0.6)
                    border.color: Qt.darker(decor.tint, 1.6)
                }
            }

            Repeater {
                model: 2
                Rectangle {
                    required property int index
                    width: decor.u * 1.6
                    height: bow.height * 0.5
                    radius: width / 2
                    x: bow.width / 2 - width / 2 + (index === 0 ? -decor.u * 1.3 : decor.u * 1.3)
                    y: bow.height * 0.42
                    rotation: index === 0 ? 22 : -22
                    color: Qt.darker(decor.tint, 1.15)
                }
            }

            Rectangle {
                width: decor.u * 2.8
                height: width
                radius: width / 2
                x: bow.width / 2 - width / 2
                y: bow.height * 0.24
                color: Qt.lighter(decor.tint, 1.15)
                border.width: Math.max(1, decor.u * 0.6)
                border.color: Qt.darker(decor.tint, 1.6)
            }
        }
    }

    Component {
        id: starComp
        Canvas {
            id: star
            width: decor.u * 8
            height: width
            x: decor.iconSize - width * 0.5
            y: -height * 0.5
            rotation: decor.sway * 18
            scale: 0.88 + 0.14 * Math.abs(decor.sway) + (decor.hovered ? 0.15 : 0)
            property color fill: Festive.gold
            onFillChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let c = width / 2, ro = width / 2 - 0.6, ri = ro * 0.45;
                ctx.beginPath();
                for (let i = 0; i < 10; i++) {
                    let r = i % 2 === 0 ? ro : ri;
                    let a = -Math.PI / 2 + i * Math.PI / 5;
                    if (i === 0) ctx.moveTo(c + r * Math.cos(a), c + r * Math.sin(a));
                    else ctx.lineTo(c + r * Math.cos(a), c + r * Math.sin(a));
                }
                ctx.closePath();
                let g = ctx.createRadialGradient(c - ro * 0.3, c - ro * 0.3, 0, c, c, ro);
                g.addColorStop(0, Qt.lighter(fill, 1.35));
                g.addColorStop(1, Qt.darker(fill, 1.2));
                ctx.fillStyle = g;
                ctx.fill();
                ctx.lineWidth = 0.7;
                ctx.strokeStyle = Qt.darker(fill, 1.8);
                ctx.stroke();
            }
        }
    }

    Component {
        id: bellComp
        Item {
            id: bell
            width: decor.u * 8
            height: decor.u * 9
            x: decor.iconSize - width * 0.55
            y: decor.iconSize - height * 0.7
            transformOrigin: Item.Top
            rotation: decor.swing * 14

            Rectangle {
                width: decor.u * 3.4
                height: decor.u * 1.6
                radius: height / 2
                x: bell.width / 2 - width / 2
                color: decor.tint
            }

            Canvas {
                id: bellBody
                y: decor.u * 1.2
                width: bell.width
                height: bell.height - decor.u * 1.2
                property color fill: Festive.gold
                onFillChanged: requestPaint()
                onWidthChanged: requestPaint()
                onPaint: {
                    let ctx = getContext("2d");
                    ctx.reset();
                    let w = width, h = height;
                    ctx.beginPath();
                    ctx.moveTo(w * 0.5, 0);
                    ctx.bezierCurveTo(w * 0.18, 0, w * 0.2, h * 0.5, w * 0.04, h * 0.8);
                    ctx.lineTo(w * 0.96, h * 0.8);
                    ctx.bezierCurveTo(w * 0.8, h * 0.5, w * 0.82, 0, w * 0.5, 0);
                    ctx.closePath();
                    let g = ctx.createLinearGradient(0, 0, w, 0);
                    g.addColorStop(0, Qt.lighter(fill, 1.3));
                    g.addColorStop(1, Qt.darker(fill, 1.35));
                    ctx.fillStyle = g;
                    ctx.fill();
                    ctx.lineWidth = 0.7;
                    ctx.strokeStyle = Qt.darker(fill, 1.9);
                    ctx.stroke();
                    ctx.beginPath();
                    ctx.arc(w * 0.5, h * 0.86, w * 0.13, 0, Math.PI * 2);
                    ctx.fillStyle = Qt.darker(fill, 1.6);
                    ctx.fill();
                }
            }
        }
    }
}
