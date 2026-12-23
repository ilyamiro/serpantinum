import QtQuick
import "../../"
import "../"

QtObject {
    id: timeline

    property bool running: false
    property bool hold: false
    property real origin: 0
    property real held: 0
    readonly property real elapsed: running ? held + Math.max(0, FestiveClock.time - origin) : (hold ? held : 0)

    onRunningChanged: {
        if (running) origin = FestiveClock.time;
        else if (hold) held += Math.max(0, FestiveClock.time - origin);
    }
    Component.onCompleted: if (running) origin = FestiveClock.time

    property SubscriptionGate gate: SubscriptionGate {
        target: FestiveClock
        wanted: timeline.running
    }
}
