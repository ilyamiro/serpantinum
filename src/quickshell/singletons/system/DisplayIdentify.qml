pragma Singleton
import QtQuick

QtObject {
    id: root

    property bool active: false
    property var numbers: ({})
    property int duration: 4000

    function show(numberMap, ms) {
        root.numbers = numberMap || ({});
        root.duration = (ms && ms > 0) ? ms : 4000;
        root.active = true;
        hideTimer.restart();
    }

    function hide() {
        hideTimer.stop();
        root.active = false;
    }

    function numberFor(name) {
        return root.numbers[name] || 0;
    }

    property Timer hideTimer: Timer {
        interval: root.duration
        repeat: false
        onTriggered: root.active = false
    }
}
