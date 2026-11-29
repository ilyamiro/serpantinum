pragma Singleton
import QtQuick
import "../../"

RefCountedService {
    id: root

    property real time: 0
    property real tickRate: 30
    property real lastTick: 0

    Timer {
        interval: Math.round(1000 / root.tickRate)
        repeat: true
        running: root.active && Festive.decorations
        onRunningChanged: if (running) root.lastTick = Date.now()
        onTriggered: {
            let now = Date.now();
            root.time += Math.min(0.25, Math.max(0, (now - root.lastTick) / 1000));
            root.lastTick = now;
        }
    }
}
