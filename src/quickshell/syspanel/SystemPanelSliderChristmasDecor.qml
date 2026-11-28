import QtQuick
import "../"
import "../bar/faces/christmas"

Item {
    id: decor
    required property var panel
    required property var slider
    property color stripeColor: Festive.red
    property color creamColor: Festive.cream
    property bool muted: false

    anchors.fill: parent
    enabled: false

    readonly property bool running: panel.visible && visible
    readonly property real fillRatio: {
        if (!slider || width <= 0 || slider.animPosition <= 0.001) return 0;
        let hs = slider.handleSize;
        if (slider.isDragging) {
            let center = slider.animPosition * (width - hs) + hs * 0.5;
            let stopX = center - hs * 0.74;
            return Math.max(0, Math.min(1, stopX / width));
        }
        return Math.max(0, Math.min(1, (slider.animPosition * (width - hs) + hs) / width));
    }

    FestivePillCandy {
        anchors.fill: parent
        visible: decor.fillRatio > 0.001
        radius: decor.slider ? decor.slider.cornerRadius : 6
        u: decor.panel.s(1)
        fillRatio: decor.fillRatio
        marching: decor.running && !decor.muted && decor.slider && decor.slider.isDragging
        colorA: decor.muted ? ThemeBackend.surface2 : decor.stripeColor
        colorB: decor.muted ? Festive.snowShade : decor.creamColor
        opacity: decor.muted ? 0.28 : (ThemeBackend.glassActive ? 0.36 : 0.86)
    }
}
