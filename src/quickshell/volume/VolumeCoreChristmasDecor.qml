pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var popup
    required property bool muted
    required property bool hovered
    required property int volume
    property real cornerRadius: ThemeBackend.borderRadius

    anchors.fill: parent
    enabled: false

    readonly property bool running: popup.visible && visible
    readonly property real u: popup.s(1)
    readonly property real corner: Math.min(cornerRadius, width / 2, height / 2)

    Canvas {
        id: candyRing
        anchors.fill: parent
        opacity: decor.hovered ? 0.92 : (decor.muted ? 0.65 : 0.78)
        Behavior on opacity { enabled: decor.popup.visible; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        property color stripe: decor.muted ? Festive.red : Festive.green
        property color cream: Festive.cream
        property real rad: decor.cornerRadius
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onStripeChanged: requestPaint()
        onCreamChanged: requestPaint()
        onRadChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || height <= 0) return;
            let lw = Math.max(1.2, 1.6 * decor.u);
            let r = Math.max(0, rad - lw / 2);
            let x = lw / 2, y = lw / 2, w = width - lw, h = height - lw;
            ctx.lineWidth = lw;
            ctx.beginPath();
            ctx.roundedRect(x, y, w, h, r, r);
            ctx.strokeStyle = cream;
            ctx.stroke();
            let d = Math.max(3, 4.2 * decor.u);
            ctx.setLineDash([d, d]);
            ctx.beginPath();
            ctx.roundedRect(x, y, w, h, r, r);
            ctx.strokeStyle = stripe;
            ctx.stroke();
        }
    }

    Canvas {
        id: snowCap
        x: 0
        y: -0.8 * decor.u
        width: decor.width
        height: 9.5 * decor.u
        property color snow: Festive.snow
        property color shade: Festive.snowShade
        property real rad: decor.corner
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onSnowChanged: requestPaint()
        onShadeChanged: requestPaint()
        onRadChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width;
            if (w <= 0) return;
            let u = decor.u, capH = 3.4 * u, r = rad;
            function edge(x) {
                if (x < r) return r - Math.sqrt(Math.max(0, r * r - (r - x) * (r - x)));
                if (x > w - r) return r - Math.sqrt(Math.max(0, r * r - (x - (w - r)) * (x - (w - r))));
                return 0;
            }
            let rnd = Festive.rng(3301);
            let ph = rnd() * 3;
            let lump = 5.2 * u;
            function bottom(x) {
                return edge(x) + capH * (0.52 + 0.48 * Math.abs(Math.sin(Math.PI * (x + ph * u) / lump)));
            }
            let x0 = r * 0.32, x1 = w - r * 0.32;
            if (x1 <= x0) return;
            ctx.beginPath();
            ctx.moveTo(x0, edge(x0));
            for (let x = x0; x <= x1; x += 1) ctx.lineTo(x, edge(x));
            ctx.lineTo(x1, edge(x1));
            ctx.lineTo(x1, bottom(x1));
            for (let x = x1; x >= x0; x -= 1) ctx.lineTo(x, bottom(x));
            ctx.closePath();
            let g = ctx.createLinearGradient(0, 0, 0, capH * 1.5);
            g.addColorStop(0, snow);
            g.addColorStop(1, shade);
            ctx.fillStyle = g;
            ctx.fill();

            let icicles = [0.28, 0.56];
            for (let i = 0; i < icicles.length; i++) {
                let xc = x0 + (x1 - x0) * icicles[i];
                let len = (2.0 + rnd() * 2.0) * u;
                let hw = (0.85 + rnd() * 0.35) * u;
                let by = bottom(xc) - 0.5 * u;
                ctx.beginPath();
                ctx.moveTo(xc - hw, by);
                ctx.lineTo(xc + hw, by);
                ctx.lineTo(xc + hw * 0.1, by + len + 0.5 * u);
                ctx.closePath();
                let ig = ctx.createLinearGradient(0, by, 0, by + len);
                ig.addColorStop(0, shade);
                ig.addColorStop(1, Qt.rgba(snow.r, snow.g, snow.b, 0.25));
                ctx.fillStyle = ig;
                ctx.fill();
            }

            let strokeCol = Qt.darker(shade, 1.3);
            ctx.lineWidth = Math.max(0.55, 0.45 * u);
            ctx.strokeStyle = Qt.rgba(strokeCol.r, strokeCol.g, strokeCol.b, 0.48);
            ctx.beginPath();
            ctx.moveTo(x0, bottom(x0));
            for (let x = x0; x <= x1; x += 1) ctx.lineTo(x, bottom(x));
            ctx.stroke();
        }
    }

    Item {
        id: hatWrap
        anchors.fill: parent
        transform: Scale {
            origin.x: hatWrap.width / 2
            xScale: I18n.rtl ? -1 : 1
        }

        SantaHat {
            u: decor.u * 1.05
            swaying: decor.running && !decor.muted
            baseRotation: 22
            x: decor.width - width * 0.62
            y: -height * 0.42
        }
    }

    FestiveHolly {
        u: 0.58 * decor.u
        mirrored: I18n.rtl
        leafColor: Festive.green
        berryColor: Festive.red
        x: I18n.rtl ? decor.width - width + 4 * decor.u : -4 * decor.u
        y: decor.height - height + 3 * decor.u
    }

    Repeater {
        model: [
            { fx: 0.14, fy: 0.22, size: 6.5, delay: 1400 },
            { fx: 0.86, fy: 0.78, size: 5.5, delay: 2600 }
        ]
        delegate: Item {
            id: sparkle
            required property var modelData
            property real tw: 0
            width: modelData.size * decor.u
            height: width
            x: decor.width * (I18n.rtl ? 1.0 - modelData.fx : modelData.fx) - width / 2
            y: decor.height * modelData.fy - height / 2
            opacity: (!decor.muted && decor.volume > 0 && decor.running) ? tw * 0.85 : 0
            scale: 0.5 + 0.55 * tw
            rotation: tw * 45

            SequentialAnimation on tw {
                running: decor.running && !decor.muted && decor.volume > 0
                loops: Animation.Infinite
                PauseAnimation { duration: sparkle.modelData.delay }
                NumberAnimation { to: 1; duration: 420; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0; duration: 540; easing.type: Easing.InOutSine }
                PauseAnimation { duration: 1800 }
            }

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: Math.max(1, decor.u * 0.9)
                radius: height / 2
                color: Festive.gold
            }
            Rectangle {
                anchors.centerIn: parent
                width: Math.max(1, decor.u * 0.9)
                height: parent.height
                radius: width / 2
                color: Festive.gold
            }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.38
                height: width
                radius: width / 2
                color: Festive.snow
            }
        }
    }
}
