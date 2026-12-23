import QtQuick
import QtQuick.Effects
import "../../"
import "../weather"

Item {
    id: tile

    property string kind: ""
    readonly property real fit: 0.95 / 0.72
    readonly property vector4d cookie: Qt.vector4d(10, 0.055, fit, fit)

    ShaderEffect {
        id: cookieMask
        anchors.fill: parent
        visible: false
        layer.enabled: true
        property vector2d itemSize: Qt.vector2d(width, height)
        property color accentColor: "white"
        property vector4d cfg1: tile.cookie
        property vector4d cfg2: tile.cookie
        property vector4d params: Qt.vector4d(0, 0, 0, 0)
        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/loader_blob.frag.qsb"
    }

    Item {
        anchors.fill: parent
        layer.enabled: true
        layer.smooth: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: cookieMask
        }

        WeatherIllustration {
            anchors.fill: parent
            kind: tile.kind
        }
    }
}
