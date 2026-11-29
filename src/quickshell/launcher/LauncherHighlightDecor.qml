import QtQuick
import "../"

Item {
    id: decor
    property real u: 1
    property real radius: 8
    property bool running: false
    anchors.fill: parent
    enabled: false

    Canvas {
        id: sheenCanvas
        anchors.fill: parent
        property color gold: Festive.gold
        property color snow: Festive.snow
        property real rad: decor.radius
        property bool rtl: I18n.rtl
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onGoldChanged: requestPaint()
        onSnowChanged: requestPaint()
        onRadChanged: requestPaint()
        onRtlChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let r = Math.min(rad, w / 2, h / 2);

            ctx.save();
            ctx.beginPath();
            ctx.roundedRect(0, 0, w, h, r, r);
            ctx.clip();

            let topG = ctx.createLinearGradient(0, 0, 0, 6 * decor.u);
            topG.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.2));
            topG.addColorStop(1, Qt.rgba(snow.r, snow.g, snow.b, 0));
            ctx.fillStyle = topG;
            ctx.fillRect(0, 0, w, 6 * decor.u);

            let gx = rtl ? 18 * decor.u : w - 18 * decor.u;
            let glow = ctx.createRadialGradient(gx, h / 2, 0, gx, h / 2, Math.max(h * 1.1, 36 * decor.u));
            glow.addColorStop(0, Qt.rgba(gold.r, gold.g, gold.b, 0.24));
            glow.addColorStop(1, Qt.rgba(gold.r, gold.g, gold.b, 0));
            ctx.fillStyle = glow;
            ctx.fillRect(0, 0, w, h);

            ctx.restore();
        }
    }

    Item {
        id: northStar
        width: 10 * decor.u
        height: width
        x: I18n.rtl ? 10 * decor.u : decor.width - width - 10 * decor.u
        y: (decor.height - height) / 2
        property real tw: 0.65
        opacity: 0.45 + 0.55 * tw
        scale: 0.78 + 0.25 * tw
        rotation: 20 * tw

        SequentialAnimation on tw {
            running: decor.running && decor.visible
            loops: Animation.Infinite
            NumberAnimation { to: 1.0; duration: 1200; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.35; duration: 1200; easing.type: Easing.InOutSine }
        }

        Rectangle {
            anchors.centerIn: parent
            width: parent.width
            height: Math.max(1, 1.3 * decor.u)
            radius: height / 2
            color: Festive.gold
        }
        Rectangle {
            anchors.centerIn: parent
            width: Math.max(1, 1.3 * decor.u)
            height: parent.height
            radius: width / 2
            color: Festive.gold
        }
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.36
            height: width
            radius: width / 2
            color: Festive.cream
        }
    }
}
