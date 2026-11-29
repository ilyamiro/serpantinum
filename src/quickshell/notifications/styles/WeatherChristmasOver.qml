import QtQuick
import "../../"
import "../../reusables"

Item {
    id: decor
    required property var card
    anchors.fill: parent

    readonly property int seed: 1 + Math.floor(card.timestamp) % 9973
    readonly property real tileX: I18n.rtl ? width - card.s(10) - card.s(40) : card.s(10)
    readonly property real tileY: card.contentTopPad
    readonly property real tileSize: card.s(40)
    readonly property real tileRadius: card.s(10)

    QtObject {
        id: cardView
        readonly property real timestamp: decor.card.timestamp
        readonly property real cardRadius: decor.card.cardRadius
        readonly property real contentTopPad: decor.card.contentTopPad
        readonly property bool decorActive: decor.card.decorActive
        readonly property bool isHovered: decor.card.isHovered
        readonly property int urgency: decor.card.urgency
        readonly property bool showIcon: false
        function s(v) { return decor.card.s(v); }
    }

    Item {
        id: tile
        visible: decor.card.showIcon
        x: decor.tileX
        y: decor.tileY
        width: decor.tileSize
        height: decor.tileSize

        Rectangle {
            anchors.fill: parent
            radius: decor.tileRadius
            gradient: Gradient {
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.6; color: "transparent" }
                GradientStop { position: 1.0; color: Qt.rgba(0.85, 0.93, 1, 0.3) }
            }
        }

        Item {
            anchors.fill: parent
            clip: true

            Repeater {
                model: 7
                delegate: Rectangle {
                    property real fallRaw: index / 7
                    readonly property real fall: fallRaw % 1
                    NumberAnimation on fallRaw {
                        running: decor.card.decorActive && tile.visible
                        from: index / 7
                        to: index / 7 + 1
                        duration: 3800 + index * 330
                        loops: Animation.Infinite
                    }
                    width: decor.card.s(1.3 + (index % 3) * 0.55)
                    height: width
                    radius: width / 2
                    color: Festive.snow
                    x: tile.width * (0.14 + ((index * 37) % 71) / 71 * 0.72) + Math.sin(fall * Math.PI * 2 + index) * decor.card.s(2.2)
                    y: -height + (tile.height + height) * fall
                    opacity: 0.85 * Math.sin(fall * Math.PI)
                }
            }
        }

        SettledCanvas {
            id: tileSnowCanvas
            targetWidth: parent.width
            targetHeight: parent.height
            property color snow: Festive.snow
            property color shade: Festive.snowShade
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let w = width, h = height;
                if (w <= 0 || h <= 0) return;
                let u = decor.card.s(1);
                let r = Festive.rng(decor.seed + 51);
                let top = h - 4.5 * u;
                let g = ctx.createLinearGradient(0, top - 2 * u, 0, h);
                g.addColorStop(0, snow);
                g.addColorStop(1, shade);
                ctx.beginPath();
                ctx.moveTo(0, h);
                let px = 0, py = top + (r() - 0.5) * 2 * u;
                ctx.lineTo(px, py);
                while (px < w) {
                    let nx = Math.min(w, px + 7 * u * (0.8 + r() * 0.5));
                    let ny = top + (r() - 0.5) * 2.4 * u;
                    ctx.quadraticCurveTo((px + nx) / 2, Math.min(py, ny) - 2 * u * (0.5 + r() * 0.6), nx, ny);
                    px = nx; py = ny;
                }
                ctx.lineTo(w, h);
                ctx.closePath();
                ctx.fillStyle = g;
                ctx.fill();
                ctx.globalCompositeOperation = "destination-in";
                ctx.beginPath();
                ctx.roundedRect(0, 0, w, h, decor.tileRadius, decor.tileRadius);
                ctx.fillStyle = "#000000";
                ctx.fill();
            }
        }

        SettledCanvas {
            id: tileFrameCanvas
            targetWidth: parent.width
            targetHeight: parent.height
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                let w = width, h = height, rad = decor.tileRadius;
                if (w <= 0 || h <= 0) return;
                let bw = decor.card.s(1.7);
                let step = decor.card.s(5);
                ctx.fillStyle = Festive.cream;
                ctx.fillRect(0, 0, w, h);
                ctx.fillStyle = Festive.red;
                for (let x = -h - step; x < w + step; x += step) {
                    ctx.beginPath();
                    ctx.moveTo(x, h);
                    ctx.lineTo(x + h, 0);
                    ctx.lineTo(x + h + step * 0.5, 0);
                    ctx.lineTo(x + step * 0.5, h);
                    ctx.closePath();
                    ctx.fill();
                }
                ctx.fillStyle = "#000000";
                ctx.globalCompositeOperation = "destination-in";
                ctx.beginPath();
                ctx.roundedRect(0, 0, w, h, rad, rad);
                ctx.fill();
                ctx.globalCompositeOperation = "destination-out";
                ctx.beginPath();
                ctx.roundedRect(bw, bw, w - 2 * bw, h - 2 * bw, Math.max(0, rad - bw), Math.max(0, rad - bw));
                ctx.fill();
                ctx.globalCompositeOperation = "source-over";
                ctx.lineWidth = Math.max(1, decor.card.s(0.7));
                ctx.strokeStyle = Qt.rgba(0, 0, 0, 0.28);
                ctx.beginPath();
                ctx.roundedRect(bw, bw, w - 2 * bw, h - 2 * bw, Math.max(0, rad - bw), Math.max(0, rad - bw));
                ctx.stroke();
            }
        }

        Repeater {
            model: [{ fx: 0.78, fy: 0.3, size: 7, period: 1100 }, { fx: 0.24, fy: 0.62, size: 5, period: 1500 }]
            delegate: Item {
                x: tile.width * modelData.fx - width / 2
                y: tile.height * modelData.fy - height / 2
                width: decor.card.s(modelData.size)
                height: width
                property real tw: 0.2
                SequentialAnimation on tw {
                    running: decor.card.decorActive && tile.visible
                    loops: Animation.Infinite
                    NumberAnimation { to: 1.0; duration: modelData.period; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0.2; duration: modelData.period; easing.type: Easing.InOutSine }
                    PauseAnimation { duration: modelData.period }
                }
                opacity: 0.9 * tw
                scale: 0.5 + 0.5 * tw
                rotation: 45 * tw
                Rectangle { anchors.centerIn: parent; width: parent.width; height: Math.max(1, parent.width * 0.16); radius: height / 2; color: "white" }
                Rectangle { anchors.centerIn: parent; width: Math.max(1, parent.width * 0.16); height: parent.width; radius: width / 2; color: "white" }
            }
        }

        Canvas {
            id: bow
            readonly property real u: decor.card.s(1.35)
            width: 14 * u
            height: 12 * u
            x: I18n.rtl ? tile.width - width * 0.62 : -width * 0.38
            y: tile.height - height * 0.7
            property color ribbon: Festive.red
            onUChanged: requestPaint()
            onRibbonChanged: requestPaint()
            onPaint: {
                let ctx = getContext("2d");
                ctx.reset();
                ctx.scale(u, u);
                ctx.translate(7, 4.5);
                ctx.fillStyle = Qt.darker(ribbon, 1.25);
                ctx.beginPath();
                ctx.moveTo(-0.6, 0.5); ctx.lineTo(-3.2, 6.5); ctx.lineTo(-1.6, 5.8); ctx.lineTo(-0.6, 7.2); ctx.lineTo(0, 1);
                ctx.moveTo(0.6, 0.5); ctx.lineTo(3.2, 6.5); ctx.lineTo(1.6, 5.8); ctx.lineTo(0.6, 7.2); ctx.lineTo(0, 1);
                ctx.fill();
                ctx.fillStyle = ribbon;
                ctx.beginPath();
                ctx.moveTo(0, 0); ctx.bezierCurveTo(-2, -3.6, -6, -2.6, -5, 0.4); ctx.bezierCurveTo(-4.4, 2.4, -1.6, 1.4, 0, 0);
                ctx.moveTo(0, 0); ctx.bezierCurveTo(2, -3.6, 6, -2.6, 5, 0.4); ctx.bezierCurveTo(4.4, 2.4, 1.6, 1.4, 0, 0);
                ctx.fill();
                ctx.strokeStyle = Qt.darker(ribbon, 1.6);
                ctx.lineWidth = 0.5;
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(0, 0, 1.3, 0, Math.PI * 2);
                ctx.fillStyle = Qt.lighter(ribbon, 1.15);
                ctx.fill();
            }
        }
    }

    Loader {
        anchors.fill: parent
        Component.onCompleted: setSource(Qt.resolvedUrl("ChristmasOver.qml"), { card: cardView })
    }
}
