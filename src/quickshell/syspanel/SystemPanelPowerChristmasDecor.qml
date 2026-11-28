import QtQuick
import "../"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var panel
    required property real cornerRadius
    required property bool hovered
    required property bool disabled
    required property bool danger
    required property real fillLevel
    required property bool glassActive

    anchors.fill: parent
    enabled: false

    readonly property bool running: panel.visible && visible
    readonly property real u: panel.s(1)

    FestivePillCandy {
        anchors.fill: parent
        visible: decor.fillLevel > 0.001
        vertical: true
        radius: decor.cornerRadius
        u: decor.u
        fillRatio: decor.fillLevel
        marching: decor.running && decor.fillLevel > 0.001 && decor.fillLevel < 0.995
        colorA: decor.danger ? Festive.red : Festive.green
        colorB: Festive.cream
        opacity: decor.glassActive ? 0.34 : 0.42
    }

    Canvas {
        id: hoverRing
        anchors.fill: parent
        opacity: (!decor.disabled && (decor.hovered || decor.fillLevel > 0.001)) ? 0.85 : 0.0
        visible: opacity > 0.01
        Behavior on opacity { enabled: decor.panel.visible; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        property color stripe: decor.danger ? Festive.red : Festive.green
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
}
