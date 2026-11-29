import QtQuick
import "../../"

ShaderEffect {
    property color tint: Festive.gold
    property real peakAlpha: 0.34
    property real midAlpha: 0.15
    property real midStop: 0.45

    fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/festive_glow.frag.qsb"
}
