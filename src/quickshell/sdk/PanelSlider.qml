import QtQuick
import "../"

Addition {
    property string icon: ""
    property real value: 0
    property real from: 0
    property real to: 100
    property real stepSize: 1
    property bool muted: false
    property color color: ThemeBackend.mauve
    property var format: value => String(Math.round(value))

    signal moved(real value)
    signal released()
    signal iconClicked()
}
