import QtQuick
import "../"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var window
    required property real pwrMorph
    required property bool hovered

    anchors.fill: parent
    enabled: false

    readonly property bool running: window.visible && visible
    readonly property real u: window.s(1)
    readonly property real offAmount: Math.max(0, 1.0 - pwrMorph * 1.6)
    readonly property real cornerAmount: Math.max(0, (pwrMorph - 0.55) / 0.45)

    Canvas {
        id: candyRing
        anchors.fill: parent
        opacity: decor.hovered ? 0.95 : (0.55 + 0.25 * decor.pwrMorph)
        Behavior on opacity { enabled: decor.window.visible; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        property color stripe: Festive.red
        property color cream: Festive.cream
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onStripeChanged: requestPaint()
        onCreamChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            let u = decor.u;
            let lw = Math.max(1.2, (2.2 - 0.8 * decor.pwrMorph) * u);
            let r = Math.min(w, h) / 2 - lw / 2;
            if (r <= 1) return;
            let cx = w / 2, cy = h / 2;
            ctx.lineWidth = lw;
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2);
            ctx.strokeStyle = cream;
            ctx.stroke();

            let dash = Math.max(2.5, (5.5 - 2.3 * decor.pwrMorph) * u);
            ctx.setLineDash([dash, dash]);
            ctx.beginPath();
            ctx.arc(cx, cy, r, 0, Math.PI * 2);
            ctx.strokeStyle = stripe;
            ctx.stroke();
        }
    }

    Item {
        id: hatWrap
        anchors.fill: parent
        opacity: decor.offAmount
        visible: opacity > 0.01
        transform: Scale {
            origin.x: hatWrap.width / 2
            xScale: I18n.rtl ? -1 : 1
        }

        SantaHat {
            readonly property real rad: decor.width / 2
            u: decor.u * 1.62 * (decor.width > 0 ? decor.width / (140 * decor.u) : 1)
            swaying: decor.running && hatWrap.visible
            baseRotation: 22
            x: decor.width / 2 + rad * 0.34 - width * 0.48
            y: decor.height / 2 - rad * 0.92 - height * 0.68
        }
    }

    FestiveHolly {
        opacity: decor.cornerAmount
        visible: opacity > 0.01
        u: 0.5 * decor.u
        mirrored: false
        leafColor: Festive.green
        berryColor: Festive.red
        x: -width * 0.25
        y: -height * 0.25
    }
}
