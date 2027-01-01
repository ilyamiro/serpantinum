import QtQuick

QtObject {
    id: root

    property real target: 0
    property real reach: 42
    property bool animated: true
    property bool ready: false
    property real head: 0
    property real tail: 0
    readonly property real start: Math.min(head, tail)
    readonly property real stretch: Math.abs(head - tail)

    readonly property NumberAnimation headMotion: NumberAnimation {
        target: root
        property: "head"
        easing.type: Easing.BezierSpline
    }
    readonly property NumberAnimation tailMotion: NumberAnimation {
        target: root
        property: "tail"
        easing.type: Easing.BezierSpline
    }

    function run(motion, duration, curve) {
        motion.stop();
        motion.to = target;
        motion.duration = duration;
        motion.easing.bezierCurve = curve;
        motion.start();
    }

    function move() {
        if (!ready || !animated) {
            headMotion.stop();
            tailMotion.stop();
            head = target;
            tail = target;
            return;
        }
        let near = Math.min(1, reach / Math.max(1, Math.abs(target - head), Math.abs(target - tail)));
        run(headMotion, 380 - 80 * near, [0.42, 1 + 0.67 * near, 0.21, 1 - 0.1 * near, 1, 1]);
        run(tailMotion, 400 + 160 * near, [0.42 - 0.04 * near, 1 + 0.21 * near, 0.21 + 0.01 * near, 1, 1, 1]);
    }

    onTargetChanged: move()
    Component.onCompleted: {
        move();
        ready = true;
    }
}
