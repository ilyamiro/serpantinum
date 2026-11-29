pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Particles
import "../"
import "../bar/faces/christmas"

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

    ParticleSystem {
        id: snowSystem
        anchors.fill: parent
        running: decor.running && decor.width > 20 * decor.u && decor.height > 20 * decor.u
    }

    ImageParticle {
        system: snowSystem
        anchors.fill: parent
        source: "qrc:///particleresources/fuzzydot.png"
        color: Festive.snow
        alpha: 0.28
        entryEffect: ImageParticle.Fade
    }

    Emitter {
        system: snowSystem
        anchors.fill: parent
        anchors.margins: Math.min(10 * decor.u, Math.min(decor.width, decor.height) * 0.2)
        enabled: decor.running && decor.width > 24 * decor.u && decor.height > 24 * decor.u
        emitRate: Math.max(1.2, decor.width * decor.height / (280 * decor.u * 280 * decor.u))
        lifeSpan: 4800
        lifeSpanVariation: 1200
        size: 3.0 * decor.u
        sizeVariation: 1.1 * decor.u
        velocity: AngleDirection {
            angle: 90
            angleVariation: 16
            magnitude: 12 * decor.u
            magnitudeVariation: 4 * decor.u
        }
    }

    Wander {
        system: snowSystem
        anchors.fill: parent
        xVariance: 12 * decor.u
        pace: 18 * decor.u
    }

    Item {
        anchors.fill: parent
        clip: true
        opacity: decor.wideFactor
        visible: opacity > 0.01

        Repeater {
            model: [
                { lane: 0.16, size: 9.0, dur: 15200, rot: 1, phase: 0.18 },
                { lane: 0.54, size: 8.2, dur: 17000, rot: -1, phase: 0.61 },
                { lane: 0.86, size: 9.6, dur: 14400, rot: 1, phase: 0.37 }
            ]
            delegate: Item {
                id: flakeHost
                required property var modelData
                required property int index
                property real fallRaw: modelData.phase
                readonly property real fall: fallRaw % 1
                width: modelData.size * decor.u
                height: width
                x: decor.width * modelData.lane + Math.sin(fall * Math.PI * 3 + index * 1.6) * 10 * decor.u - width / 2
                y: -height + (decor.height + height * 2) * fall
                opacity: 0.16

                NumberAnimation on fallRaw {
                    running: decor.running && decor.wideFactor > 0.01
                    from: flakeHost.modelData.phase
                    to: flakeHost.modelData.phase + 1
                    duration: flakeHost.modelData.dur
                    loops: Animation.Infinite
                }

                FestiveSnowflake {
                    anchors.fill: parent
                    size: parent.width
                    rotation: flakeHost.fall * 240 * flakeHost.modelData.rot
                }
            }
        }
    }
}
