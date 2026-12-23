pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../../../widgets/faces/christmas"
import "../../../bar/faces/christmas"

Item {
    id: decor
    anchors.fill: parent
    enabled: false

    property bool plain: false
    property real cornerRadius: ThemeBackend.borderRadius
    property string cornerAccent: "holly"
    property bool accentOnStart: false
    property color accentColor: Festive.red
    property bool running: false
    property int seed: 831

    readonly property real cu: Math.max(0.48, height / 40)
    readonly property bool onLeft: I18n.rtl ? !accentOnStart : accentOnStart

    Canvas {
        id: snowCap
        visible: !decor.plain && decor.width >= 36
        readonly property real inset: Math.min(decor.width * 0.16, Math.max(decor.cornerRadius * 0.48, 5 * decor.cu))
        x: inset
        y: -2.2 * decor.cu
        width: Math.max(0, decor.width - inset * 2)
        height: 6.4 * decor.cu
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        property int sVal: decor.seed
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onSnowChanged: requestPaint()
        onShadeChanged: requestPaint()
        onSValChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 2 || h <= 0) return;
            let u = decor.cu;
            let r = Festive.rng(sVal);
            let g = ctx.createLinearGradient(0, 0, 0, h * 0.72);
            g.addColorStop(0, snow);
            g.addColorStop(1, shade);
            let segs = Math.max(4, Math.min(10, Math.round(w / (32 * u))));
            ctx.beginPath();
            ctx.moveTo(0, h * 0.46);
            ctx.quadraticCurveTo(w * 0.04, h * 0.12, w / segs * 0.6, h * 0.2);
            for (let i = 1; i <= segs; i++) {
                let px = Math.min(w, w * i / segs);
                let prevX = w * (i - 1) / segs;
                ctx.quadraticCurveTo((prevX + px) / 2, h * (0.04 + r() * 0.14), px, i === segs ? h * 0.46 : h * (0.16 + r() * 0.14));
            }
            ctx.lineTo(w, h * 0.48);
            for (let i = segs - 1; i >= 0; i--) {
                let px = w * i / segs;
                let nextX = w * (i + 1) / segs;
                let midX = (px + nextX) / 2;
                let dip = (i === 1 || i === segs - 2) ? h * 0.88 : h * (0.46 + r() * 0.12);
                ctx.quadraticCurveTo(midX, dip, px, h * 0.46);
            }
            ctx.closePath();
            ctx.fillStyle = g;
            ctx.fill();
        }
    }

    FestiveHolly {
        visible: !decor.plain && decor.cornerAccent === "holly" && decor.width >= 44
        u: 0.48 * decor.cu
        mirrored: !decor.onLeft
        leafColor: Festive.green
        berryColor: decor.accentColor
        x: decor.onLeft ? -width * 0.3 : decor.width - width * 0.7
        y: decor.height - height * 0.58
    }

    Canvas {
        id: cornerBow
        visible: !decor.plain && decor.cornerAccent === "bow" && decor.width >= 44
        readonly property real u: decor.cu
        width: 12.5 * u
        height: 10.5 * u
        x: decor.onLeft ? -width * 0.36 : decor.width - width * 0.64
        y: decor.height - height * 0.6
        property color ribbon: decor.accentColor
        property color gold: Festive.gold
        onUChanged: requestPaint()
        onRibbonChanged: requestPaint()
        onGoldChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || height <= 0) return;
            ctx.scale(u * 0.9, u * 0.9);
            ctx.save();
            ctx.translate(6.8, 4.8);
            ctx.fillStyle = Qt.darker(ribbon, 1.3);
            ctx.beginPath();
            ctx.moveTo(-0.5, 0.5); ctx.lineTo(-3.0, 5.2); ctx.lineTo(-1.4, 4.5); ctx.lineTo(-0.5, 5.8); ctx.lineTo(0, 1);
            ctx.moveTo(0.5, 0.5); ctx.lineTo(3.0, 5.2); ctx.lineTo(1.4, 4.5); ctx.lineTo(0.5, 5.8); ctx.lineTo(0, 1);
            ctx.fill();
            ctx.fillStyle = ribbon;
            ctx.beginPath();
            ctx.moveTo(0, 0); ctx.bezierCurveTo(-1.8, -3.2, -5.2, -2.3, -4.2, 0.5); ctx.bezierCurveTo(-3.6, 2.0, -1.4, 1.2, 0, 0);
            ctx.moveTo(0, 0); ctx.bezierCurveTo(1.8, -3.2, 5.2, -2.3, 4.2, 0.5); ctx.bezierCurveTo(3.6, 2.0, 1.4, 1.2, 0, 0);
            ctx.fill();
            ctx.strokeStyle = Qt.darker(ribbon, 1.7);
            ctx.lineWidth = 0.45;
            ctx.stroke();
            let bg = ctx.createRadialGradient(-0.35, -0.35, 0.1, 0, 0, 1.4);
            bg.addColorStop(0, Qt.lighter(gold, 1.35));
            bg.addColorStop(1, Qt.darker(gold, 1.25));
            ctx.beginPath();
            ctx.arc(0, 0, 1.3, 0, Math.PI * 2);
            ctx.fillStyle = bg;
            ctx.fill();
            ctx.restore();
        }
    }

    Canvas {
        id: cornerStar
        visible: !decor.plain && decor.cornerAccent === "star" && decor.width >= 40
        readonly property real su: decor.cu * 0.92
        width: 10.5 * su
        height: width
        x: decor.onLeft ? -width * 0.3 : decor.width - width * 0.7
        y: -height * 0.36
        property real shimmer: 1.0
        scale: 0.92 + 0.1 * shimmer
        SequentialAnimation on shimmer {
            running: decor.running && cornerStar.visible && decor.visible
            loops: Animation.Infinite
            NumberAnimation { to: 0.55; duration: 1400; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1.0; duration: 1400; easing.type: Easing.InOutSine }
        }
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
                let rad = i % 2 === 0 ? ro : ri;
                let a = -Math.PI / 2 + i * Math.PI / 5;
                if (i === 0) ctx.moveTo(c + rad * Math.cos(a), c + rad * Math.sin(a));
                else ctx.lineTo(c + rad * Math.cos(a), c + rad * Math.sin(a));
            }
            ctx.closePath();
            let g = ctx.createRadialGradient(c - ro * 0.3, c - ro * 0.3, 0, c, c, ro);
            g.addColorStop(0, Qt.lighter(fill, 1.4));
            g.addColorStop(1, Qt.darker(fill, 1.2));
            ctx.fillStyle = g;
            ctx.fill();
            ctx.lineWidth = Math.max(0.5, 0.5 * decor.cu);
            ctx.strokeStyle = Qt.darker(fill, 1.8);
            ctx.stroke();
        }
    }

    WidgetTwinkleStars {
        visible: decor.plain || decor.width >= 88
        anchors.fill: parent
        u: Math.max(0.45, decor.cu * 0.85)
        running: decor.running && visible
        maxOpacity: decor.plain ? 0.62 : 0.52
        seed: decor.seed + 17
        customPoints: decor.plain
            ? (I18n.rtl ? [
                { fx: 0.08, fy: 0.24, size: 5.0, gold: true, period: 1400 },
                { fx: 0.92, fy: 0.78, size: 4.4, gold: false, period: 1700 }
              ] : [
                { fx: 0.92, fy: 0.24, size: 5.0, gold: true, period: 1400 },
                { fx: 0.08, fy: 0.78, size: 4.4, gold: false, period: 1700 }
              ])
            : (decor.onLeft ? [
                { fx: 0.92, fy: 0.82, size: 4.8, gold: true, period: 1500 }
              ] : [
                { fx: 0.08, fy: 0.82, size: 4.8, gold: true, period: 1500 }
              ])
    }
}
