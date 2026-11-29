pragma ComponentBehavior: Bound
import QtQuick
import "../../../"
import "../../../bar/faces/christmas"

Item {
    id: decorRoot
    anchors.fill: parent
    enabled: false

    property rect snakeRect: Qt.rect(0, 0, 0, 0)
    property real unit: 1
    property bool running: false

    readonly property real u: Math.max(0.45, unit)
    readonly property bool hasSnake: snakeRect.width > 1 && snakeRect.height > 1
    readonly property real pad: 12 * u

    readonly property var sparkles: [
        { fx: 0.14, fy: 0.22, size: 7.5, kind: 0, period: 1150, delay: 0 },
        { fx: 0.84, fy: 0.18, size: 6.5, kind: 1, period: 1450, delay: 340 },
        { fx: 0.52, fy: 0.48, size: 8.0, kind: 2, period: 1300, delay: 680 },
        { fx: 0.22, fy: 0.82, size: 6.8, kind: 0, period: 1550, delay: 920 },
        { fx: 0.80, fy: 0.78, size: 7.2, kind: 1, period: 1250, delay: 510 }
    ]

    Repeater {
        model: decorRoot.sparkles
        delegate: Item {
            id: spark
            required property var modelData
            required property int index
            visible: decorRoot.hasSnake
            width: Math.max(4, modelData.size * decorRoot.u)
            height: width

            readonly property real rawX: decorRoot.snakeRect.x - decorRoot.pad + (decorRoot.snakeRect.width + decorRoot.pad * 2) * modelData.fx - width / 2
            readonly property real rawY: decorRoot.snakeRect.y - decorRoot.pad + (decorRoot.snakeRect.height + decorRoot.pad * 2) * modelData.fy - height / 2
            x: Math.max(0, Math.min(Math.max(0, decorRoot.width - width), rawX))
            y: Math.max(0, Math.min(Math.max(0, decorRoot.height - height), rawY))

            property real tw: 0.28
            SequentialAnimation on tw {
                running: decorRoot.running && decorRoot.visible && decorRoot.hasSnake
                loops: Animation.Infinite
                PauseAnimation { duration: spark.modelData.delay }
                NumberAnimation { to: 1.0; duration: spark.modelData.period; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.24; duration: spark.modelData.period; easing.type: Easing.InOutSine }
                PauseAnimation { duration: Math.round(spark.modelData.period * 0.5) }
            }

            opacity: 0.72 * (decorRoot.running ? tw : 0.65)
            scale: 0.55 + 0.45 * tw
            rotation: 45 * tw

            readonly property color sparkColor: modelData.kind === 0
                ? Festive.gold
                : (modelData.kind === 1 ? Festive.red : Festive.snow)

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: Math.max(1, parent.width * 0.17)
                radius: height / 2
                color: spark.sparkColor
            }
            Rectangle {
                anchors.centerIn: parent
                width: Math.max(1, parent.width * 0.17)
                height: parent.height
                radius: width / 2
                color: spark.sparkColor
            }
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.34
                height: width
                radius: width / 2
                color: Festive.snow
            }
        }
    }

    Item {
        id: flakeOrbiter
        visible: decorRoot.hasSnake && Math.min(decorRoot.width, decorRoot.height) >= 48
        width: Math.max(6, 10.5 * decorRoot.u)
        height: width
        opacity: 0.56

        property real phase: 0
        NumberAnimation on phase {
            running: decorRoot.running && decorRoot.visible && flakeOrbiter.visible
            from: 0
            to: 1
            duration: 9500
            loops: Animation.Infinite
        }

        readonly property real cx: decorRoot.snakeRect.x + decorRoot.snakeRect.width / 2
        readonly property real cy: decorRoot.snakeRect.y + decorRoot.snakeRect.height / 2
        readonly property real rx: Math.min(decorRoot.snakeRect.width * 0.42 + 8 * decorRoot.u, decorRoot.width * 0.45)
        readonly property real ry: Math.min(decorRoot.snakeRect.height * 0.42 + 8 * decorRoot.u, decorRoot.height * 0.45)

        x: Math.max(0, Math.min(Math.max(0, decorRoot.width - width), cx + Math.cos(phase * Math.PI * 2) * rx - width / 2))
        y: Math.max(0, Math.min(Math.max(0, decorRoot.height - height), cy + Math.sin(phase * Math.PI * 2) * ry - height / 2))

        FestiveSnowflake {
            anchors.fill: parent
            size: parent.width
            rotation: flakeOrbiter.phase * 360
        }
    }
}
