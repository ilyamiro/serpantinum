import QtQuick
import "../bar"

BarFaceBase {
    id: root

    default property alias content: contentArea.data

    property var plugin: null
    property real padding: s(12)
    readonly property real barHeight: barWindow && barWindow.barHeight !== undefined ? barWindow.barHeight : s(30)
    property string variant: ""
    property string tooltip: ""

    signal clicked(var mouse)
    signal rightClicked(var mouse)
    signal scrolled(real delta)

    implicitWidth: isVertical ? barHeight : contentArea.width + padding * 2
    implicitHeight: isVertical ? contentArea.height + padding * 2 : barHeight

    function toggleWindow(id) {
        if (plugin) plugin.windows.toggle(id);
    }

    MouseArea {
        z: -1
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) root.rightClicked(mouse);
            else root.clicked(mouse);
        }
        onWheel: function(wheel) {
            root.scrolled(wheel.angleDelta.y);
        }
    }

    Item {
        id: contentArea
        anchors.centerIn: parent
        width: childrenRect.width
        height: childrenRect.height
    }
}
