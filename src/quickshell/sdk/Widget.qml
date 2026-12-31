import QtQuick

Item {
    id: root
    anchors.fill: parent

    property var plugin: null
    property string variant: ""
    property bool previewMode: false
    property bool editing: false
    property bool lockScreen: false

    property real minWidth: 60
    property real minHeight: 30
    property real maxWidth: 2000
    property real maxHeight: 800
    property real minAspect: 0.2
    property real maxAspect: 20.0
}
