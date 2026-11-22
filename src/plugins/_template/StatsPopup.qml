import QtQuick
import QtQuick.Layouts
import qs.sdk

Popup {
    id: root

    readonly property var system: plugin.system

    PluginCard {
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: plugin.s(16)
            spacing: plugin.s(8)

            PluginText {
                text: plugin.t("popup_title", "Template stats")
                font.bold: true
                font.pixelSize: plugin.s(15)
            }

            PluginText {
                visible: root.system === null
                text: plugin.t("no_permission", "System access is turned off")
            }

            PluginText {
                visible: root.system !== null
                text: plugin.t("cpu", "CPU") + " " + Math.round(root.system ? root.system.cpu : 0) + "%"
            }

            PluginText {
                visible: root.system !== null
                text: plugin.t("ram", "RAM") + " " + Math.round(root.system ? root.system.ram : 0) + "%"
            }

            Item { Layout.fillHeight: true }

            PluginButton {
                Layout.alignment: Qt.AlignRight
                text: plugin.t("close", "Close")
                onClicked: root.close()
            }
        }
    }
}
