import QtQuick
import "../../"

ShaderEffect {
    id: ring
    property bool circle: false
    property real cornerRadius: 0
    property real lineWidth: 1
    property real dashLength: 4
    property color stripeColor: Festive.red
    property color creamColor: Festive.cream

    readonly property real circleRadius: Math.max(0, Math.min(width, height) / 2 - lineWidth / 2)
    readonly property vector2d itemSize: Qt.vector2d(width, height)
    readonly property vector4d pathRect: circle
        ? Qt.vector4d(width / 2 - circleRadius, height / 2 - circleRadius, circleRadius * 2, circleRadius * 2)
        : Qt.vector4d(lineWidth / 2, lineWidth / 2, width - lineWidth, height - lineWidth)
    readonly property real pathRadius: circle ? circleRadius : Math.max(0, cornerRadius - lineWidth / 2)
    readonly property real dash: dashLength * lineWidth
    readonly property real startOffset: circle ? Math.PI * circleRadius : 0

    fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/candy_ring.frag.qsb"
}
