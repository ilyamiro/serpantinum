import QtQuick

QtObject {
    id: root

    property real target: 0
    property bool animated: true
    property real head: target
    property real tail: target
    readonly property real start: Math.min(head, tail)
    readonly property real stretch: Math.abs(head - tail)

    Behavior on head {
        enabled: root.animated
        NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.42, 1.67, 0.21, 0.9, 1, 1] }
    }
    Behavior on tail {
        enabled: root.animated
        NumberAnimation { duration: 560; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.38, 1.21, 0.22, 1, 1, 1] }
    }
}
