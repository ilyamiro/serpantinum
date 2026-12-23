import QtQuick
import qs.sdk

Widget {
    id: root

    property bool showTitle: true

    minWidth: 140
    minHeight: 90

    PluginCard {
        anchors.fill: parent

        Column {
            anchors.centerIn: parent
            spacing: root.height * 0.04

            PluginText {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.showTitle
                text: plugin.setting("title") || plugin.t("name", "Counter")
                font.pixelSize: Math.max(10, root.height * 0.13)
            }

            PluginText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: plugin.main ? plugin.main.count : 0
                font.pixelSize: Math.max(14, root.height * 0.4)
                font.bold: true
            }
        }
    }
}
