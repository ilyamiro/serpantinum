import QtQuick
import QtQuick.Layouts
import qs.sdk

Popup {
    id: root

    PluginCard {
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: plugin.s(16)
            spacing: plugin.s(8)

            PluginText {
                Layout.alignment: Qt.AlignHCenter
                text: plugin.setting("title") || plugin.t("name", "Counter")
                font.bold: true
            }

            PluginText {
                Layout.alignment: Qt.AlignHCenter
                Layout.fillHeight: true
                text: plugin.main ? plugin.main.count : 0
                font.pixelSize: plugin.s(36)
                font.bold: true
                verticalAlignment: Text.AlignVCenter
            }

            RowLayout {
                Layout.alignment: Qt.AlignHCenter
                spacing: plugin.s(8)

                PluginButton {
                    text: plugin.t("add", "Add")
                    onClicked: if (plugin.main) plugin.main.add()
                }

                PluginButton {
                    text: plugin.t("reset", "Reset")
                    onClicked: if (plugin.main) plugin.main.reset()
                }
            }
        }
    }
}
