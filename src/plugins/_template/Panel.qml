import QtQuick
import QtQuick.Layouts
import qs.sdk

PluginWindow {
    id: root

    anchors {
        top: true
        right: true
    }
    margins {
        top: plugin.s(60)
        right: plugin.s(12)
    }
    implicitWidth: plugin.s(320)
    implicitHeight: plugin.s(160)

    PluginCard {
        anchors.fill: parent

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: plugin.s(16)
            spacing: plugin.s(8)

            PluginText {
                text: plugin.t("panel_title", "Template panel")
                font.bold: true
                font.pixelSize: plugin.s(15)
            }

            PluginText {
                text: plugin.t("panel_count", "Seconds since load") + ": " + (plugin.main ? plugin.main.count : 0)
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
