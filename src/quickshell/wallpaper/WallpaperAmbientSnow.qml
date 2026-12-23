pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Particles
import "../"
import "../bar/faces/christmas"

Item {
    id: snowRoot
    required property var host
    anchors.fill: parent
    enabled: false
    clip: true

    readonly property bool running: host.christmasRunning && visible
    readonly property real u: host.s(1)

    ParticleSystem {
        id: snowSystem
        anchors.fill: parent
        running: snowRoot.running
    }

    ImageParticle {
        system: snowSystem
        anchors.fill: parent
        source: "qrc:///particleresources/fuzzydot.png"
        color: Festive.snow
        alpha: 0.34
        entryEffect: ImageParticle.Fade
    }

    Emitter {
        system: snowSystem
        anchors.fill: parent
        anchors.margins: 12 * snowRoot.u
        enabled: snowRoot.running
        emitRate: Math.max(3, Math.min(14, snowRoot.width * snowRoot.height / (320 * snowRoot.u * 320 * snowRoot.u)))
        lifeSpan: 5600
        lifeSpanVariation: 1400
        size: 4.0 * snowRoot.u
        sizeVariation: 1.8 * snowRoot.u
        velocity: AngleDirection {
            angle: 90
            angleVariation: 18
            magnitude: 14 * snowRoot.u
            magnitudeVariation: 5 * snowRoot.u
        }
    }

    Wander {
        system: snowSystem
        anchors.fill: parent
        xVariance: 16 * snowRoot.u
        pace: 20 * snowRoot.u
    }

    Repeater {
        model: [
            { lane: 0.08, size: 11.5, dur: 15200, rot: 1, phase: 0.12 },
            { lane: 0.27, size: 9.5, dur: 17400, rot: -1, phase: 0.56 },
            { lane: 0.50, size: 10.5, dur: 16200, rot: 1, phase: 0.31 },
            { lane: 0.73, size: 9.0, dur: 18100, rot: -1, phase: 0.78 },
            { lane: 0.91, size: 11.0, dur: 14800, rot: 1, phase: 0.44 }
        ]
        delegate: Item {
            id: flakeHost
            required property var modelData
            required property int index
            property real fallRaw: modelData.phase
            readonly property real fall: fallRaw % 1
            width: modelData.size * snowRoot.u
            height: width
            x: snowRoot.width * modelData.lane + Math.sin(fall * Math.PI * 3 + index * 1.4) * 14 * snowRoot.u - width / 2
            y: -height + (snowRoot.height + height * 2) * fall
            opacity: 0.24

            NumberAnimation on fallRaw {
                running: snowRoot.running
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
