pragma ComponentBehavior: Bound
import QtQuick
import "../"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var panel
    required property string actionId
    required property bool isActive
    required property bool isHovered
    required property real cornerRadius
    property color bulbColor: Festive.gold
    property int seed: 1
    property bool showHat: false
    property bool showHolly: false

    anchors.fill: parent
    enabled: false

    readonly property bool running: panel.visible && visible
    readonly property real u: panel.s(1)
    readonly property real corner: Math.min(cornerRadius, width / 2, height / 2)
    readonly property real capH: 2.8 * u
    readonly property real bulbU: 0.7 * u
    readonly property bool mirrored: I18n.rtl
    readonly property real bulbX: mirrored ? corner * 0.55 + u : width - corner * 0.55 - u - 5 * bulbU
    readonly property bool brewing: actionId === "caffeine" && isActive

    Canvas {
        id: ring
        anchors.fill: parent
        opacity: decor.isHovered ? 0.92 : (decor.isActive ? 0.72 : 0.0)
        visible: opacity > 0.01
        Behavior on opacity { enabled: decor.panel.visible; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        property color stripe: Festive.red
        property color cream: Festive.cream
        property real rad: decor.cornerRadius
        onStripeChanged: requestPaint()
        onCreamChanged: requestPaint()
        onRadChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            if (width <= 0 || height <= 0) return;
            let lw = Math.max(1.1, 1.3 * decor.u);
            let r = Math.max(0, rad - lw / 2);
            let x = lw / 2, y = lw / 2, w = width - lw, h = height - lw;
            ctx.lineWidth = lw;
            ctx.beginPath();
            ctx.roundedRect(x, y, w, h, r, r);
            ctx.strokeStyle = cream;
            ctx.stroke();
            let d = Math.max(2.4, 3.2 * decor.u);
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
        y: 0
        width: decor.width
        height: decor.capH + 4.5 * decor.u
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
            let u = decor.u, capH = decor.capH, r = rad;
            function edge(x) {
                if (x < r) return r - Math.sqrt(Math.max(0, r * r - (r - x) * (r - x)));
                if (x > w - r) return r - Math.sqrt(Math.max(0, r * r - (x - (w - r)) * (x - (w - r))));
                return 0;
            }
            let rnd = Festive.rng(decor.seed * 17 + 9);
            let ph = rnd() * 3;
            let lump = 4.2 * u;
            function bottom(x) {
                return edge(x) + capH * (0.52 + 0.48 * Math.abs(Math.sin(Math.PI * (x + ph * u) / lump)));
            }
            let x0 = r * 0.35, x1 = w - r * 0.35;
            if (x1 <= x0) return;
            ctx.beginPath();
            ctx.moveTo(x0, edge(x0));
            for (let x = x0; x <= x1; x += 1) ctx.lineTo(x, edge(x));
            ctx.lineTo(x1, edge(x1));
            ctx.lineTo(x1, bottom(x1));
            for (let x = x1; x >= x0; x -= 1) ctx.lineTo(x, bottom(x));
            ctx.closePath();
            let g = ctx.createLinearGradient(0, 0, 0, capH * 1.4);
            g.addColorStop(0, snow);
            g.addColorStop(1, shade);
            ctx.fillStyle = g;
            ctx.fill();

            let n = Math.max(1, Math.min(3, Math.round(w / (24 * u))));
            let span = (x1 - x0) - 8 * u;
            let bulbCx = decor.bulbX + 2.5 * decor.bulbU;
            for (let i = 0; i < n; i++) {
                let xc = x0 + 4 * u + span * ((i + 0.25 + rnd() * 0.5) / n);
                if (Math.abs(xc - bulbCx) < 3.6 * u) continue;
                let len = (1.8 + rnd() * 1.8) * u;
                let hw = (0.75 + rnd() * 0.4) * u;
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

    FestiveBulb {
        x: decor.bulbX
        y: 2.2 * decor.u
        u: decor.bulbU
        bulbColor: decor.bulbColor
        period: 1050 + (decor.seed * 197) % 800
        running: decor.running
    }

    Repeater {
        model: decor.brewing ? 2 : 0
        delegate: Rectangle {
            id: wisp
            required property int index
            property real t: 0
            readonly property real p: (t + index * 0.5) % 1
            width: 3.0 * decor.u
            height: 7.5 * decor.u
            radius: width / 2
            color: Festive.cream
            x: decor.width * (index === 0 ? 0.41 : 0.56) - width / 2 + Math.sin(p * Math.PI * 2) * 2.2 * decor.u
            y: decor.height * 0.36 - height * 0.4 - p * 14 * decor.u
            opacity: (decor.isHovered ? 0.55 : 0.92) * Math.min(1, 1.25 * Math.sin(p * Math.PI))

            NumberAnimation on t {
                running: decor.running && decor.brewing
                from: 0
                to: 1
                duration: 1600
                loops: Animation.Infinite
            }
        }
    }

    Item {
        id: hatWrap
        anchors.fill: parent
        visible: decor.showHat
        transform: Scale {
            origin.x: hatWrap.width / 2
            xScale: decor.mirrored ? -1 : 1
        }

        SantaHat {
            u: 0.56 * decor.u
            swaying: decor.running && hatWrap.visible
            baseRotation: -16
            x: -width * 0.08 + decor.corner * 0.12
            y: -height * 0.48
        }
    }

    FestiveHolly {
        visible: decor.showHolly
        u: 0.56 * decor.u
        mirrored: !decor.mirrored
        leafColor: Festive.green
        berryColor: Festive.red
        x: decor.mirrored ? decor.corner * 0.2 : decor.width - width - decor.corner * 0.2
        y: decor.height - height - 0.5 * decor.u
    }
}
