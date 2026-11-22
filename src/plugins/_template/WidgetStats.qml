import QtQuick
import QtQuick.Layouts
import qs.sdk

Widget {
    id: root

    minWidth: 160
    minHeight: 80

    readonly property var system: plugin.system

    PluginCard {
        anchors.fill: parent

        ColumnLayout {
            anchors.centerIn: parent
            width: parent.width - root.width * 0.1
            spacing: root.height * 0.04

            PluginText {
                visible: root.system === null
                text: plugin.t("no_permission", "System access is turned off")
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                fontSizeMode: Text.Fit
                minimumPixelSize: 8
                font.pixelSize: Math.max(10, root.height * 0.14)
            }

            PluginText {
                visible: root.system !== null
                text: plugin.t("cpu", "CPU") + " " + Math.round(root.system ? root.system.cpu : 0) + "%"
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                fontSizeMode: Text.Fit
                minimumPixelSize: 8
                font.pixelSize: Math.max(10, root.height * 0.22)
                font.bold: true
            }

            PluginText {
                visible: root.system !== null
                text: plugin.t("ram", "RAM") + " " + Math.round(root.system ? root.system.ram : 0) + "%"
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                fontSizeMode: Text.Fit
                minimumPixelSize: 8
                font.pixelSize: Math.max(10, root.height * 0.22)
            }
        }
    }
}
