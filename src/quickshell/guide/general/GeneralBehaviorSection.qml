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
        settingId: "general_quickactions"
        searchKeywords: "quick actions quickactions floating overlay calculator notes timer draw converter edge"
        icon: "󱓞"
        title: I18n.t("guide.general.quickactions.title") || "Quickactions"
        description: I18n.t("guide.general.quickactions.desc") || "Enable floating quickactions overlay"

        Toggle {
            checked: section.tab.quickactions
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                section.tab.setGeneralSetting("quickactions", c);
            }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        hiddenByConfig: !section.tab.quickactions
        settingId: "general_quickactions_fullscreen"
        searchKeywords: "quick actions quickactions fullscreen game gaming edge mouse"
        icon: "󰊓"
        title: I18n.t("guide.general.quickactions_fullscreen.title", "Free the edges in fullscreen")
        description: I18n.t("guide.general.quickactions_fullscreen.desc", "Don't open quickactions from the screen edges while a window is fullscreen")

        Toggle {
            checked: section.tab.quickactionsFreeFullscreenEdges
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                section.tab.setGeneralSetting("quickactionsFreeFullscreenEdges", c);
            }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        settingId: "general_settings_window"
        searchKeywords: "settings separate window popup panel floating app monitor"
        icon: "󰖲"
        title: I18n.t("guide.general.separatewindow.title", "Make settings a separate window")
        description: I18n.t("guide.general.separatewindow.desc", "Open settings as a regular resizable app window instead of a panel inside the shell")

        Toggle {
            checked: section.tab.settingsSeparateWindow
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                section.tab.setGeneralSetting("settingsSeparateWindow", c);
            }
        }
    }

    SettingsRow {
        visible: Updater.kind === "script"
        rootObj: section.tab.rootObj
        settingId: "general_auto_update"
        searchKeywords: "update automatic auto updates background download upgrade self update"
        icon: "󰚰"
        title: I18n.t("guide.general.auto_update.title") || "Automatic updates"
        description: I18n.t("guide.general.auto_update.desc") || "Download updates in the background and install them when the shell restarts"

        Toggle {
            checked: section.tab.autoUpdate
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                section.tab.setGeneralSetting("autoUpdate", c);
            }
        }
    }

    SettingsRow {
        rootObj: section.tab.rootObj
        settingId: "network_bluetooth_pairing_agent"
        searchKeywords: "bluetooth pairing agent passkey pin confirm authorization bluez"
        icon: "󰂯"
        title: I18n.t("guide.general.bluetooth_pairing_agent.title", "Bluetooth pairing agent")
        description: I18n.t("guide.general.bluetooth_pairing_agent.desc", "Show notifications to confirm Bluetooth pairing requests and passkeys")

        Toggle {
            checked: Config.getSetting("network.bluetooth.pairingAgent", true) !== false
            accentColor: ThemeBackend.mauve
            baseColor: ThemeBackend.surface1
            handleColor: ThemeBackend.crust
            handleOffColor: ThemeBackend.text
            onToggled: function(c) {
                Config.setSetting("network.bluetooth.pairingAgent", c);
            }
        }
    }
}
