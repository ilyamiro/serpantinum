import QtQuick
import "../../../"
import "../../../reusables"

Item {
    id: decor

    property string kind: "pumpkin"
    property real u: 1
    property real iconSize: 16
    property bool running: false
    property bool hovered: false
    property int tintIndex: 0
    property int seed: 0

    readonly property color orange: Festive.festive(ThemeBackend.peach, 0.07, 0.86, 0.98)
    readonly property color purple: Festive.festive(ThemeBackend.mauve, 0.78, 0.6, 0.9)
    readonly property color slime: Festive.festive(ThemeBackend.green, 0.3, 0.82, 0.88)
    readonly property color bone: "#f3eee2"
    readonly property color glow: "#ffd76a"
    readonly property color tint: [orange, slime, glow][tintIndex % 3]

    width: iconSize
    height: iconSize
    enabled: false

    FestiveTimeline {
        id: timeline
        running: decor.running && decor.visible
    }
    readonly property real t: timeline.elapsed + (seed % 11) * 0.37
    readonly property real sway: Math.sin(t * (1.9 + (seed % 5) * 0.12))
    readonly property real swing: sway * (hovered ? 2.2 : 1.0)

    Loader {
        sourceComponent: {
            switch (decor.kind) {
            case "pumpkin": return pumpkinComp;
            case "bat": return batComp;
            case "spider": return spiderComp;
            case "hat": return witchHatComp;
            case "ghost": return ghostComp;
            case "web": return webComp;
            default: return null;
            }
        }
    }

    Component {
        id: pumpkinComp
        Canvas {
            id: pumpkin
            width: decor.u * 8.5
            height: decor.u * 7.5
            x: decor.iconSize - width * 0.6
            y: decor.iconSize - height * 0.62
            rotation: decor.swing * 4
            property color fill: decor.orange
            property color stem: decor.slime
            onFillChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let w = width, h = height;
                ctx.fillStyle = Qt.darker(stem, 1.5);
                ctx.beginPath();
                ctx.moveTo(w * 0.46, h * 0.28);
                ctx.quadraticCurveTo(w * 0.44, h * 0.08, w * 0.6, 0);
                ctx.lineTo(w * 0.62, h * 0.08);
                ctx.quadraticCurveTo(w * 0.54, h * 0.14, w * 0.56, h * 0.28);
                ctx.closePath();
                ctx.fill();
                let lobes = [[0.0, 0.5, Qt.darker(fill, 1.35)], [0.5, 0.5, Qt.darker(fill, 1.35)], [0.2, 0.6, fill]];
                for (let i = 0; i < lobes.length; i++) {
                    let g = ctx.createLinearGradient(0, h * 0.2, 0, h);
                    g.addColorStop(0, Qt.lighter(lobes[i][2], 1.2));
                    g.addColorStop(1, Qt.darker(lobes[i][2], 1.3));
                    ctx.fillStyle = g;
                    ctx.beginPath();
                    ctx.ellipse(w * lobes[i][0], h * 0.2, w * lobes[i][1], h * 0.8);
                    ctx.fill();
                }
                ctx.lineWidth = 0.7;
                ctx.strokeStyle = Qt.darker(fill, 1.9);
                ctx.beginPath();
                ctx.ellipse(w * 0.2, h * 0.2, w * 0.6, h * 0.8);
                ctx.stroke();
            }

            Canvas {
                anchors.fill: parent
                opacity: 0.55 + 0.45 * (0.5 + 0.3 * Math.sin(decor.t * 7.3) + 0.2 * Math.sin(decor.t * 12.7 + 1.3))
                property color fill: decor.glow
                onFillChanged: requestPaint()
                onWidthChanged: requestPaint()
                onPaint: {
                    let ctx = getContext("2d");
                    ctx.reset();
                    let w = width, h = height;
                    ctx.fillStyle = fill;
                    ctx.beginPath();
                    ctx.moveTo(w * 0.3, h * 0.58);
                    ctx.lineTo(w * 0.38, h * 0.42);
                    ctx.lineTo(w * 0.46, h * 0.58);
                    ctx.closePath();
                    ctx.moveTo(w * 0.54, h * 0.58);
                    ctx.lineTo(w * 0.62, h * 0.42);
                    ctx.lineTo(w * 0.7, h * 0.58);
                    ctx.closePath();
                    ctx.fill();
                    ctx.beginPath();
                    ctx.moveTo(w * 0.28, h * 0.7);
                    ctx.lineTo(w * 0.38, h * 0.76);
                    ctx.lineTo(w * 0.44, h * 0.7);
                    ctx.lineTo(w * 0.5, h * 0.78);
                    ctx.lineTo(w * 0.56, h * 0.7);
                    ctx.lineTo(w * 0.62, h * 0.76);
                    ctx.lineTo(w * 0.72, h * 0.7);
                    ctx.quadraticCurveTo(w * 0.5, h * 0.94, w * 0.28, h * 0.7);
                    ctx.closePath();
                    ctx.fill();
                }
            }
        }
    }

    Component {
        id: batComp
        Item {
            id: bat
            width: decor.u * 11
            height: decor.u * 5
            x: decor.iconSize - width * 0.5
            y: -height * 0.55 + decor.u * 1.2 * Math.sin(decor.t * 2.3)
            rotation: decor.swing * 6
            readonly property real flap: Math.sin(decor.t * (decor.hovered ? 16 : 9))

            Repeater {
                model: 2
                Canvas {
                    required property int index
                    width: bat.width * 0.5
                    height: bat.height
                    x: index === 0 ? 0 : bat.width * 0.5
                    transform: Rotation {
                        origin.x: index === 0 ? width : 0
                        origin.y: height * 0.4
                        angle: (index === 0 ? 1 : -1) * bat.flap * 22
                    }
                    property color fill: Qt.darker(decor.purple, 1.25)
                    onFillChanged: requestPaint()
                    onWidthChanged: requestPaint()
                    onPaint: {
                        let ctx = getContext("2d");
                        ctx.reset();
                        let w = width, h = height;
                        if (index === 1) {
                            ctx.translate(w, 0);
                            ctx.scale(-1, 1);
                        }
                        ctx.beginPath();
                        ctx.moveTo(w, h * 0.3);
                        ctx.quadraticCurveTo(w * 0.5, 0, 0, h * 0.1);
                        ctx.quadraticCurveTo(w * 0.12, h * 0.55, w * 0.1, h * 0.85);
                        ctx.quadraticCurveTo(w * 0.28, h * 0.6, w * 0.42, h * 0.8);
                        ctx.quadraticCurveTo(w * 0.56, h * 0.58, w * 0.7, h * 0.82);
                        ctx.quadraticCurveTo(w * 0.8, h * 0.6, w, h * 0.7);
                        ctx.closePath();
                        ctx.fillStyle = fill;
                        ctx.fill();
                        ctx.lineWidth = 0.6;
                        ctx.strokeStyle = Qt.lighter(fill, 1.5);
                        ctx.stroke();
                    }
                }
            }

            Rectangle {
                width: decor.u * 2.6
                height: decor.u * 3.6
                radius: width / 2
                x: bat.width / 2 - width / 2
                y: bat.height * 0.1
                color: Qt.darker(decor.purple, 1.5)

                Repeater {
                    model: 2
                    Rectangle {
                        required property int index
                        width: Math.max(1, decor.u * 0.7)
                        height: width
                        radius: width / 2
                        x: parent.width * (index === 0 ? 0.22 : 0.56)
                        y: parent.height * 0.25
                        color: decor.tint
                    }
                }
            }
        }
    }

    Component {
        id: spiderComp
        Item {
            id: spider
            x: decor.iconSize - decor.u * 1.5
            y: -decor.u * 4
            readonly property real drop: decor.hovered ? 1 : Festive.sequence(timeline.elapsed * 1000, 0, [
                [null, 600 + (decor.seed % 7) * 260],
                [1, 1100, 1],
                [null, 1600],
                [0, 1300, 1],
                [null, 2200]
            ])
            property real threadLength: decor.u * (4 + 8 * drop)
            rotation: decor.sway * 5
            transformOrigin: Item.TopLeft

            Behavior on threadLength { enabled: decor.hovered; NumberAnimation { duration: 260; easing.type: Easing.OutBack } }

            Rectangle {
                x: -width / 2
                width: Math.max(1, decor.u * 0.45)
                height: spider.threadLength
                color: Qt.rgba(decor.bone.r, decor.bone.g, decor.bone.b, 0.7)
            }

            Canvas {
                width: decor.u * 7
                height: decor.u * 5.5
                x: -width / 2
                y: spider.threadLength - decor.u * 1
                property color body: Qt.darker(decor.purple, 1.35)
                property color legs: decor.bone
                property color eyes: decor.tint
                onBodyChanged: requestPaint()
                onEyesChanged: requestPaint()
                onWidthChanged: requestPaint()
                onPaint: {
                    let ctx = getContext("2d");
                    ctx.reset();
                    let w = width, h = height, cx = w / 2, cy = h * 0.5;
                    ctx.lineWidth = 0.6;
                    ctx.strokeStyle = legs;
                    for (let s = -1; s <= 1; s += 2) {
                        for (let i = 0; i < 4; i++) {
                            let a = -0.9 + i * 0.55;
                            ctx.beginPath();
                            ctx.moveTo(cx, cy);
                            let kx = cx + s * w * 0.28 * Math.cos(a), ky = cy + h * 0.28 * Math.sin(a) - h * 0.14;
                            ctx.lineTo(kx, ky);
                            ctx.lineTo(cx + s * w * 0.48 * Math.cos(a * 0.6), ky + h * 0.34);
                            ctx.stroke();
                        }
                    }
                    ctx.fillStyle = body;
                    ctx.beginPath();
                    ctx.ellipse(cx - w * 0.17, cy - h * 0.32, w * 0.34, h * 0.64);
                    ctx.fill();
                    ctx.strokeStyle = Qt.lighter(body, 1.6);
                    ctx.stroke();
                    ctx.fillStyle = eyes;
                    ctx.beginPath();
                    ctx.arc(cx - w * 0.06, cy - h * 0.12, Math.max(0.5, w * 0.04), 0, Math.PI * 2);
                    ctx.arc(cx + w * 0.06, cy - h * 0.12, Math.max(0.5, w * 0.04), 0, Math.PI * 2);
                    ctx.fill();
                }
            }
        }
    }

    Component {
        id: witchHatComp
        Canvas {
            id: witchHat
            width: decor.u * 10
            height: decor.u * 10
            x: -decor.u * 3.5
            y: -height + decor.u * 4.5
            transformOrigin: Item.Bottom
            rotation: -14 + decor.swing * 4
            property color felt: Qt.darker(decor.purple, 1.6)
            property color band: decor.tint
            onFeltChanged: requestPaint()
            onBandChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let w = width, h = height;
                ctx.fillStyle = felt;
                ctx.beginPath();
                ctx.ellipse(0, h * 0.7, w, h * 0.24);
                ctx.fill();
                ctx.beginPath();
                ctx.moveTo(w * 0.24, h * 0.8);
                ctx.quadraticCurveTo(w * 0.34, h * 0.3, w * 0.5, h * 0.2);
                ctx.quadraticCurveTo(w * 0.7, h * 0.08, w * 0.9, h * 0.04);
                ctx.quadraticCurveTo(w * 0.66, h * 0.24, w * 0.76, h * 0.8);
                ctx.closePath();
                let g = ctx.createLinearGradient(0, 0, w, h);
                g.addColorStop(0, Qt.lighter(felt, 1.5));
                g.addColorStop(1, felt);
                ctx.fillStyle = g;
                ctx.fill();
                ctx.save();
                ctx.clip();
                ctx.fillStyle = band;
                ctx.fillRect(0, h * 0.62, w, h * 0.12);
                ctx.restore();
                ctx.lineWidth = 0.6;
                ctx.strokeStyle = Qt.lighter(felt, 2.0);
                ctx.stroke();
                ctx.strokeStyle = decor.glow;
                ctx.strokeRect(w * 0.45, h * 0.62, w * 0.12, h * 0.12);
            }
        }
    }

    Component {
        id: ghostComp
        Canvas {
            id: ghost
            width: decor.u * 7
            height: decor.u * 8
            x: decor.iconSize - width * 0.55
            y: decor.iconSize - height * 0.8 - decor.u * (1 + Math.sin(decor.t * 2.1)) - (decor.hovered ? decor.u * 3 : 0)
            rotation: decor.swing * 8
            opacity: 0.78 + 0.18 * Math.sin(decor.t * 1.6)
            property color fill: decor.bone
            onFillChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let w = width, h = height;
                ctx.beginPath();
                ctx.moveTo(w * 0.08, h * 0.45);
                ctx.arc(w * 0.5, h * 0.45, w * 0.42, Math.PI, 0, false);
                ctx.lineTo(w * 0.92, h * 0.92);
                ctx.quadraticCurveTo(w * 0.78, h * 0.76, w * 0.64, h * 0.92);
                ctx.quadraticCurveTo(w * 0.5, h * 0.76, w * 0.36, h * 0.92);
                ctx.quadraticCurveTo(w * 0.22, h * 0.76, w * 0.08, h * 0.92);
                ctx.closePath();
                let g = ctx.createLinearGradient(0, 0, w, h);
                g.addColorStop(0, fill);
                g.addColorStop(1, Qt.darker(fill, 1.25));
                ctx.fillStyle = g;
                ctx.fill();
                ctx.fillStyle = "#2a2233";
                ctx.beginPath();
                ctx.ellipse(w * 0.28, h * 0.34, w * 0.14, h * 0.16);
                ctx.ellipse(w * 0.56, h * 0.34, w * 0.14, h * 0.16);
                ctx.fill();
                ctx.beginPath();
                ctx.ellipse(w * 0.42, h * 0.56, w * 0.14, h * 0.12);
                ctx.fill();
            }
        }
    }

    Component {
        id: webComp
        Canvas {
            id: web
            width: decor.u * 10
            height: width
            x: -decor.u * 3
            y: -decor.u * 3
            transformOrigin: Item.TopLeft
            rotation: decor.hovered ? decor.sway * 6 : decor.sway * 1.5
            property color thread: decor.bone
            onThreadChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let w = width;
                ctx.lineWidth = 0.55;
                ctx.strokeStyle = Qt.rgba(thread.r, thread.g, thread.b, 0.8);
                let spokes = 5;
                ctx.beginPath();
                for (let i = 0; i < spokes; i++) {
                    let a = i * (Math.PI / 2) / (spokes - 1);
                    ctx.moveTo(0, 0);
                    ctx.lineTo(w * Math.cos(a), w * Math.sin(a));
                }
                let rings = [0.32, 0.58, 0.86];
                for (let r = 0; r < rings.length; r++) {
                    for (let i = 0; i < spokes - 1; i++) {
                        let a0 = i * (Math.PI / 2) / (spokes - 1);
                        let a1 = (i + 1) * (Math.PI / 2) / (spokes - 1);
                        let am = (a0 + a1) / 2, rr = w * rings[r];
                        ctx.moveTo(rr * Math.cos(a0), rr * Math.sin(a0));
                        ctx.quadraticCurveTo(rr * 0.78 * Math.cos(am), rr * 0.78 * Math.sin(am), rr * Math.cos(a1), rr * Math.sin(a1));
                    }
                }
                ctx.stroke();
            }
        }
    }
}
