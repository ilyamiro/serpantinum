import QtQuick
import QtQuick.Layouts
import qs.sdk

QuickActionTab {
    id: root

    ColumnLayout {
        anchors.centerIn: parent
        spacing: plugin.s(10)

        PluginText {
            Layout.alignment: Qt.AlignHCenter
            text: plugin.main ? plugin.main.count : 0
            font.pixelSize: plugin.s(32)
            font.bold: true
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: plugin.s(8)

            PluginButton {
                text: plugin.t("counter_add", "Add ten")
                onClicked: if (plugin.main) plugin.main.count += 10
            }

            PluginButton {
                text: plugin.t("counter_reset", "Reset")
                onClicked: if (plugin.main) plugin.main.count = 0
            }
        }
    }
}
