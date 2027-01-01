import QtQuick
import QtQuick.Layouts
import "../../"

Item {
    id: root

    property bool shown: true
    property alias spacing: column.spacing
    default property alias content: column.data

    property real progress: shown ? 1 : 0
    Behavior on progress {
        NumberAnimation { duration: 380; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] }
    }

    Layout.fillWidth: true
    implicitHeight: column.implicitHeight * progress
    visible: progress > 0
    opacity: Math.min(1, progress * 1.5)
    clip: progress < 1

    ColumnLayout {
        id: column
        width: parent.width
        spacing: Scaler.s(6)
    }
}
