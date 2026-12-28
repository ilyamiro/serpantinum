import QtQuick
import QtQuick.Layouts
import "../"
import "../../"
import "../../reusables"
import "../../reusables/guide"

GuideTab {
    id: prayerTabRoot

    onVisibleChanged: {
        if (!visible) {
            prayerCfg.flush();
            if (methodDropdown.isOpen) methodDropdown.closePopup();
            if (madhabDropdown.isOpen) madhabDropdown.closePopup();
        }
    }

    ConfigSection {
        id: prayerCfg
        section: "prayer"
        defaults: ({
            "enabled": false,
            "open_on_hover": true,
            "calculation_method": "muslim_world_league",
            "madhab": "shafi",
            "notification_offset_minutes": 10
        })
    }

    readonly property bool prayerOn: prayerCfg.values.enabled === true
    readonly property bool openOnHover: prayerCfg.values.open_on_hover !== false
    readonly property string calculationMethod: String(prayerCfg.values.calculation_method)
    readonly property string madhab: String(prayerCfg.values.madhab)
    readonly property int notificationOffset: {
        let n = Number(prayerCfg.values.notification_offset_minutes);
        return isFinite(n) ? Math.max(0, Math.min(180, Math.round(n))) : 10;
    }

    readonly property var methodCodes: [
        "muslim_world_league",
        "egyptian",
        "karachi",
        "umm_al_qura",
        "dubai",
        "moonsighting_committee",
        "north_america",
        "kuwait",
        "qatar",
        "singapore",
        "tehran",
        "turkey"
    ]
    readonly property var methodNames: methodCodes.map(code => I18n.t("prayer.method." + code, code))

    readonly property var madhabCodes: ["shafi", "hanafi"]
    readonly property var madhabNames: [
        I18n.t("prayer.madhab.shafi", "Shafi (Maliki/Hanbali)"),
        I18n.t("prayer.madhab.hanafi", "Hanafi")
    ]

    readonly property string locationSummary: {
        if (!Prayer.hasValidLocation) {
            return I18n.t("prayer.location.setup", "Set your location to calculate prayer times");
        }
        let parts = [];
        if (Location.city !== "") parts.push(Location.city);
        parts.push(Prayer.latitude.toFixed(4) + ", " + Prayer.longitude.toFixed(4));
        parts.push(Prayer.timezone !== "" ? Prayer.timezone : I18n.t("guide.general.prayer.location.system_timezone", "System timezone"));
        return parts.join(" · ");
    }

    function setPrayerSetting(key, value) {
        if (!Config.dataReady) return;
        prayerCfg.set(key, value);
    }

    GuideScrollView {
        rootObj: prayerTabRoot.rootObj

        SettingsBlob {
            SettingsRow {
                rootObj: prayerTabRoot.rootObj
                settingId: "prayer_enabled"
                searchKeywords: "prayer salah namaz enable disable turn on off bar notification"
                icon: "󱠧"
                title: I18n.t("guide.general.prayer.enabled.title", "Enable Prayer Times")
                description: I18n.t("guide.general.prayer.enabled.desc", "Show prayer times in the bar and send reminders")

                Toggle {
                    checked: prayerTabRoot.prayerOn
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface1
                    handleColor: ThemeBackend.crust
                    handleOffColor: ThemeBackend.text
                    onToggled: function(c) {
                        prayerTabRoot.setPrayerSetting("enabled", c);
                    }
                }
            }
        }

        SettingsBlob {
            enabled: prayerTabRoot.prayerOn
            opacity: prayerTabRoot.prayerOn ? 1.0 : 0.5

            SettingsRow {
                rootObj: prayerTabRoot.rootObj
                settingId: "prayer_open_on_hover"
                searchKeywords: "prayer salah namaz popover popup hover click open"
                icon: "󰳽"
                title: I18n.t("guide.general.prayer.open_on_hover.title", "Open popover on hover")
                description: I18n.t("guide.general.prayer.open_on_hover.desc", "When off, the popover opens only on click")

                Toggle {
                    checked: prayerTabRoot.openOnHover
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface1
                    handleColor: ThemeBackend.crust
                    handleOffColor: ThemeBackend.text
                    onToggled: function(c) {
                        prayerTabRoot.setPrayerSetting("open_on_hover", c);
                    }
                }
            }
        }

        SettingsBlob {
            enabled: prayerTabRoot.prayerOn
            opacity: prayerTabRoot.prayerOn ? 1.0 : 0.5

            SettingsRow {
                rootObj: prayerTabRoot.rootObj
                settingId: "prayer_location"
                searchKeywords: "prayer salah namaz location city latitude longitude timezone coordinates"
                icon: "󰍎"
                title: I18n.t("guide.general.prayer.location.title", "Prayer location")
                description: prayerTabRoot.locationSummary
                descriptionColor: Prayer.hasValidLocation ? ThemeBackend.subtext0 : ThemeBackend.peach
                wrapText: true

                ClickButton {
                    implicitHeight: rootObj.s(32)
                    buttonText: Prayer.hasValidLocation
                        ? I18n.t("guide.general.prayer.location.edit", "Edit location")
                        : I18n.t("prayer.location.button", "Set location")
                    buttonIcon: "󰏫"
                    accentColor: Prayer.hasValidLocation ? ThemeBackend.surface0 : ThemeBackend.mauve
                    textColor: Prayer.hasValidLocation ? ThemeBackend.text : ThemeBackend.crust
                    cornerRadius: ThemeBackend.borderRadius
                    horizontalPadding: rootObj.s(12)
                    iconFontSize: rootObj.s(15)
                    textFontSize: rootObj.s(12)
                    onTriggered: prayerTabRoot.rootObj.gotoTab("general:general_main:general_location")
                }
            }
        }

        SettingsBlob {
            enabled: prayerTabRoot.prayerOn
            opacity: prayerTabRoot.prayerOn ? 1.0 : 0.5

            SettingsRow {
                rootObj: prayerTabRoot.rootObj
                settingId: "prayer_calculation_method"
                searchKeywords: "prayer salah namaz fajr dhuhr asr maghrib isha calculation method karachi egyptian isna"
                icon: "󰃬"
                title: I18n.t("guide.general.prayer.method.title", "Calculation method")
                description: I18n.t("guide.general.prayer.method.desc", "Authority whose angles are used for the prayer times")

                Dropdown {
                    id: methodDropdown
                    implicitWidth: rootObj.s(280)
                    implicitHeight: rootObj.s(32)
                    options: prayerTabRoot.methodNames
                    currentIndex: Math.max(0, prayerTabRoot.methodCodes.indexOf(prayerTabRoot.calculationMethod))
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface0
                    hoverColor: ThemeBackend.surface1
                    dropdownColor: ThemeBackend.surface0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    textColor: ThemeBackend.text
                    activeTextColor: ThemeBackend.crust
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    onValueChanged: function(index, value) {
                        prayerTabRoot.setPrayerSetting("calculation_method", prayerTabRoot.methodCodes[index]);
                    }
                }
            }

            SettingsRow {
                rootObj: prayerTabRoot.rootObj
                settingId: "prayer_madhab"
                searchKeywords: "prayer salah namaz madhab mazhab asr shafi hanafi maliki hanbali"
                icon: "󰂺"
                title: I18n.t("guide.general.prayer.madhab.title", "Madhab")
                description: I18n.t("guide.general.prayer.madhab.desc", "Decides when Asr begins")

                Dropdown {
                    id: madhabDropdown
                    implicitWidth: rootObj.s(280)
                    implicitHeight: rootObj.s(32)
                    options: prayerTabRoot.madhabNames
                    currentIndex: Math.max(0, prayerTabRoot.madhabCodes.indexOf(prayerTabRoot.madhab))
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface0
                    hoverColor: ThemeBackend.surface1
                    dropdownColor: ThemeBackend.surface0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    textColor: ThemeBackend.text
                    activeTextColor: ThemeBackend.crust
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    onValueChanged: function(index, value) {
                        prayerTabRoot.setPrayerSetting("madhab", prayerTabRoot.madhabCodes[index]);
                    }
                }
            }

            SettingsRow {
                rootObj: prayerTabRoot.rootObj
                settingId: "prayer_notification_offset"
                searchKeywords: "prayer salah namaz notification reminder offset minutes before alert"
                icon: "󰂚"
                title: I18n.t("guide.general.prayer.offset.title", "Reminder time")
                description: I18n.t("guide.general.prayer.offset.desc", "Minutes before each prayer to send a notification; 0 notifies at prayer time")

                NumberSelector {
                    implicitWidth: rootObj.s(180)
                    implicitHeight: rootObj.s(32)
                    from: 0
                    to: 180
                    stepSize: 1
                    decimals: 0
                    suffix: " min"
                    value: prayerTabRoot.notificationOffset
                    baseColor: ThemeBackend.surface0
                    accentColor: ThemeBackend.mauve
                    buttonColor: ThemeBackend.surface1
                    buttonTextColor: ThemeBackend.text
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: rootObj.s(11)
                    onValueChanged: {
                        let val = Math.round(value);
                        if (val !== prayerTabRoot.notificationOffset && Config.dataReady) {
                            prayerCfg.setDebounced("notification_offset_minutes", val, 200);
                        }
                    }
                }
            }
        }
    }
}
