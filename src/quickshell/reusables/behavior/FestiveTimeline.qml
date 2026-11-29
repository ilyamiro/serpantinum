import QtQuick
import "../../"
import "../"

QtObject {
    id: timeline

    property bool running: false
    property real origin: 0
    readonly property real elapsed: running ? Math.max(0, FestiveClock.time - origin) : 0

    onRunningChanged: if (running) origin = FestiveClock.time
    Component.onCompleted: if (running) origin = FestiveClock.time

    property SubscriptionGate gate: SubscriptionGate {
        target: FestiveClock
        wanted: timeline.running
    }
}
