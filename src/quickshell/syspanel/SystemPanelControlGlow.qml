import QtQuick
import "../"

Item {
    id: glowRoot
    required property var panel
    property color tint: Festive.green
    property bool active: true
    property real u: 1
    property real spreadX: 34
    property real spreadY: 22

    anchors.centerIn: parent
    width: (parent ? parent.width : 0) + spreadX * u
    height: (parent ? parent.height : 0) + spreadY * u
    enabled: false

    readonly property bool running: panel.visible && visible

    property real pulse: 1
    SequentialAnimation on pulse {
        running: glowRoot.active && glowRoot.running
        loops: Animation.Infinite
        NumberAnimation { to: 0.55; duration: 1600; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: 1600; easing.type: Easing.InOutSine }
    }

    Canvas {
        id: glowCanvas
        anchors.fill: parent
        opacity: glowRoot.active ? (0.52 + 0.48 * glowRoot.pulse) : 0.52
        property color tint: glowRoot.tint
        onTintChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            let ctx = getContext("2d");
            ctx.reset();
            let w = width, h = height;
            if (w <= 0 || h <= 0) return;
            ctx.save();
            ctx.translate(w / 2, h / 2);
            ctx.scale(w / h, 1);
            let g = ctx.createRadialGradient(0, 0, 0, 0, 0, h / 2);
            g.addColorStop(0, Qt.rgba(tint.r, tint.g, tint.b, 0.42));
            g.addColorStop(0.45, Qt.rgba(tint.r, tint.g, tint.b, 0.2));
            g.addColorStop(1, Qt.rgba(tint.r, tint.g, tint.b, 0));
            ctx.fillStyle = g;
            ctx.beginPath();
            ctx.arc(0, 0, h / 2, 0, Math.PI * 2);
            ctx.fill();
            ctx.restore();
        }
    }
}
