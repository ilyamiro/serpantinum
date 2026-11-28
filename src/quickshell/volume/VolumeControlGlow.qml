import QtQuick
import "../"

Item {
    id: glowRoot
    property real targetWidth: parent ? parent.width : 0
    property real targetHeight: parent ? parent.height : 0
    property real padX: 28
    property real padY: 22
    property color tintColor: Festive.green
    property bool active: true
    property bool running: false
    property real activeOpacityMin: 0.55
    property real activeOpacityMax: 1.0
    property real inactiveOpacity: 0.6
    property real peakAlpha: 0.36
    property real midAlpha: 0.16

    anchors.centerIn: parent
    width: targetWidth + padX
    height: targetHeight + padY
    enabled: false

    property real pulse: 1.0
    SequentialAnimation on pulse {
        running: glowRoot.running && glowRoot.active && glowRoot.visible
        loops: Animation.Infinite
        NumberAnimation { to: 0.55; duration: 1600; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.0; duration: 1600; easing.type: Easing.InOutSine }
    }

    Canvas {
        id: glowCanvas
        anchors.fill: parent
        opacity: glowRoot.active
            ? glowRoot.activeOpacityMin + (glowRoot.activeOpacityMax - glowRoot.activeOpacityMin) * glowRoot.pulse
            : glowRoot.inactiveOpacity
        property color tint: glowRoot.tintColor
        property real pAlpha: glowRoot.peakAlpha
        property real mAlpha: glowRoot.midAlpha
        onTintChanged: requestPaint()
        onPAlphaChanged: requestPaint()
        onMAlphaChanged: requestPaint()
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
            g.addColorStop(0, Qt.rgba(tint.r, tint.g, tint.b, pAlpha));
            g.addColorStop(0.45, Qt.rgba(tint.r, tint.g, tint.b, mAlpha));
            g.addColorStop(1, Qt.rgba(tint.r, tint.g, tint.b, 0));
            ctx.fillStyle = g;
            ctx.beginPath();
            ctx.arc(0, 0, h / 2, 0, Math.PI * 2);
            ctx.fill();
            ctx.restore();
        }
    }
}
