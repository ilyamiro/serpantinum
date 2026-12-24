import QtQuick
import Quickshell
import "../"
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
    signal middleClicked(var mouse)

    implicitWidth: isVertical ? barHeight : contentArea.width + padding * 2
    implicitHeight: isVertical ? contentArea.height + padding * 2 : barHeight

    function toggleWindow(id) {
        if (plugin && !isPreview) plugin.windows.toggle(id);
    }

    function togglePopup(id) {
        if (plugin && !isPreview) plugin.popups.toggle(id, screenAnchorFor(root));
    }

    property bool _pressedSinceHover: false

    HoverHandler {
        id: hover
        enabled: !root.isPreview
        onHoveredChanged: root._pressedSinceHover = false
    }

    LazyLoader {
        active: hover.hovered && !root._pressedSinceHover && root.tooltip !== "" && root.barWindow !== null

        PopupWindow {
            readonly property string barPosition: root.barWindow.barPosition
            readonly property int side: barPosition === "bottom" ? Edges.Top : (barPosition === "left" ? Edges.Right : (barPosition === "right" ? Edges.Left : Edges.Bottom))
            readonly property point origin: {
                void root.width;
                void root.height;
                return root.anchorPointFor(root);
            }
            readonly property real gap: root.s(6)

            anchor.window: root.barWindow
            anchor.rect.x: origin.x + (barPosition === "left" ? gap : (barPosition === "right" ? -gap : 0))
            anchor.rect.y: origin.y + (barPosition === "top" ? gap : (barPosition === "bottom" ? -gap : 0))
            anchor.rect.width: 1
            anchor.rect.height: 1
            anchor.edges: side
            anchor.gravity: side
            mask: Region {}
            color: "transparent"
            implicitWidth: Math.ceil(label.width) + root.s(20)
            implicitHeight: Math.ceil(label.height) + root.s(12)
            visible: true

            Rectangle {
                anchors.fill: parent
                radius: ThemeBackend.borderRadius
                color: ThemeBackend.base

                Text {
                    id: label
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, root.s(320))
                    text: root.tooltip
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(11)
                    color: ThemeBackend.text
                }
            }
        }
    }

    MouseArea {
        z: -1
        anchors.fill: parent
        enabled: !root.isPreview
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onPressed: root._pressedSinceHover = true
        onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) root.rightClicked(mouse);
            else if (mouse.button === Qt.MiddleButton) root.middleClicked(mouse);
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
