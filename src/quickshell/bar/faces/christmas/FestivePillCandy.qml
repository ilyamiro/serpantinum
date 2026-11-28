import QtQuick
import "../../../"

ShaderEffect {
    id: candy

    property real u: 1
    property real radius: 8
    property real fillRatio: 0
    property bool vertical: false
    property bool marching: false
    property color colorA: Festive.red
    property color colorB: Qt.darker(Festive.cream, 1.12)
    readonly property real period: u * 6.5

    property vector2d itemSize: Qt.vector2d(width, height)
    property real unit: u
    property real verticalFlag: vertical ? 1 : 0
    property real phase: 0

    NumberAnimation on phase {
        running: candy.marching && candy.visible
        from: 0
        to: candy.period
        duration: 1000
        loops: Animation.Infinite
    }

    fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/widgets/candy_stripes.frag.qsb"
}
