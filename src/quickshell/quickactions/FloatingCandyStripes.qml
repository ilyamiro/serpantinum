import QtQuick
import "../"
import "../reusables"

FestiveCandyFrame {
    id: candy
    property real cornerRadius: height / 2
    property color baseColor: Festive.cream
    property real stripeScale: 2.0
    enabled: false

    radius: cornerRadius
    step: Math.max(4, height * stripeScale)
    creamColor: baseColor
}
