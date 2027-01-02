import QtQuick
import QtQuick.Layouts
import "../"

Item {
    id: view
    required property var panel
    property alias nightLight: nightLightBtn
    property alias coffee: coffeeBtn

    readonly property var idleService: ShellRouter.idleService

    z: 5
    Layout.fillWidth: true
    Layout.preferredHeight: rows.implicitHeight
    Layout.maximumHeight: rows.implicitHeight
    opacity: view.panel.introQuickActions
    transform: Translate { x: (view.panel.isLeftAnchored ? -view.panel.rowSlideDistance : view.panel.rowSlideDistance) * (1.0 - view.panel.introQuickActions) }

    PluginParts {
        id: pluginToggles
        place: "system.toggle"
        shown: view.panel.visible
    }

    ColumnLayout {
        id: rows
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: view.panel.s(6)

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: view.panel.s(73)
            spacing: view.panel.s(6)

            SystemPanelQuickActionButton {
                id: nightLightBtn
                panel: view.panel
                actionId: "nightlight"
                festiveBulbColor: Festive.gold
                festiveSeed: 3
                festiveShowHat: true
                iconText: "󰖔"
                activeColor: ThemeBackend.peach
                isActive: Gamma.anyEnabled

                onLeftClicked: {
                    Sounds.playSfx("system/quick_click.wav");
                    Gamma.toggleAll();
                }

                onRightClicked: {
                    ShellRouter.toggle("settings", "display", ShellRouter.masterWindow.screen);
                }
            }

            SystemPanelQuickActionButton {
                id: coffeeBtn
                panel: view.panel
                actionId: "caffeine"
                festiveBulbColor: Festive.green
                festiveSeed: 7
                activeColor: Qt.tint(ThemeBackend.peach, "#5c3016")

                isActive: view.idleService ? view.idleService.caffeineActive : false
                readonly property double coffeeEndTime: view.idleService ? view.idleService.caffeineEndTime : 0
                readonly property int remainingSeconds: view.idleService ? view.idleService.caffeineSecondsLeft : 0

                readonly property string remainingTimeString: {
                    if (isActive && coffeeEndTime <= 0) return "∞";
                    let secs = remainingSeconds;
                    if (secs <= 0) return "< 1m";
                    let h = Math.floor(secs / 3600);
                    let m = Math.floor((secs % 3600) / 60);
                    if (h > 0) {
                        return h + "h " + (m < 10 ? "0" + m : m) + "m";
                    }
                    return Math.max(1, m) + "m";
                }

                iconText: (isActive && isHovered) ? remainingTimeString : "󰅶"
                customFontSize: (isActive && isHovered) ? view.panel.s(12) : 0
                customFontFamily: (isActive && isHovered) ? ThemeBackend.fontFamily : ""

                onLeftClicked: {
                    Sounds.playSfx("system/quick_click.wav");
                    if (view.idleService) view.idleService.toggleCaffeine();
                }

                onRightClicked: {
                    Sounds.playSfx("system/quick_click.wav");
                    if (view.idleService) view.idleService.increaseCaffeine(60);
                }
            }

            SystemPanelQuickActionButton {
                panel: view.panel
                actionId: "wifi"
                festiveBulbColor: Festive.blue
                festiveSeed: 11
                iconText: isActive ? "󰤨" : "󰤮"
                activeColor: ThemeBackend.blue
                isActive: Connectivity.wifiEnabled
                onLeftClicked: {
                    Sounds.playSfx("system/quick_click.wav");
                    Connectivity.setWifiEnabled(!Connectivity.wifiEnabled);
                }
                onRightClicked: {
                    ShellRouter.toggle("network", "wifi", ShellRouter.masterWindow.screen);
                }
            }

            SystemPanelQuickActionButton {
                panel: view.panel
                actionId: "bluetooth"
                festiveBulbColor: Festive.gold
                festiveSeed: 23
                iconText: isActive ? "󰂯" : "󰂲"
                activeColor: ThemeBackend.mauve
                isActive: Connectivity.bluetoothEnabled
                onLeftClicked: {
                    Sounds.playSfx("system/quick_click.wav");
                    Connectivity.setBluetoothEnabled(!Connectivity.bluetoothEnabled);
                }
                onRightClicked: {
                    ShellRouter.toggle("network", "bt", ShellRouter.masterWindow.screen);
                }
            }

            SystemPanelQuickActionButton {
                panel: view.panel
                actionId: "airplane"
                festiveBulbColor: Festive.red
                festiveSeed: 31
                festiveShowHolly: true
                iconText: "󰀝"
                activeColor: ThemeBackend.red
                isActive: Connectivity.airplaneMode
                onLeftClicked: {
                    Sounds.playSfx("system/quick_click.wav");
                    Connectivity.toggleAirplaneMode();
                }
            }
        }

        Repeater {
            model: Math.ceil(pluginToggles.ready.length / 5)

            RowLayout {
                id: pluginRow

                required property int index
                readonly property var toggles: pluginToggles.ready.slice(index * 5, index * 5 + 5)

                Layout.fillWidth: true
                Layout.preferredHeight: view.panel.s(46)
                spacing: view.panel.s(6)

                Repeater {
                    model: pluginRow.toggles

                    SystemPanelQuickActionButton {
                        required property var modelData
                        required property int index
                        readonly property var toggle: modelData.item
                        readonly property bool showsText: isHovered && toggle.text !== ""

                        panel: view.panel
                        festiveBulbColor: [Festive.gold, Festive.green, Festive.blue, Festive.red][index % 4]
                        festiveSeed: 41 + index * 6
                        isActive: toggle.checked
                        activeColor: toggle.color
                        iconText: showsText ? toggle.text : (toggle.icon !== "" ? toggle.icon : modelData.entry.icon)
                        customFontSize: showsText ? view.panel.s(12) : 0
                        customFontFamily: showsText ? ThemeBackend.fontFamily : ""
                        label: showsText || pluginRow.toggles.length > 2 ? "" : modelData.entry.name

                        onLeftClicked: {
                            Sounds.playSfx("system/quick_click.wav");
                            toggle.clicked();
                        }
                        onRightClicked: toggle.rightClicked()
                    }
                }
            }
        }
    }
}
