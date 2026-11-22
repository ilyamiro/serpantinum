import QtQuick
import QtQuick.Layouts
import qs.sdk

SettingsPage {
    RowLayout {
        Layout.fillWidth: true

        PluginText {
            Layout.fillWidth: true
            text: plugin.t("show_seconds", "Show seconds")
        }

        PluginSwitch {
            settingKey: "showSeconds"
        }
    }
}
