import QtQuick
import "../../"

ShaderEffect {
    property color tint: Festive.gold
    property real peakAlpha: 0.34
    property real midAlpha: 0.15
    property real midStop: 0.45
    property real pulseOn: 0
    property real pulseTime: 0
    property real pulsePeriod: 1
    property real pulseLow: 1
    property real pulseMin: 1
    property real pulseMax: 1

    fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/festive_glow.frag.qsb"
}
