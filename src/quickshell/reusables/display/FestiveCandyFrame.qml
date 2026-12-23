import QtQuick
import "../../"

ShaderEffect {
    property real radius: 0
    property real borderWidth: 0
    property real step: 13
    property real phase: 0
    property real innerLineWidth: 1
    property real innerLineAlpha: 0
    property color stripeColor: Festive.red
    property color creamColor: Festive.cream

    readonly property vector2d itemSize: Qt.vector2d(width, height)

    fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/candy_frame.frag.qsb"
}
