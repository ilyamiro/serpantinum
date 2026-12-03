import QtQuick
import "../../../"
import "../../../reusables"

Item {
    id: bulb
    property real u: 1
    property color bulbColor: "red"
    property int period: 1200
    property bool running: false
    width: 5 * u
    height: 8 * u

    FestiveTimeline {
        id: glowTimeline
        running: bulb.running
    }

    ShaderEffect {
        readonly property real pad: 11 * bulb.u
        x: -pad
        y: -pad
        width: bulb.width + pad * 2
        height: bulb.height + pad * 2

        property vector2d itemSize: Qt.vector2d(width, height)
        property vector2d origin: Qt.vector2d(pad, pad)
        property real time: glowTimeline.elapsed
        property real u: 0
        property real ub: bulb.u
        property real leftInset: bulb.width / 2
        property real span: 0
        property real swags: 1
        property real hookY: 0
        property real sag: 0
        property real xScale: 1
        property real count: 1
        property real useFixed: 1
        property real fixedTilt: 0
        property real fixedPeriod: Math.max(1, bulb.period) / 1000
        property color c0: bulb.bulbColor
        property color c1: c0
        property color c2: c0
        property color c3: c0
        property color d0: Qt.lighter(bulb.bulbColor, 0.7)
        property color d1: d0
        property color d2: d0
        property color d3: d0
        property color l0: Qt.lighter(bulb.bulbColor, 1.2)
        property color l1: l0
        property color l2: l0
        property color l3: l0

        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/festive_bulbs.frag.qsb"
    }
}
