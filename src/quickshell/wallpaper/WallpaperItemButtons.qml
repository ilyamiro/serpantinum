import QtQuick
import "../"

Row {
    id: root

    required property var host
    property string fileName: ""
    property bool isVideo: false

    spacing: host.s(4)

    Repeater {
        model: PluginManager.additionsFor("wallpaper.item", root.isVideo ? "video" : "image").slice(0, 3)

        Item {
            id: button

            required property var modelData

            width: root.host.s(30)
            height: root.host.s(30)
            scale: mouse.pressed ? 0.9 : (mouse.containsMouse ? 1.15 : 1.0)
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }

            Text {
                anchors.centerIn: parent
                text: button.modelData.icon
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.host.s(20)
                color: ThemeBackend.text
                style: Text.Outline
                styleColor: Qt.rgba(0, 0, 0, 0.45)
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: !root.host.isApplying
                cursorShape: Qt.PointingHandCursor
                onClicked: PluginManager.runAddition(button.modelData, root.host.wallpaperItem(root.fileName))
            }
        }
    }
}
