import QtQuick
import QtQuick.Layouts
import Quickshell
import "../"
import "../reusables"

Item {
    id: view
    required property var panel
    property alias nightLight: nightLightBtn
    property alias coffee: coffeeBtn

    readonly property var idleService: ShellRouter.idleService
    signal motionTick()

    component QuickActionBtn : Rectangle {
        id: qaBtn
        Layout.fillWidth: true
        Layout.fillHeight: true
        radius: view.panel.cardRadius

        property bool isActive: false
        property string iconText: ""
        property color activeColor: ThemeBackend.blue
        readonly property bool isHovered: qaMa.containsMouse
        property real customFontSize: 0
        property string customFontFamily: ""
        property string actionId: ""
        property color festiveBulbColor: Festive.gold
        property int festiveSeed: 1
        property bool festiveShowHat: false
        property bool festiveShowHolly: false

        signal leftClicked()
        signal rightClicked()

        readonly property color glassHoverTint: ThemeBackend.isLightTheme ? Qt.rgba(0, 0, 0, 0.05) : Qt.rgba(1, 1, 1, 0.08)
        readonly property color glassPressedTint: ThemeBackend.isLightTheme ? Qt.rgba(0, 0, 0, 0.11) : Qt.rgba(1, 1, 1, 0.16)

        color: ThemeBackend.liquidGlass
            ? (isActive
                ? ThemeBackend.glassAccent(activeColor, 0.86)
                : (qaBlur.active
                    ? (qaMa.pressed ? glassPressedTint : (qaMa.containsMouse ? glassHoverTint : "transparent"))
                    : (qaMa.pressed ? ThemeBackend.glassPlatterPressed : (qaMa.containsMouse ? ThemeBackend.glassPlatterHover : ThemeBackend.glassPlatter))))
            : (isActive ? activeColor : ThemeBackend.faded(qaMa.containsMouse ? ThemeBackend.surface1 : Qt.darker(ThemeBackend.surface0, 1.04)))
        border.width: ThemeBackend.liquidGlass && (isActive || !qaBlur.active) ? 1 : 0
        border.color: isActive ? Qt.rgba(1, 1, 1, ThemeBackend.isLightTheme ? 0.30 : 0.24) : ThemeBackend.glassHairline

        WallpaperBlur {
            id: qaBlur
            z: -1
            anchors.fill: parent
            radius: parent.radius
            standalone: true
            surfaceEnabled: ThemeBackend.liquidGlass && view.panel.visible && !qaBtn.isActive
        }

        Connections {
            target: view
            function onMotionTick() {
                if (ThemeBackend.liquidGlass && qaBlur.active) qaBlur.pokeTrack();
            }
        }
        Behavior on color {
            enabled: view.panel.visible
            ColorAnimation { duration: 150 }
        }

        scale: qaMa.pressed ? 0.95 : (qaMa.containsMouse ? 1.01 : 1.0)
        Behavior on scale {
            enabled: view.panel.visible
            NumberAnimation { duration: 250; easing.type: Easing.OutQuart }
        }

        Loader {
            anchors.fill: parent
            active: Festive.decorations && view.panel.visible
            sourceComponent: Component {
                Item {
                    id: qaUnder
                    anchors.fill: parent
                    enabled: false
                    readonly property bool running: view.panel.visible && visible
                    readonly property bool glowing: qaBtn.actionId === "nightlight" && qaBtn.isActive
                    readonly property bool brewing: qaBtn.actionId === "caffeine" && qaBtn.isActive

                    Rectangle {
                        anchors.fill: parent
                        radius: qaBtn.radius
                        visible: !qaBtn.isActive
                        color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, ThemeBackend.liquidGlass ? 0.08 : 0.1)
                    }

                    Rectangle {
                        id: nightHalo
                        anchors.centerIn: parent
                        property real pulse: 0
                        width: Math.min(parent.width, parent.height) * (0.62 + 0.16 * pulse)
                        height: width
                        radius: width / 2
                        visible: qaUnder.glowing
                        color: Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 1)
                        opacity: 0.18 + 0.14 * pulse

                        SequentialAnimation on pulse {
                            running: nightHalo.visible && qaUnder.running
                            loops: Animation.Infinite
                            NumberAnimation { to: 1; duration: 1100; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 0; duration: 1100; easing.type: Easing.InOutSine }
                        }
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.min(parent.width, parent.height) * 0.64
                        height: width
                        radius: width / 2
                        visible: qaUnder.brewing
                        color: Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.18)
                    }
                }
            }
        }

        Text {
            anchors.centerIn: parent
            font.family: qaBtn.customFontFamily !== "" ? qaBtn.customFontFamily : ThemeBackend.iconFont
            font.pixelSize: qaBtn.customFontSize > 0 ? qaBtn.customFontSize : view.panel.s(18)
            font.weight: qaBtn.customFontSize > 0 ? Font.Bold : Font.Normal
            color: qaBtn.isActive
                ? (ThemeBackend.liquidGlass ? ThemeBackend.glassContrastText(qaBtn.activeColor) : ThemeBackend.crust)
                : (qaMa.containsMouse ? ThemeBackend.text : ThemeBackend.subtext0)
            text: qaBtn.iconText
            Behavior on color {
                enabled: view.panel.visible
                ColorAnimation { duration: 150 }
            }
        }

        MouseArea {
            id: qaMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) qaBtn.rightClicked();
                else qaBtn.leftClicked();
            }
        }

        Loader {
            z: 3
            anchors.fill: parent
            active: Festive.decorations && view.panel.visible
            sourceComponent: Component {
                SystemPanelQuickActionChristmasDecor {
                    panel: view.panel
                    actionId: qaBtn.actionId
                    isActive: qaBtn.isActive
                    isHovered: qaBtn.isHovered
                    cornerRadius: qaBtn.radius
                    bulbColor: qaBtn.festiveBulbColor
                    seed: qaBtn.festiveSeed
                    showHat: qaBtn.festiveShowHat
                    showHolly: qaBtn.festiveShowHolly
                }
            }
        }
    }

    z: 5
    Layout.fillWidth: true
    Layout.preferredHeight: view.panel.s(73)
    Layout.maximumHeight: view.panel.s(73)
    opacity: view.panel.introQuickActions
    transform: Translate {
        x: (view.panel.isLeftAnchored ? -view.panel.rowSlideDistance : view.panel.rowSlideDistance) * (1.0 - view.panel.introQuickActions)
        onXChanged: if (ThemeBackend.liquidGlass) view.motionTick()
    }

    RowLayout {
        anchors.fill: parent
        spacing: view.panel.s(6)

        QuickActionBtn {
            id: nightLightBtn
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
                ShellRouter.toggle("settings", "display");
            }
        }

        QuickActionBtn {
            id: coffeeBtn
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

        QuickActionBtn {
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
                ShellRouter.toggle("network", "wifi");
            }
        }

        QuickActionBtn {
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
                ShellRouter.toggle("network", "bt");
            }
        }

        QuickActionBtn {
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
}
