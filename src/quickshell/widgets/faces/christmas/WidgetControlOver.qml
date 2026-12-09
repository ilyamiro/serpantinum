pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../../../reusables"

Item {
    id: overRoot
    anchors.fill: parent
    enabled: false

    property string detailKind: "holly"
    property bool showSnowCap: true
    property bool mirrored: I18n.rtl
    property int seed: 61
    property bool running: false
    property color accentColor: Festive.red

    readonly property real u: Math.max(0.45, Math.min(width, height) / 24)

    Loader {
        active: overRoot.showSnowCap && overRoot.width > 12
        sourceComponent: Canvas {
            id: capCanvas
            x: Math.min(overRoot.width * 0.14, 4.2 * overRoot.u)
            y: -2.2 * overRoot.u
            width: Math.max(0, overRoot.width - 2 * x)
            height: 5.8 * overRoot.u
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
                if (w <= 2 || h <= 0) return;
                let r = Festive.rng(overRoot.seed);
                let g = ctx.createLinearGradient(0, 0, 0, h);
                g.addColorStop(0, snow);
                g.addColorStop(1, shade);
                ctx.beginPath();
                ctx.moveTo(0, h * 0.52);
                ctx.quadraticCurveTo(w * 0.08, h * 0.08, w * 0.24, h * 0.18);
                for (let i = 1; i <= 3; i++) {
                    let px = w * (0.24 + i * 0.24);
                    ctx.quadraticCurveTo(px - w * 0.12, -h * 0.04 + r() * h * 0.2, Math.min(w, px), h * (0.16 + r() * 0.14));
                }
                ctx.lineTo(w, h * 0.52);
                ctx.quadraticCurveTo(w * 0.84, h * 0.6, w * 0.72, h * 0.48);
                ctx.quadraticCurveTo(w * 0.68, h * 0.9, w * 0.64, h * 0.48);
                ctx.quadraticCurveTo(w * 0.42, h * 0.58, w * 0.32, h * 0.5);
                ctx.quadraticCurveTo(w * 0.28, h * 0.84, w * 0.24, h * 0.48);
                ctx.quadraticCurveTo(w * 0.1, h * 0.6, 0, h * 0.52);
                ctx.closePath();
                ctx.fillStyle = g;
                ctx.fill();
                let edgeCol = Qt.darker(shade, 1.3);
                ctx.lineWidth = Math.max(0.5, 0.42 * overRoot.u);
                ctx.strokeStyle = Qt.rgba(edgeCol.r, edgeCol.g, edgeCol.b, 0.42);
                ctx.stroke();
            }
        }
    }

    Loader {
        active: overRoot.detailKind === "holly" || overRoot.detailKind === "bow" || overRoot.detailKind === "star"
        sourceComponent: overRoot.detailKind === "holly" ? hollyComp : (overRoot.detailKind === "bow" ? bowComp : starComp)
    }

    Component {
        id: hollyComp
        Canvas {
            id: hollyCanvas
            readonly property real hu: overRoot.u * 0.64
            x: overRoot.mirrored ? overRoot.width - width + 2.0 * hu : -2.0 * hu
            y: -3.2 * hu
            width: 14 * hu
            height: 11 * hu
            property color leaf: Festive.green
            property color berry: overRoot.accentColor
            property bool mir: overRoot.mirrored
            onHuChanged: requestPaint()
            onLeafChanged: requestPaint()
            onBerryChanged: requestPaint()
            onMirChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                if (width <= 0 || height <= 0) return;
                if (mir) {
                    ctx.translate(width, 0);
                    ctx.scale(-1, 1);
                }
                ctx.scale(hu, hu);
                function lf(cx, cy, ang) {
                    ctx.save();
                    ctx.translate(cx, cy);
                    ctx.rotate(ang);
                    ctx.beginPath();
                    ctx.moveTo(0, 0);
                    ctx.quadraticCurveTo(2, -2.2, 4, -1.4);
                    ctx.quadraticCurveTo(5, -2.6, 7, -1.2);
                    ctx.quadraticCurveTo(6, 0, 7, 1.2);
                    ctx.quadraticCurveTo(5, 2.6, 4, 1.4);
                    ctx.quadraticCurveTo(2, 2.2, 0, 0);
                    let g = ctx.createLinearGradient(0, -2, 0, 2);
                    g.addColorStop(0, Qt.lighter(leaf, 1.3));
                    g.addColorStop(1, Qt.darker(leaf, 1.5));
                    ctx.fillStyle = g;
                    ctx.fill();
                    ctx.strokeStyle = Qt.rgba(1, 1, 1, 0.3);
                    ctx.lineWidth = 0.35;
                    ctx.beginPath();
                    ctx.moveTo(0.6, 0);
                    ctx.lineTo(6.2, 0);
                    ctx.stroke();
                    ctx.restore();
                }
                lf(5.5, 5.5, Math.PI + 0.35);
                lf(5.5, 5.5, -0.25);
                let bs = [[5, 5], [6.8, 6], [5.6, 7.2]];
                for (let i = 0; i < bs.length; i++) {
                    let rg = ctx.createRadialGradient(bs[i][0] - 0.4, bs[i][1] - 0.4, 0.1, bs[i][0], bs[i][1], 1.3);
                    rg.addColorStop(0, Qt.lighter(berry, 1.5));
                    rg.addColorStop(1, Qt.darker(berry, 1.4));
                    ctx.fillStyle = rg;
                    ctx.beginPath();
                    ctx.arc(bs[i][0], bs[i][1], 1.2, 0, Math.PI * 2);
                    ctx.fill();
                }
            }
        }
    }

    Component {
        id: bowComp
        Canvas {
            id: bowCanvas
            readonly property real bu: overRoot.u * 0.8
            x: (overRoot.width - width) / 2
            y: -4.0 * bu
            width: 12 * bu
            height: 9 * bu
            property color col: overRoot.accentColor
            onBuChanged: requestPaint()
            onColChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                if (width <= 0 || height <= 0) return;
                ctx.translate(width / 2, 3.6 * bu);
                ctx.scale(bu, bu);
                ctx.fillStyle = Qt.darker(col, 1.25);
                ctx.beginPath();
                ctx.moveTo(-0.5, 0.4); ctx.lineTo(-2.4, 4.8); ctx.lineTo(-1.2, 4.2); ctx.lineTo(-0.4, 5.1); ctx.lineTo(0, 0.8);
                ctx.moveTo(0.5, 0.4); ctx.lineTo(2.4, 4.8); ctx.lineTo(1.2, 4.2); ctx.lineTo(0.4, 5.1); ctx.lineTo(0, 0.8);
                ctx.fill();
                ctx.fillStyle = col;
                ctx.beginPath();
                ctx.moveTo(0, 0); ctx.bezierCurveTo(-1.8, -3.0, -5.0, -2.2, -4.2, 0.4); ctx.bezierCurveTo(-3.6, 2.0, -1.3, 1.2, 0, 0);
                ctx.moveTo(0, 0); ctx.bezierCurveTo(1.8, -3.0, 5.0, -2.2, 4.2, 0.4); ctx.bezierCurveTo(3.6, 2.0, 1.3, 1.2, 0, 0);
                ctx.fill();
                ctx.strokeStyle = Qt.darker(col, 1.6);
                ctx.lineWidth = 0.45;
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(0, 0, 1.15, 0, Math.PI * 2);
                ctx.fillStyle = Qt.lighter(col, 1.2);
                ctx.fill();
            }
        }
    }

    Component {
        id: starComp
        Canvas {
            id: starCanvas
            readonly property real su: overRoot.u * 0.88
            width: 10 * su
            height: width
            x: overRoot.mirrored ? -width * 0.34 : overRoot.width - width * 0.66
            y: -height * 0.42
            FestiveTimeline {
                id: shimmerTimeline
                running: overRoot.running && overRoot.visible
            }
            readonly property real shimmer: 0.75 + 0.25 * Math.cos(Math.PI * shimmerTimeline.elapsed / 1.4)
            scale: 0.92 + 0.1 * shimmer
            property color fill: Festive.gold
            onFillChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                if (width <= 0) return;
                let c = width / 2, ro = width / 2 - 0.6, ri = ro * 0.44;
                ctx.beginPath();
                for (let i = 0; i < 10; i++) {
                    let r = i % 2 === 0 ? ro : ri;
                    let a = -Math.PI / 2 + i * Math.PI / 5;
                    if (i === 0) ctx.moveTo(c + r * Math.cos(a), c + r * Math.sin(a));
                    else ctx.lineTo(c + r * Math.cos(a), c + r * Math.sin(a));
                }
                ctx.closePath();
                let g = ctx.createRadialGradient(c - ro * 0.3, c - ro * 0.3, 0, c, c, ro);
                g.addColorStop(0, Qt.lighter(fill, 1.4));
                g.addColorStop(1, Qt.darker(fill, 1.2));
                ctx.fillStyle = g;
                ctx.fill();
                ctx.lineWidth = Math.max(0.5, 0.5 * overRoot.u);
                ctx.strokeStyle = Qt.darker(fill, 1.8);
                ctx.stroke();
            }
        }
    }
}
