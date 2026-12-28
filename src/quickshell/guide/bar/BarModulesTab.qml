import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "../../"
import "../../bar"
import "../../reusables"
import "modules"

BarModulesSettings {
    id: barModulesRoot

    property string crawlingModule: ""
    property int _crawlIdx: 0

    function crawlStep() {
        while (_crawlIdx < moduleOrder.length) {
            let id = moduleOrder[_crawlIdx++];
            if (id === selectedModule) continue;
            crawlingModule = id;
            return true;
        }
        crawlingModule = "";
        _crawlIdx = 0;
        return false;
    }

    function resolveModuleForSetting(settingId, section) {
        if (settingId) {
            let sid = String(settingId);
            if (sid === "bar_menu_items" || sid === "bar_menu_style" || sid === "bar_left_accent") return "left";
            if (sid.indexOf("bar_") === 0) {
                let rest = sid.slice(4);
                for (let i = 0; i < moduleOrder.length; i++) {
                    let mid = moduleOrder[i];
                    if (rest.indexOf(mid + "_") === 0) return mid;
                }
            }
        }
        if (section) {
            let sec = String(section);
            for (let i = 0; i < moduleOrder.length; i++) {
                let mid = moduleOrder[i];
                let info = BarModuleRegistry.types[mid];
                if (info && info.name === sec) return mid;
            }
        }
        return "";
    }

    readonly property var configurableModules: ["left", "workspaces", "focus", "dock", "timedate", "vis", "sysmon", "wellbeing", "bat", "wifi", "bt", "vol", "mic", "privacy", "kb", "media", "weather", "prayer", "tray"]
    readonly property var moduleOrder: {
        let regIds = BarModuleRegistry.moduleIds();
        return configurableModules.filter(id => regIds.indexOf(id) !== -1).concat(BarModuleRegistry.pluginIds);
    }
    onModuleOrderChanged: {
        if (selectionRestored && moduleOrder.indexOf(selectedModule) === -1) selectedModule = "left";
    }
    property string selectedModule: "left"
    property bool selectionRestored: false

    function selectModule(id) {
        if (selectedModule === id) {
            modulesFlick.contentY = 0;
            return;
        }
        selectedModule = id;
        modulesFlick.contentY = 0;
        selectedModuleFile.setText(id + "\n");
    }

    function applyPendingTarget() {
        if (!rootObj || !rootObj.pendingTabTarget) return false;
        const target = String(rootObj.pendingTabTarget);
        if (moduleOrder.indexOf(target) !== -1) {
            rootObj.pendingTabTarget = "";
            selectModule(target);
            return true;
        }
        return false;
    }

    Connections {
        target: barModulesRoot.rootObj || null
        ignoreUnknownSignals: true
        function onTabTargetTokenChanged() { barModulesRoot.applyPendingTarget(); }
        function onHighlightTokenChanged() {
            if (!barModulesRoot.rootObj || !barModulesRoot.rootObj.highlightedSettingId) return;
            let mid = barModulesRoot.resolveModuleForSetting(barModulesRoot.rootObj.highlightedSettingId, barModulesRoot.rootObj.highlightedSettingSection);
            if (mid !== "" && mid !== barModulesRoot.selectedModule) {
                barModulesRoot.selectModule(mid);
            }
        }
    }

    function handleHorizontalKey(dir) {
        const n = moduleOrder.length;
        if (n === 0) return false;
        const i = moduleOrder.indexOf(selectedModule);
        selectModule(moduleOrder[(i + dir + n) % n]);
        return true;
    }

    function openDockAppPicker() {
        barDockAppPickerLoader.active = true;
        if (barDockAppPickerLoader.item) barDockAppPickerLoader.item.openAppsPicker();
    }

    onVisibleChanged: {
        if (!visible && barDockAppPickerLoader.item && barDockAppPickerLoader.item.opened) {
            barDockAppPickerLoader.item.close();
        }
    }

    Loader {
        id: barDockAppPickerLoader
        active: false
        sourceComponent: BarDockAppPicker {
            tab: barModulesRoot
            onClosed: Qt.callLater(function() {
                if (!opened) barDockAppPickerLoader.active = false;
            })
        }
    }

    FileView {
        id: selectedModuleFile
        path: Caching.getCacheDir("guide") + "/bar_module.txt"
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        if (!applyPendingTarget()) {
            const id = selectedModuleFile.text().trim();
            if (moduleOrder.indexOf(id) !== -1) selectedModule = id;
        }
        selectionRestored = true;
    }

    function inView(item) {
        if (!item || !item.visible || !visible) return false;
        void modulesFlick.contentY;
        void modulesFlick.contentHeight;
        void modulesFlick.height;
        void item.y;
        void item.height;
        const top = item.mapToItem(modulesFlick.contentItem, 0, 0).y;
        const margin = modulesFlick.height * 0.5;
        return top + item.height > modulesFlick.contentY - margin && top < modulesFlick.contentY + modulesFlick.height + margin;
    }

    component ModuleSlot: Loader {
        id: slot
        required property string moduleId
        property int stage: 0

        readonly property bool isGroupSubWrapper: true
        readonly property var ownerGroup: slot
        readonly property bool isOpen: barModulesRoot.selectedModule === moduleId
        function holdOpen() { barModulesRoot.selectModule(moduleId); }
        function releaseOpen() {}

        Layout.fillWidth: true
        visible: isOpen
        active: isOpen || barModulesRoot.crawlingModule === moduleId
    }

    Rectangle {
        id: moduleHeader
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: rootObj.s(8)
        anchors.leftMargin: rootObj.s(8)
        anchors.rightMargin: rootObj.s(8)
        implicitHeight: moduleChips.implicitHeight + rootObj.s(16)
        radius: ThemeBackend.borderRadius
        color: ThemeBackend.liquidGlass ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)
        clip: true

        GlassFill {
            anchors.fill: parent
            allowed: barModulesRoot.visible
            radius: parent.radius
            tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
            tintAmount: 0.25
        }

        Flow {
            id: moduleChips
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: rootObj.s(8)
            layoutDirection: I18n.layoutDirection
            spacing: rootObj.s(6)

            Repeater {
                model: barModulesRoot.selectionRestored ? barModulesRoot.moduleOrder : []
                delegate: ClickButton {
                    required property string modelData
                    readonly property bool selected: barModulesRoot.selectedModule === modelData
                    readonly property var info: BarModuleRegistry.types[modelData] || ({})

                    height: rootObj.s(30)
                    cornerRadius: ThemeBackend.borderRadius
                    horizontalPadding: rootObj.s(10)
                    buttonIcon: info.icon || ""
                    buttonText: info.name || modelData
                    iconFontSize: rootObj.s(14)
                    textFontSize: rootObj.s(12)
                    accentColor: selected ? ThemeBackend.mauve : ThemeBackend.surface0
                    textColor: selected ? ThemeBackend.crust : ThemeBackend.text
                    onClicked: barModulesRoot.selectModule(modelData)
                }
            }
        }
    }

    GuideScrollView {
        id: modulesFlick
        rootObj: barModulesRoot.rootObj
        spacing: rootObj.s(12)
        anchors.topMargin: moduleHeader.y + moduleHeader.height + rootObj.s(10)

        ModuleSlot { moduleId: "left"; sourceComponent: BarMenuCard { tab: barModulesRoot } }
        Repeater {
            model: BarModuleRegistry.pluginIds
            delegate: ModuleSlot {
                id: pluginSlot
                required property string modelData
                moduleId: modelData
                sourceComponent: BarPluginCard {
                    tab: barModulesRoot
                    moduleId: pluginSlot.moduleId
                }
            }
        }
        ModuleSlot { moduleId: "workspaces"; stage: 1; sourceComponent: BarWorkspacesCard { tab: barModulesRoot } }
        ModuleSlot {
            moduleId: "focus"
            stage: 1
            sourceComponent: BarToggleModuleCard {
                tab: barModulesRoot
                moduleId: "focus"
                title: I18n.t("guide.bar.modules.focus", "Focus")
                styleSettingId: "bar_focus_style"
                styleKeywords: "focus window title active style look default prism shader"
                styleIcon: "󰈈"
                styleTitle: I18n.t("guide.bar.focus.style.title", "Focus style")
                styleDescription: I18n.t("guide.bar.focus.style.desc", "Choose the visual appearance of the active window module")
            }
        }
        ModuleSlot { moduleId: "dock"; stage: 13; sourceComponent: BarDockCard { tab: barModulesRoot } }
        ModuleSlot { moduleId: "timedate"; stage: 2; sourceComponent: BarTimeDateCard { tab: barModulesRoot } }
        ModuleSlot { moduleId: "vis"; stage: 3; sourceComponent: BarVisualizerCard { tab: barModulesRoot } }
        ModuleSlot { moduleId: "sysmon"; stage: 4; sourceComponent: BarSysmonCard { tab: barModulesRoot } }
        ModuleSlot { moduleId: "wellbeing"; stage: 4; sourceComponent: BarWellbeingCard { tab: barModulesRoot } }
        ModuleSlot {
            moduleId: "bat"
            stage: 5
            sourceComponent: BarToggleModuleCard {
                tab: barModulesRoot
                moduleId: "bat"
                title: I18n.t("guide.bar.modules.battery", "Battery")
                styleSettingId: "bar_bat_style"
                styleKeywords: "battery style look visual classic minimal text button ios android capsule"
                styleIcon: "󰂄"
                styleTitle: I18n.t("guide.bar.bat.style.title", "Battery style")
                styleDescription: I18n.t("guide.bar.bat.style.desc", "Choose the visual appearance of the battery indicator")
                toggles: [
                    {
                        key: "batShowPercent",
                        peerKey: "batShowIcon",
                        settingId: "bar_bat_show_percent",
                        keywords: "battery charge percentage percent number",
                        icon: "󰚥",
                        title: I18n.t("guide.bar.bat.show_percent.title", "Show percentage"),
                        desc: I18n.t("guide.bar.bat.show_percent.desc", "Display the numeric battery charge percentage"),
                        hideOnSideBar: true
                    },
                    {
                        key: "batShowIcon",
                        peerKey: "batShowPercent",
                        settingId: "bar_bat_show_icon",
                        keywords: "battery icon symbol indicator",
                        icon: "󰁹",
                        title: I18n.t("guide.bar.bat.show_icon.title", "Show icon"),
                        desc: I18n.t("guide.bar.bat.show_icon.desc", "Display the battery icon or graphic indicator")
                    }
                ]
            }
        }
        ModuleSlot {
            moduleId: "wifi"
            stage: 6
            sourceComponent: BarToggleModuleCard {
                tab: barModulesRoot
                moduleId: "wifi"
                title: I18n.t("guide.bar.modules.network", "Network")
                styleSettingId: "bar_wifi_style"
                styleKeywords: "network wifi style look button text layout"
                styleIcon: "󰤨"
                styleTitle: I18n.t("guide.bar.wifi.style.title", "Style")
                styleDescription: I18n.t("guide.bar.wifi.style.desc", "Choose the visual appearance of the network module")
                toggles: [
                    {
                        key: "wifiShowIcon",
                        peerKey: "wifiShowName",
                        settingId: "bar_wifi_show_icon",
                        keywords: "network wifi ethernet icon symbol indicator",
                        icon: "󰤨",
                        title: I18n.t("guide.bar.wifi.show_icon.title", "Show icon"),
                        desc: I18n.t("guide.bar.wifi.show_icon.desc", "Display the network icon or signal indicator")
                    },
                    {
                        key: "wifiShowName",
                        peerKey: "wifiShowIcon",
                        settingId: "bar_wifi_show_name",
                        keywords: "network wifi ethernet ssid name title",
                        icon: "󰤥",
                        title: I18n.t("guide.bar.wifi.show_name.title", "Show name"),
                        desc: I18n.t("guide.bar.wifi.show_name.desc", "Display the network SSID or connection status text")
                    }
                ]
            }
        }
        ModuleSlot {
            moduleId: "bt"
            stage: 7
            sourceComponent: BarToggleModuleCard {
                tab: barModulesRoot
                moduleId: "bt"
                title: I18n.t("guide.bar.modules.bluetooth", "Bluetooth")
                styleSettingId: "bar_bt_style"
                styleKeywords: "bluetooth style look button text layout"
                styleIcon: "󰂲"
                styleTitle: I18n.t("guide.bar.bt.style.title", "Style")
                styleDescription: I18n.t("guide.bar.bt.style.desc", "Choose the visual appearance of the bluetooth module")
                toggles: [
                    {
                        key: "btShowIcon",
                        peerKey: "btShowName",
                        settingId: "bar_bt_show_icon",
                        keywords: "bluetooth icon symbol indicator",
                        icon: "󰂲",
                        title: I18n.t("guide.bar.bt.show_icon.title", "Show icon"),
                        desc: I18n.t("guide.bar.bt.show_icon.desc", "Display the bluetooth status icon")
                    },
                    {
                        key: "btShowName",
                        peerKey: "btShowIcon",
                        settingId: "bar_bt_show_name",
                        keywords: "bluetooth device name title connected",
                        icon: "󰂯",
                        title: I18n.t("guide.bar.bt.show_name.title", "Show name"),
                        desc: I18n.t("guide.bar.bt.show_name.desc", "Display the connected bluetooth device name")
                    }
                ]
            }
        }
        ModuleSlot {
            moduleId: "vol"
            stage: 8
            sourceComponent: BarToggleModuleCard {
                tab: barModulesRoot
                moduleId: "vol"
                title: I18n.t("guide.bar.modules.volume", "Volume")
                styleSettingId: "bar_vol_style"
                styleKeywords: "volume audio style look button text circle wave layout"
                styleIcon: "󰕾"
                styleTitle: I18n.t("guide.bar.vol.style.title", "Style")
                styleDescription: I18n.t("guide.bar.vol.style.desc", "Choose the visual appearance of the volume module")
                toggles: [
                    {
                        key: "volShowIcon",
                        peerKey: "volShowPercent",
                        settingId: "bar_vol_show_icon",
                        keywords: "volume audio sound icon symbol indicator",
                        icon: "󰕾",
                        title: I18n.t("guide.bar.vol.show_icon.title", "Show icon"),
                        desc: I18n.t("guide.bar.vol.show_icon.desc", "Display the volume speaker icon")
                    },
                    {
                        key: "volShowPercent",
                        peerKey: "volShowIcon",
                        settingId: "bar_vol_show_percent",
                        keywords: "volume percentage percent level audio sound",
                        icon: "󰚥",
                        title: I18n.t("guide.bar.vol.show_percent.title", "Show percentage"),
                        desc: I18n.t("guide.bar.vol.show_percent.desc", "Display the numeric audio volume percentage")
                    }
                ]

                SettingsRow {
                    readonly property bool hideRow: barModulesRoot.volStyle !== "circle" && barModulesRoot.volStyle !== "wave"

                    rootObj: barModulesRoot.rootObj
                    settingId: "bar_vol_line_thickness"
                    searchKeywords: "volume audio ring circle line thickness width stroke"
                    baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                    icon: "󰝦"
                    title: I18n.t("guide.bar.ring_thickness.title", "Ring thickness")
                    description: I18n.t("guide.bar.ring_thickness.desc", "Width of the progress ring line")
                    visible: !hideRow
                    searchable: !hideRow
                    hiddenByConfig: hideRow

                    NumberSelector {
                        id: volLineThicknessSelector
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: barModulesRoot.rootObj.s(140)
                        implicitHeight: barModulesRoot.rootObj.s(32)
                        from: 1
                        to: 5
                        stepSize: 0.5
                        decimals: 1
                        value: barModulesRoot.volLineThickness
                        baseColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.mauve
                        buttonColor: ThemeBackend.surface1
                        buttonTextColor: ThemeBackend.text
                        textColor: ThemeBackend.text
                        subTextColor: ThemeBackend.subtext0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        cornerRadius: ThemeBackend.borderRadius
                        fontFamily: ThemeBackend.fontFamily
                        fontPixelSize: barModulesRoot.rootObj.s(12)
                        onTriggered: barModulesRoot.setBarProp("volLineThickness", Math.round(volLineThicknessSelector.value * 10) / 10)
                    }
                }
            }
        }
        ModuleSlot {
            moduleId: "mic"
            stage: 8
            sourceComponent: BarToggleModuleCard {
                tab: barModulesRoot
                moduleId: "mic"
                title: I18n.t("guide.bar.modules.microphone", "Microphone")
                styleSettingId: "bar_mic_style"
                styleKeywords: "microphone mic input style look button text circle wave layout"
                styleIcon: "󰕾"
                styleTitle: I18n.t("guide.bar.mic.style.title", "Style")
                styleDescription: I18n.t("guide.bar.mic.style.desc", "Choose the visual appearance of the microphone module")
                toggles: [
                    {
                        key: "micShowIcon",
                        peerKey: "micShowPercent",
                        settingId: "bar_mic_show_icon",
                        keywords: "microphone mic input icon symbol indicator",
                        icon: "󰍬",
                        title: I18n.t("guide.bar.mic.show_icon.title", "Show icon"),
                        desc: I18n.t("guide.bar.mic.show_icon.desc", "Display the microphone icon")
                    },
                    {
                        key: "micShowPercent",
                        peerKey: "micShowIcon",
                        settingId: "bar_mic_show_percent",
                        keywords: "microphone mic input percentage percent level",
                        icon: "󰚥",
                        title: I18n.t("guide.bar.mic.show_percent.title", "Show percentage"),
                        desc: I18n.t("guide.bar.mic.show_percent.desc", "Display the numeric microphone volume percentage")
                    }
                ]

                SettingsRow {
                    readonly property bool hideRow: barModulesRoot.micStyle !== "circle" && barModulesRoot.micStyle !== "wave"

                    rootObj: barModulesRoot.rootObj
                    settingId: "bar_mic_line_thickness"
                    searchKeywords: "microphone mic input ring circle line thickness width stroke"
                    baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
                    icon: "󰝦"
                    title: I18n.t("guide.bar.ring_thickness.title", "Ring thickness")
                    description: I18n.t("guide.bar.ring_thickness.desc", "Width of the progress ring line")
                    visible: !hideRow
                    searchable: !hideRow
                    hiddenByConfig: hideRow

                    NumberSelector {
                        id: micLineThicknessSelector
                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                        implicitWidth: barModulesRoot.rootObj.s(140)
                        implicitHeight: barModulesRoot.rootObj.s(32)
                        from: 1
                        to: 5
                        stepSize: 0.5
                        decimals: 1
                        value: barModulesRoot.micLineThickness
                        baseColor: ThemeBackend.surface0
                        accentColor: ThemeBackend.mauve
                        buttonColor: ThemeBackend.surface1
                        buttonTextColor: ThemeBackend.text
                        textColor: ThemeBackend.text
                        subTextColor: ThemeBackend.subtext0
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        cornerRadius: ThemeBackend.borderRadius
                        fontFamily: ThemeBackend.fontFamily
                        fontPixelSize: barModulesRoot.rootObj.s(12)
                        onTriggered: barModulesRoot.setBarProp("micLineThickness", Math.round(micLineThicknessSelector.value * 10) / 10)
                    }
                }
            }
        }
        ModuleSlot {
            moduleId: "privacy"
            stage: 8
            sourceComponent: BarToggleModuleCard {
                tab: barModulesRoot
                moduleId: "privacy"
                title: I18n.t("guide.bar.modules.privacy", "Privacy indicator")
                styleSettingId: "bar_privacy_style"
                styleKeywords: "privacy camera webcam microphone mic in use recording indicator style look icon button pill"
                styleIcon: "󰕧"
                styleTitle: I18n.t("guide.bar.privacy.style.title", "Style")
                styleDescription: I18n.t("guide.bar.privacy.style.desc", "Choose the visual appearance of the privacy indicator")
            }
        }
        ModuleSlot {
            moduleId: "kb"
            stage: 9
            sourceComponent: BarToggleModuleCard {
                tab: barModulesRoot
                moduleId: "kb"
                title: I18n.t("guide.bar.modules.keyboard", "Keyboard")
                styleSettingId: "bar_kb_style"
                styleKeywords: "keyboard layout style look button text layout"
                styleIcon: "󰌌"
                styleTitle: I18n.t("guide.bar.kb.style.title", "Style")
                styleDescription: I18n.t("guide.bar.kb.style.desc", "Choose the visual appearance of the keyboard module")
                toggles: [
                    {
                        key: "kbShowIcon",
                        settingId: "bar_kb_show_icon",
                        keywords: "keyboard layout icon symbol indicator",
                        icon: "󰌌",
                        title: I18n.t("guide.bar.kb.show_icon.title", "Show icon"),
                        desc: I18n.t("guide.bar.kb.show_icon.desc", "Display the keyboard layout icon"),
                        hideOnSideBar: true
                    }
                ]
            }
        }
        ModuleSlot { moduleId: "media"; stage: 10; sourceComponent: BarMediaCard { tab: barModulesRoot } }
        ModuleSlot {
            moduleId: "weather"
            stage: 11
            sourceComponent: BarToggleModuleCard {
                tab: barModulesRoot
                moduleId: "weather"
                title: I18n.t("guide.bar.modules.weather", "Weather")
                styleSettingId: "bar_weather_style"
                styleKeywords: "weather temperature forecast style look default christmas festive snow"
                styleIcon: "󰖐"
                styleTitle: I18n.t("guide.bar.weather.style.title", "Weather style")
                styleDescription: I18n.t("guide.bar.weather.style.desc", "Choose the visual appearance of the weather module")
                toggles: [
                    {
                        key: "weatherShowIcon",
                        settingId: "bar_weather_show_icon",
                        keywords: "weather icon symbol condition sun cloud rain",
                        icon: "󰖐",
                        title: I18n.t("guide.bar.weather.show_icon.title", "Show icon"),
                        desc: I18n.t("guide.bar.weather.show_icon.desc", "Display the weather condition icon next to the temperature")
                    }
                ]
            }
        }
        ModuleSlot {
            moduleId: "prayer"
            stage: 11
            sourceComponent: BarToggleModuleCard {
                tab: barModulesRoot
                moduleId: "prayer"
                title: I18n.t("guide.bar.modules.prayer", "Prayer times")
                styleSettingId: "bar_prayer_style"
                styleKeywords: "prayer salah namaz fajr dhuhr asr maghrib isha countdown style look default minimal"
                styleIcon: "󱠧"
                styleTitle: I18n.t("guide.bar.prayer.style.title", "Prayer style")
                styleDescription: I18n.t("guide.bar.prayer.style.desc", "Choose the visual appearance of the prayer module")
            }
        }
        ModuleSlot {
            moduleId: "tray"
            stage: 12
            sourceComponent: BarToggleModuleCard {
                tab: barModulesRoot
                moduleId: "tray"
                title: I18n.t("guide.bar.modules.tray", "System tray")
                styleSettingId: "bar_tray_style"
                styleKeywords: "tray system icons apps style look default christmas festive decorations halloween spooky pumpkin"
                styleIcon: "󱊞"
                styleTitle: I18n.t("guide.bar.tray.style.title", "Tray style")
                styleDescription: I18n.t("guide.bar.tray.style.desc", "Choose the visual appearance of the system tray")
            }
        }
    }
}
