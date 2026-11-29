import QtQuick
import "../"

Item {
    id: decor
    property real u: 1
    property real radius: 12
    property bool running: false
    anchors.fill: parent
    enabled: false

    Canvas {
        id: sheenCanvas
        anchors.fill: parent
        property color gold: Festive.gold
        property color snow: Festive.snow
        property real rad: decor.radius
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onGoldChanged: requestPaint()
        onSnowChanged: requestPaint()
        onRadChanged: requestPaint()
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

            let topG = ctx.createLinearGradient(0, 0, w, 0);
            topG.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.24));
            topG.addColorStop(0.55, Qt.rgba(snow.r, snow.g, snow.b, 0));
            ctx.fillStyle = topG;
            ctx.fillRect(0, 0, w, h);

            let glow = ctx.createRadialGradient(w / 2, 10 * decor.u, 0, w / 2, 10 * decor.u, Math.max(w * 0.9, 18 * decor.u));
            glow.addColorStop(0, Qt.rgba(gold.r, gold.g, gold.b, 0.28));
            glow.addColorStop(1, Qt.rgba(gold.r, gold.g, gold.b, 0));
            ctx.fillStyle = glow;
            ctx.fillRect(0, 0, w, h);

            ctx.restore();
        }
    }

    Item {
        id: starDot
        width: 5.5 * decor.u
        height: width
        x: (decor.width - width) / 2
        y: Math.min(decor.height - height - 2.2 * decor.u, 2.2 * decor.u)
        visible: decor.height >= 26 * decor.u
        property real tw: 0.65
        opacity: 0.45 + 0.55 * tw
        scale: 0.78 + 0.24 * tw
        rotation: 20 * tw

        SequentialAnimation on tw {
            running: decor.running && decor.visible && starDot.visible
            loops: Animation.Infinite
            NumberAnimation { to: 1.0; duration: 1200; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.35; duration: 1200; easing.type: Easing.InOutSine }
        }

        Rectangle {
            anchors.centerIn: parent
            width: parent.width
            height: Math.max(1, 1.1 * decor.u)
            radius: height / 2
            color: Festive.gold
        }
        Rectangle {
            anchors.centerIn: parent
            width: Math.max(1, 1.1 * decor.u)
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
