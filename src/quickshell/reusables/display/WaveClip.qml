import QtQuick
import QtQuick.Effects
import "../"

Item {
    id: root

    default property alias content: holder.data
    property real radius: 0
    property real fillLevel: 0
    property real waveAmp: 0
    property real phase: 0
    property bool vertical: false

    readonly property bool active: root.visible && root.fillLevel > 0.001 && width > 0 && height > 0

    FluidWave {
        id: shape
        anchors.fill: parent
        visible: false
        layer.enabled: root.active
        radius: root.radius
        fillLevel: root.fillLevel
        waveAmp: root.waveAmp
        phase: root.phase
        vertical: root.vertical ? 1.0 : 0.0
        color1: "white"
        color2: "white"
    }

    Item {
        id: holder
        anchors.fill: parent
        visible: root.active
        layer.enabled: visible
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: shape
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
    }
}
