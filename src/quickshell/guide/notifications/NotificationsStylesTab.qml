import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../"
import "../../"
import "../../reusables"
import "../../reusables/guide"
import "../plugins"

GuideTab {
    id: stylesTabRoot
    wide: true

    readonly property var typeOrder: ["default", "screenshot", "weather", "battery", "update"]
    readonly property var typeInfo: ({
        "default": { icon: "󰂚", name: I18n.t("guide.notifications.style.tab.default", "Regular") },
        "screenshot": { icon: "󰄀", name: I18n.t("guide.notifications.style.tab.screenshot", "Screenshot") },
        "weather": { icon: "󰖕", name: I18n.t("guide.notifications.style.tab.weather", "Weather") },
        "battery": { icon: "󰁹", name: I18n.t("guide.notifications.style.tab.battery", "Battery") },
        "update": { icon: "󰚰", name: I18n.t("guide.notifications.style.tab.update", "Update") }
    })
    property string selectedType: "default"
    property bool selectionRestored: false
    property string crawlingType: ""
    property int _crawlIdx: 0

    function crawlStep() {
        while (_crawlIdx < typeOrder.length) {
            let id = typeOrder[_crawlIdx++];
            if (id === selectedType) continue;
            crawlingType = id;
            return true;
        }
        crawlingType = "";
        _crawlIdx = 0;
        return false;
    }

    Connections {
        target: stylesTabRoot.rootObj || null
        ignoreUnknownSignals: true
        function onHighlightTokenChanged() {
            let sid = stylesTabRoot.rootObj ? String(stylesTabRoot.rootObj.highlightedSettingId || "") : "";
            if (sid.indexOf("notifications_") === 0 && sid.endsWith("_style")) {
                let tid = sid.slice(14, sid.length - 6);
                if (stylesTabRoot.typeOrder.indexOf(tid) !== -1 && tid !== stylesTabRoot.selectedType) {
                    stylesTabRoot.selectType(tid);
                }
            }
        }
    }

    function selectType(id) {
        if (selectedType === id) return;
        selectedType = id;
        stylesFlick.contentY = 0;
        selectedTypeFile.setText(id + "\n");
    }

    function handleHorizontalKey(dir) {
        const n = typeOrder.length;
        const i = typeOrder.indexOf(selectedType);
        selectType(typeOrder[(i + dir + n) % n]);
        return true;
    }

    FileView {
        id: selectedTypeFile
        path: Caching.getCacheDir("guide") + "/notification_style_type.txt"
        blockLoading: true
        printErrors: false
    }

    Component.onCompleted: {
        const id = selectedTypeFile.text().trim();
        if (typeOrder.indexOf(id) !== -1) selectedType = id;
        selectionRestored = true;
    }

    component StyleSlot: Loader {
        id: slot
        required property string typeId
        readonly property bool isGroupSubWrapper: true
        readonly property var ownerGroup: slot
        readonly property bool isOpen: stylesTabRoot.selectedType === typeId
        function holdOpen() { stylesTabRoot.selectType(typeId); }
        function releaseOpen() {}
        Layout.fillWidth: true
        visible: isOpen
        active: isOpen || stylesTabRoot.crawlingType === typeId
    }

    function inView(item) {
        if (!item || !item.visible || !visible) return false;
        void stylesFlick.contentY;
        void stylesFlick.contentHeight;
        void stylesFlick.height;
        void item.y;
        void item.height;
        const top = item.mapToItem(stylesFlick.contentItem, 0, 0).y;
        const margin = stylesFlick.height * 0.5;
        return top + item.height > stylesFlick.contentY - margin && top < stylesFlick.contentY + stylesFlick.height + margin;
    }

    ConfigSection {
        id: notifCfg
        section: "notifications"
        defaults: ({
            "defaultStyle": "classic",
            "screenshotStyle": "classic",
            "weatherStyle": "classic",
            "batteryStyle": "classic",
            "updateStyle": "classic"
        })
    }

    function styleOf(typeId) {
        let v = notifCfg.values[typeId + "Style"];
        return v ? String(v) : "classic";
    }

    function setStyle(typeId, styleId) {
        notifCfg.set(typeId + "Style", styleId);
    }

    readonly property string sampleImage: {
        let paths = Wallpaper.screenWallpaperPaths || {};
        for (let k in paths) {
            let p = String(paths[k] || "");
            if (/\.(png|jpe?g|webp|bmp)$/i.test(p)) return p;
        }
        return Caching.serpantinumDir ? Caching.serpantinumDir + "/assets/logo-pixel.png" : "";
    }

    onVisibleChanged: if (!visible) notifCfg.flush()

    Rectangle {
        id: typeHeader
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: rootObj.s(8)
        anchors.leftMargin: rootObj.s(8)
        anchors.rightMargin: rootObj.s(8)
        implicitHeight: typeChips.implicitHeight + rootObj.s(16)
        radius: ThemeBackend.borderRadius
        color: ThemeBackend.liquidGlass ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)
        clip: true

        GlassFill {
            anchors.fill: parent
            allowed: stylesTabRoot.visible
            radius: parent.radius
            tintColor: Qt.alpha(ThemeBackend.surface0, 0.4)
            tintAmount: 0.25
        }

        Flow {
            id: typeChips
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: rootObj.s(8)
            layoutDirection: I18n.layoutDirection
            spacing: rootObj.s(6)

            Repeater {
                model: stylesTabRoot.selectionRestored ? stylesTabRoot.typeOrder : []
                delegate: ClickButton {
                    required property string modelData
                    readonly property bool selected: stylesTabRoot.selectedType === modelData
                    readonly property var info: stylesTabRoot.typeInfo[modelData]

                    height: rootObj.s(30)
                    cornerRadius: ThemeBackend.borderRadius
                    horizontalPadding: rootObj.s(10)
                    buttonIcon: info.icon
                    buttonText: info.name
                    iconFontSize: rootObj.s(14)
                    textFontSize: rootObj.s(12)
                    accentColor: selected ? ThemeBackend.mauve : ThemeBackend.surface0
                    textColor: selected ? ThemeBackend.crust : ThemeBackend.text
                    onClicked: stylesTabRoot.selectType(modelData)
                }
            }
        }
    }

    GuideScrollView {
        id: stylesFlick
        rootObj: stylesTabRoot.rootObj
        spacing: rootObj.s(12)
        anchors.topMargin: typeHeader.y + typeHeader.height + rootObj.s(10)

        StyleSlot {
            typeId: "default"
            sourceComponent: SettingsBlob {
                NotificationsStyleSection {
                    tab: stylesTabRoot
                    typeId: "default"
                    faceFile: "Default.qml"
                    searchKeywords: "notifications style look appearance theme card regular default classic material you expressive christmas festive holiday"
                    icon: "󰂚"
                    title: I18n.t("guide.notifications.style.default.title", "Regular notifications")
                    description: I18n.t("guide.notifications.style.default.desc", "Choose the look of regular app notifications")
                    sampleModel: ({
                        summary: I18n.t("guide.notifications.style.preview_summary", "New message"),
                        body: I18n.t("guide.notifications.style.preview_body", "Let's grab a coffee later today"),
                        appName: "Serpantinum",
                        urgency: 1,
                        timestamp: Date.now(),
                        read: true
                    })
                }
            }
        }

        StyleSlot {
            typeId: "screenshot"
            sourceComponent: SettingsBlob {
                NotificationsStyleSection {
                    tab: stylesTabRoot
                    typeId: "screenshot"
                    faceFile: "Screenshot.qml"
                    searchKeywords: "notifications style screenshot capture screen look appearance material christmas"
                    icon: "󰄀"
                    title: I18n.t("guide.notifications.style.screenshot.title", "Screenshot notifications")
                    description: I18n.t("guide.notifications.style.screenshot.desc", "Choose the look of notifications for saved screenshots")
                    sampleModel: ({
                        summary: I18n.t("notifications.types.screenshot.fallback_summary", "Captured screen"),
                        body: "",
                        appName: "Screenshot",
                        image: stylesTabRoot.sampleImage,
                        urgency: 1,
                        timestamp: Date.now(),
                        read: true
                    })
                }
            }
        }

        StyleSlot {
            typeId: "weather"
            sourceComponent: SettingsBlob {
                NotificationsStyleSection {
                    tab: stylesTabRoot
                    typeId: "weather"
                    faceFile: "Weather.qml"
                    searchKeywords: "notifications style weather forecast rain alert look appearance material christmas"
                    icon: "󰖕"
                    title: I18n.t("guide.notifications.style.weather.title", "Weather notifications")
                    description: I18n.t("guide.notifications.style.weather.desc", "Choose the look of weather alerts and forecasts")
                    sampleModel: ({
                        summary: I18n.t("guide.notifications.style.preview_weather_summary", "Heavy rain soon"),
                        body: I18n.t("guide.notifications.style.preview_weather_body", "Rain starts in about 20 minutes"),
                        appName: "Weather",
                        image: "weather-kind-heavy_rain",
                        urgency: 1,
                        timestamp: Date.now(),
                        read: true
                    })
                }
            }
        }

        StyleSlot {
            typeId: "battery"
            sourceComponent: SettingsBlob {
                NotificationsStyleSection {
                    tab: stylesTabRoot
                    typeId: "battery"
                    faceFile: "Battery.qml"
                    searchKeywords: "notifications style battery power low charge look appearance material christmas"
                    icon: "󰁹"
                    title: I18n.t("guide.notifications.style.battery.title", "Battery notifications")
                    description: I18n.t("guide.notifications.style.battery.desc", "Choose the look of battery warnings")
                    sampleModel: ({
                        summary: I18n.t("guide.notifications.style.preview_battery_summary", "Battery low"),
                        body: I18n.t("guide.notifications.style.preview_battery_body", "15% remaining"),
                        appName: "System",
                        image: "battery-kind-low",
                        urgency: 1,
                        timestamp: Date.now(),
                        read: true
                    })
                }
            }
        }

        StyleSlot {
            typeId: "update"
            sourceComponent: SettingsBlob {
                NotificationsStyleSection {
                    tab: stylesTabRoot
                    typeId: "update"
                    faceFile: "Update.qml"
                    searchKeywords: "notifications style update upgrade new version look appearance material christmas"
                    icon: "󰚰"
                    title: I18n.t("guide.notifications.style.update.title", "Update notifications")
                    description: I18n.t("guide.notifications.style.update.desc", "Choose the look of Serpantinum update notices")
                    sampleModel: ({
                        summary: I18n.t("guide.notifications.style.preview_update_summary", "Update available"),
                        body: I18n.t("guide.notifications.style.preview_update_body", "A new version of Serpantinum is ready"),
                        appName: "Serpantinum updater",
                        urgency: 1,
                        timestamp: Date.now(),
                        read: true
                    })
                }
            }
        }

        PluginCards { page: "notification-styles"; tab: stylesTabRoot }
    }
}
