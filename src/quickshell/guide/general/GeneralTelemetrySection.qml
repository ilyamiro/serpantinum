import QtQuick
import "../../"
import "../../reusables"
import "../../reusables/guide"

SettingsBlob {
    id: section
    required property var tab
    readonly property var rootObj: tab.rootObj

    SettingsRow {
        rootObj: section.tab.rootObj
        settingId: "general_daily_ping"
        searchKeywords: "telemetry daily ping privacy usage statistics anonymous analytics"
        icon: "󰐰"
        title: I18n.t("guide.general.daily_ping.title") || "Daily ping"
        description: I18n.t("guide.general.daily_ping.desc") || "Send one empty request a day to count active users. No data is attached"

        Toggle {
            checked: section.tab.dailyPing
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                section.tab.setGeneralSetting("dailyPing", c);
            }
        }
    }
}
