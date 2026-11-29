pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../bar/faces/christmas"

Item {
    id: decor
    property real u: 1
    property real cornerRadius: 10
    property bool running: false
    property int seed: 6143
    anchors.fill: parent
    enabled: false
    clip: true

    readonly property var sparkles: {
        let r = Festive.rng(seed + 17);
        let out = [];
        for (let i = 0; i < 4; i++) {
            out.push({
                fx: 0.12 + r() * 0.76,
                fy: 0.18 + r() * 0.55,
                size: 5 + r() * 3.5,
                period: 1100 + Math.floor(r() * 1400)
            });
        }
        return out;
    }

    Canvas {
        id: etchedFlakes
        anchors.fill: parent
        property color ink: ThemeBackend.text
        property color snow: Festive.snow
        property real rad: decor.cornerRadius
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onInkChanged: requestPaint()
        onSnowChanged: requestPaint()
        onRadChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let u = decor.u;
            let r = Math.min(rad, w / 2, h / 2);

            ctx.save();
            ctx.beginPath();
            ctx.roundedRect(0, 0, w, h, r, r);
            ctx.clip();

            let topFrost = ctx.createLinearGradient(0, 0, 0, 14 * u);
            topFrost.addColorStop(0, Qt.rgba(snow.r, snow.g, snow.b, 0.1));
            topFrost.addColorStop(1, Qt.rgba(snow.r, snow.g, snow.b, 0));
            ctx.fillStyle = topFrost;
            ctx.fillRect(0, 0, w, 14 * u);

            let rnd = Festive.rng(decor.seed);
            let step = 46 * u;
            ctx.strokeStyle = Qt.rgba(ink.r, ink.g, ink.b, 0.055);
            ctx.lineWidth = Math.max(0.75, 0.75 * u);
            ctx.lineCap = "round";
            for (let gy = step * 0.5; gy < h; gy += step) {
                for (let gx = step * 0.5; gx < w; gx += step) {
                    let cx = gx + (rnd() - 0.5) * step * 0.55;
                    let cy = gy + (rnd() - 0.5) * step * 0.55;
                    let len = (3.0 + rnd() * 3.2) * u;
                    let rot = rnd() * Math.PI;
                    ctx.beginPath();
                    for (let a = 0; a < 6; a++) {
                        let ang = rot + a * Math.PI / 3;
                        ctx.moveTo(cx, cy);
                        ctx.lineTo(cx + Math.cos(ang) * len, cy + Math.sin(ang) * len);
                        let bx = cx + Math.cos(ang) * len * 0.6;
                        let by = cy + Math.sin(ang) * len * 0.6;
                        ctx.moveTo(bx, by);
                        ctx.lineTo(bx + Math.cos(ang + 0.7) * len * 0.34, by + Math.sin(ang + 0.7) * len * 0.34);
                        ctx.moveTo(bx, by);
                        ctx.lineTo(bx + Math.cos(ang - 0.7) * len * 0.34, by + Math.sin(ang - 0.7) * len * 0.34);
                    }
                    ctx.stroke();
                }
            }
            ctx.restore();
        }
    }

    Repeater {
        model: decor.sparkles
        delegate: Item {
            id: sp
            required property var modelData
            x: decor.width * modelData.fx - width / 2
            y: decor.height * modelData.fy - height / 2
            width: modelData.size * decor.u
            height: width
            property real tw: 0.25
            SequentialAnimation on tw {
                running: decor.running && decor.visible
                loops: Animation.Infinite
                NumberAnimation { to: 1.0; duration: sp.modelData.period; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.25; duration: sp.modelData.period; easing.type: Easing.InOutSine }
                PauseAnimation { duration: sp.modelData.period }
            }
            opacity: 0.42 * tw
            scale: 0.6 + 0.4 * tw
            rotation: 45 * tw
            Rectangle { anchors.centerIn: parent; width: parent.width; height: Math.max(1, parent.width * 0.14); radius: height / 2; color: Festive.gold }
            Rectangle { anchors.centerIn: parent; width: Math.max(1, parent.width * 0.14); height: parent.width; radius: width / 2; color: Festive.gold }
            Rectangle { anchors.centerIn: parent; width: parent.width * 0.32; height: width; radius: width / 2; color: Festive.cream }
        }
    }

    FestiveHolly {
        u: 0.56 * decor.u
        mirrored: I18n.rtl
        leafColor: Festive.green
        berryColor: Festive.red
        x: I18n.rtl ? decor.width - width - 4 * decor.u : 4 * decor.u
        y: 3 * decor.u
        opacity: 0.85
    }
}
