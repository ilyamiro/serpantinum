pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var host
    property real cardRadius: 12
    property real skewFactor: -0.35
    property bool running: false
    anchors.fill: parent
    enabled: false

    readonly property real u: host.s(1)

    Canvas {
        id: candyFrame
        anchors.fill: parent
        property color stripe: Festive.red
        property color cream: Festive.cream
        property real rad: decor.cardRadius
        property real unit: decor.u
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onStripeChanged: requestPaint()
        onCreamChanged: requestPaint()
        onRadChanged: requestPaint()
        onUnitChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let bw = 3.0 * unit;
            let step = 13 * unit;
            let r = Math.min(rad, w / 2, h / 2);
            ctx.save();
            ctx.beginPath();
            ctx.roundedRect(0, 0, w, h, r, r);
            ctx.clip();
            ctx.fillStyle = cream;
            ctx.fillRect(0, 0, w, h);
            ctx.fillStyle = stripe;
            for (let x = -h - step; x < w + step; x += step) {
                ctx.beginPath();
                ctx.moveTo(x, h);
                ctx.lineTo(x + h, 0);
                ctx.lineTo(x + h + step * 0.5, 0);
                ctx.lineTo(x + step * 0.5, h);
                ctx.closePath();
                ctx.fill();
            }
            ctx.globalCompositeOperation = "destination-out";
            ctx.fillStyle = "#000000";
            ctx.beginPath();
            ctx.roundedRect(bw, bw, w - 2 * bw, h - 2 * bw, Math.max(0, r - bw), Math.max(0, r - bw));
            ctx.fill();
            ctx.globalCompositeOperation = "source-over";
            ctx.lineWidth = Math.max(1, 0.8 * unit);
            ctx.strokeStyle = Qt.rgba(0, 0, 0, 0.28);
            ctx.beginPath();
            ctx.roundedRect(bw, bw, w - 2 * bw, h - 2 * bw, Math.max(0, r - bw), Math.max(0, r - bw));
            ctx.stroke();
            ctx.restore();
        }
    }

    Canvas {
        id: topSnowCap
        anchors.fill: parent
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        property real rad: decor.cardRadius
        property real unit: decor.u
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onSnowChanged: requestPaint()
        onShadeChanged: requestPaint()
        onRadChanged: requestPaint()
        onUnitChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let corner = Math.min(rad, w / 2, h / 2);
            ctx.save();
            ctx.beginPath();
            ctx.roundedRect(0, 0, w, h, corner, corner);
            ctx.clip();

            let r = Festive.rng(7129);
            let base = 3.8 * unit;
            let amp = 1.9 * unit;
            let edge = [];
            let px = w;
            edge.push([w, base]);
            while (px > 0) {
                px = Math.max(0, px - 14 * unit * (0.7 + r() * 0.8));
                edge.push([px, base + (r() - 0.3) * amp]);
            }
            let g = ctx.createLinearGradient(0, 0, 0, base + amp);
            g.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.92));
            g.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.78));
            ctx.beginPath();
            ctx.moveTo(0, 0);
            ctx.lineTo(w, 0);
            ctx.lineTo(edge[0][0], edge[0][1]);
            for (let i = 1; i < edge.length; i++) {
                let a = edge[i - 1], b = edge[i];
                ctx.quadraticCurveTo((a[0] + b[0]) / 2, Math.max(a[1], b[1]) + amp * 0.75, b[0], b[1]);
            }
            ctx.closePath();
            ctx.fillStyle = g;
            ctx.fill();

            let count = Math.floor(w / (32 * unit));
            for (let i = 0; i < count; i++) {
                let ix = 16 * unit + r() * Math.max(1, w - 32 * unit);
                let iw = (1.0 + r() * 0.9) * unit;
                let il = (3.0 + r() * 5.5) * unit;
                let top = base + 0.5 * unit;
                let ig = ctx.createLinearGradient(0, top, 0, top + il);
                ig.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.82));
                ig.addColorStop(1, Qt.rgba(shade.r, shade.g, shade.b, 0.14));
                ctx.beginPath();
                ctx.moveTo(ix - iw, top);
                ctx.quadraticCurveTo(ix - iw * 0.3, top + il * 0.6, ix + iw * 0.14, top + il);
                ctx.quadraticCurveTo(ix + iw * 0.38, top + il * 0.5, ix + iw, top);
                ctx.closePath();
                ctx.fillStyle = ig;
                ctx.fill();
            }

            ctx.restore();
        }
    }

    Canvas {
        id: bottomFiligree
        anchors.fill: parent
        property color snow: Festive.snow
        property color gold: Festive.gold
        property real rad: decor.cardRadius
        property real unit: decor.u
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onSnowChanged: requestPaint()
        onGoldChanged: requestPaint()
        onRadChanged: requestPaint()
        onUnitChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w < 80 || h < 80) return;
            let pad = Math.max(8 * unit, rad * 0.68);
            let arm = Math.min(w * 0.1, h * 0.1, 26 * unit);

            function drawCorner(sx, sy, dx, dy) {
                ctx.save();
                ctx.strokeStyle = Qt.rgba(snow.r, snow.g, snow.b, 0.72);
                ctx.lineWidth = Math.max(1.0, 1.4 * unit);
                ctx.lineCap = "round";
                ctx.beginPath();
                ctx.moveTo(sx, sy + dy * arm);
                ctx.lineTo(sx, sy);
                ctx.lineTo(sx + dx * arm, sy);
                ctx.stroke();

                ctx.strokeStyle = Qt.rgba(gold.r, gold.g, gold.b, 0.72);
                ctx.lineWidth = Math.max(0.8, 1.1 * unit);
                ctx.beginPath();
                ctx.moveTo(sx + dx * (arm * 0.28), sy + dy * (arm * 0.66));
                ctx.quadraticCurveTo(sx + dx * (arm * 0.25), sy + dy * (arm * 0.25), sx + dx * (arm * 0.66), sy + dy * (arm * 0.28));
                ctx.stroke();

                ctx.fillStyle = Qt.rgba(snow.r, snow.g, snow.b, 0.88);
                ctx.beginPath();
                ctx.arc(sx + dx * (arm * 0.28), sy + dy * (arm * 0.28), Math.max(1.0, 1.4 * unit), 0, Math.PI * 2);
                ctx.fill();
                ctx.restore();
            }

            drawCorner(pad, h - pad, 1, -1);
            drawCorner(w - pad, h - pad, -1, -1);
        }
    }

    Item {
        id: hollyHost
        width: 34 * decor.u
        height: 26 * decor.u
        x: decor.width - width - 6 * decor.u
        y: 4 * decor.u
        transform: Matrix4x4 {
            property real s: -decor.skewFactor
            matrix: Qt.matrix4x4(1, s, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
        }

        FestiveHolly {
            anchors.centerIn: parent
            u: 1.2 * decor.u
            mirrored: true
            leafColor: Festive.green
            berryColor: Festive.red
        }
    }

    Repeater {
        model: I18n.rtl
            ? [
                { fx: 0.90, fy: 0.91, size: 8.5, period: 1450 },
                { fx: 0.11, fy: 0.89, size: 7.0, period: 1850 }
              ]
            : [
                { fx: 0.10, fy: 0.91, size: 8.5, period: 1450 },
                { fx: 0.89, fy: 0.89, size: 7.0, period: 1850 }
              ]
        delegate: Item {
            id: starItem
            required property var modelData
            width: modelData.size * decor.u
            height: width
            x: decor.width * modelData.fx - width / 2
            y: decor.height * modelData.fy - height / 2
            property real tw: 0.3
            opacity: 0.65 * tw
            scale: 0.6 + 0.4 * tw
            rotation: 40 * tw
            transform: Matrix4x4 {
                property real s: -decor.skewFactor
                matrix: Qt.matrix4x4(1, s, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
            }

            SequentialAnimation on tw {
                running: decor.running && decor.visible
                loops: Animation.Infinite
                NumberAnimation { to: 1.0; duration: starItem.modelData.period; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.25; duration: starItem.modelData.period; easing.type: Easing.InOutSine }
                PauseAnimation { duration: Math.round(starItem.modelData.period * 0.7) }
            }

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: Math.max(1, parent.width * 0.15)
                radius: height / 2
                color: Festive.gold
            }
            Rectangle {
                anchors.centerIn: parent
                width: Math.max(1, parent.width * 0.15)
                height: parent.width
                radius: width / 2
                color: Festive.gold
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
}
