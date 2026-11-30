import QtQuick
import "../"
import "../reusables"

Item {
    id: decor
    required property var host
    anchors.fill: parent
    enabled: false
    clip: true

    readonly property bool running: host.christmasRunning && visible
    readonly property real u: host.s(1)
    readonly property real rTL: host.christmasCornerTL
    readonly property real rTR: host.christmasCornerTR
    readonly property real rBL: host.christmasCornerBL
    readonly property real rBR: host.christmasCornerBR
    readonly property real wideFactor: Math.max(0, Math.min(1, (width - 60 * u) / (80 * u)))

    Rectangle {
        anchors.fill: parent
        radius: decor.host.containerRadius
        topLeftRadius: decor.rTL
        topRightRadius: decor.rTR
        bottomLeftRadius: decor.rBL
        bottomRightRadius: decor.rBR
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Festive.blue.r, Festive.blue.g, Festive.blue.b, 0.06) }
            GradientStop { position: 0.55; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.06) }
            GradientStop { position: 1.0; color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.04) }
        }
    }

    FestiveTimeline {
        id: snowTimeline
        running: decor.running && decor.width > 20 * decor.u && decor.height > 20 * decor.u
    }

    ShaderEffect {
        anchors.fill: parent
        visible: snowTimeline.running

        property vector2d itemSize: Qt.vector2d(width, height)
        property real time: snowTimeline.elapsed
        property real u: decor.u
        property real count: (decor.width > 24 * decor.u && decor.height > 24 * decor.u)
            ? Math.min(64, Math.round(Math.max(1.2, decor.width * decor.height / (280 * decor.u * 280 * decor.u)) * 4.8))
            : 0
        property real emitMargin: Math.min(10 * decor.u, Math.min(decor.width, decor.height) * 0.2)
        property real flakeAlpha: decor.wideFactor > 0.01 ? 0.16 * decor.wideFactor : 0
        property color snowColor: Festive.snow

        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/festive_snow.frag.qsb"
    }
}
