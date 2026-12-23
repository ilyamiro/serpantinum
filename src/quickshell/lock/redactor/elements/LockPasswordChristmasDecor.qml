pragma ComponentBehavior: Bound
import QtQuick
import "../../../"

Item {
    id: decor
    anchors.fill: parent
    enabled: false

    property real cornerRadius: ThemeBackend.borderRadius
    property bool focused: false
    property bool hasText: false
    property bool hasError: false
    property bool isBusy: false
    property bool glass: false
    property bool running: false

    readonly property real cu: Math.max(0.5, height / 40)

    Canvas {
        id: candyRing
        anchors.fill: parent
        opacity: decor.hasError ? 0.78 : (decor.focused ? 0.48 : (decor.glass ? 0.24 : 0.18))
        visible: opacity > 0.01 && decor.width > 12 && decor.height > 12
        Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        property color stripe: decor.hasError ? Festive.red : (decor.isBusy ? Festive.gold : Festive.red)
        property color cream: Festive.cream
        property real rad: decor.cornerRadius
        property real unit: decor.cu
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onStripeChanged: requestPaint()
        onCreamChanged: requestPaint()
        onRadChanged: requestPaint()
        onUnitChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || height <= 0) return;
            let lw = Math.max(1, 1.15 * unit);
            let r = Math.max(0, Math.min(rad, Math.min(width, height) / 2) - lw / 2);
            let x = lw / 2, y = lw / 2, w = width - lw, h = height - lw;
            ctx.lineWidth = lw;
            ctx.beginPath();
            ctx.roundedRect(x, y, w, h, r, r);
            ctx.strokeStyle = cream;
            ctx.stroke();
            let d = Math.max(2.5, 3.2 * unit);
            ctx.setLineDash([d, d]);
            ctx.beginPath();
            ctx.roundedRect(x, y, w, h, r, r);
            ctx.strokeStyle = stripe;
            ctx.stroke();
        }
    }

    Canvas {
        id: snowCap
        readonly property real inset: Math.min(decor.width * 0.12, Math.max(decor.cornerRadius * 0.55, 6 * decor.cu))
        x: inset
        y: -2.4 * decor.cu
        width: Math.max(0, decor.width - inset * 2)
        height: 6.8 * decor.cu
        opacity: decor.glass ? 0.85 : 1.0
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
            let u = decor.cu;
            let r = Festive.rng(8419);
            let g = ctx.createLinearGradient(0, 0, 0, h * 0.72);
            g.addColorStop(0, snow);
            g.addColorStop(1, shade);
            let segs = Math.max(5, Math.min(12, Math.round(w / (34 * u))));
            ctx.beginPath();
            ctx.moveTo(0, h * 0.44);
            ctx.quadraticCurveTo(w * 0.03, h * 0.14, w / segs * 0.6, h * 0.2);
            for (let i = 1; i <= segs; i++) {
                let px = Math.min(w, w * i / segs);
                let prevX = w * (i - 1) / segs;
                ctx.quadraticCurveTo((prevX + px) / 2, h * (0.02 + r() * 0.16), px, i === segs ? h * 0.44 : h * (0.16 + r() * 0.14));
            }
            ctx.lineTo(w, h * 0.48);
            for (let i = segs - 1; i >= 0; i--) {
                let px = w * i / segs;
                let nextX = w * (i + 1) / segs;
                let midX = (px + nextX) / 2;
                let dip = (i === 1 || i === segs - 2) ? h * 0.9 : h * (0.46 + r() * 0.12);
                ctx.quadraticCurveTo(midX, dip, px, h * 0.46);
            }
            ctx.closePath();
            ctx.fillStyle = g;
            ctx.fill();
        }
    }

    Canvas {
        id: cornerBow
        readonly property real u: decor.cu
        width: 13 * u
        height: 11 * u
        x: I18n.rtl ? decor.width - width * 0.58 : -width * 0.42
        y: decor.height - height * 0.62
        property color ribbon: Festive.red
        property color gold: Festive.gold
        onUChanged: requestPaint()
        onRibbonChanged: requestPaint()
        onGoldChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || height <= 0) return;
            ctx.scale(u, u);
            ctx.save();
            ctx.translate(6.5, 4.6);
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

    Item {
        id: focusStar
        width: 8.5 * decor.cu
        height: width
        x: I18n.rtl ? 5 * decor.cu : decor.width - width - 5 * decor.cu
        y: decor.height - height * 0.55
        property real tw: 0.4
        readonly property bool energized: decor.focused || decor.hasText || decor.isBusy
        opacity: energized ? (0.45 + 0.55 * tw) : 0.3
        scale: 0.72 + 0.32 * tw
        rotation: 25 * tw

        SequentialAnimation on tw {
            running: decor.running && focusStar.energized && decor.visible
            loops: Animation.Infinite
            NumberAnimation { to: 1.0; duration: 1100; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.3; duration: 1100; easing.type: Easing.InOutSine }
        }

        Rectangle {
            anchors.centerIn: parent
            width: parent.width
            height: Math.max(1, 1.3 * decor.cu)
            radius: height / 2
            color: decor.hasError ? Festive.red : Festive.gold
        }
        Rectangle {
            anchors.centerIn: parent
            width: Math.max(1, 1.3 * decor.cu)
            height: parent.height
            radius: width / 2
            color: decor.hasError ? Festive.red : Festive.gold
        }
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.34
            height: width
            radius: width / 2
            color: Festive.snow
        }
    }
}
