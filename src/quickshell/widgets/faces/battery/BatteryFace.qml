import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.UPower
import "../../../reusables"
import "../../../"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent
    clip: true

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    property real minWidth: 160
    property real minHeight: 60
    property real maxWidth: 600
    property real maxHeight: 200
    property real minAspect: 1.5
    property real maxAspect: 4.5
    property bool isRound: false

    readonly property bool hasBattery: UPower.displayDevice.ready ? UPower.displayDevice.isLaptopBattery : !SystemInfo.isDesktop
    readonly property int batCapacity: (UPower.displayDevice.ready && hasBattery) ? Math.round(UPower.displayDevice.percentage * 100) : 0
    readonly property bool isCharging: hasBattery && UPower.displayDevice.ready && (UPower.displayDevice.state === UPowerDeviceState.Charging || UPower.displayDevice.state === UPowerDeviceState.FullyCharged)
    readonly property bool isActivelyCharging: isCharging && UPower.displayDevice.changeRate > 0.5

    readonly property bool christmasRunning: Festive.decorations && root.visible

    readonly property color batColorFlat: {
        if (!hasBattery) return ThemeBackend.subtext0;
        if (Festive.decorations) {
            if (isCharging) return Festive.green;
            if (batCapacity <= 20) return Festive.red;
            return Festive.blue;
        }
        if (isCharging) return ThemeBackend.green;
        if (batCapacity <= 20) return ThemeBackend.red;
        return ThemeBackend.blue;
    }

    property real animCapacity: 0
    Behavior on animCapacity {
        enabled: root.visible && !root.previewMode
        NumberAnimation { duration: 1200; easing.type: Easing.OutQuint }
    }

    onBatCapacityChanged: {
        if (root.visible && hasBattery) animCapacity = batCapacity;
    }

    Component.onCompleted: {
        if (hasBattery) animCapacity = batCapacity;
    }

    readonly property real fillLevel: hasBattery ? animCapacity / 100 : 0
    readonly property real maxWaveAmp: isCharging ? Scaler.s(10) : Scaler.s(6.5)
    readonly property real waveAmp: (fillLevel < 0.99 && fillLevel > 0.01) ? maxWaveAmp * Math.sin(fillLevel * Math.PI) : 0

    property real wavePhase: 0.8

    Timer {
        id: waveSettleTimer
        interval: root.isCharging ? 30000 : 1800
        repeat: false
        onTriggered: {
            if (!root.isActivelyCharging) waveAnimation.stop();
        }
    }

    NumberAnimation {
        id: waveAnimation
        target: root
        property: "wavePhase"
        from: 0
        to: Math.PI * 2
        duration: root.isCharging ? 1200 : 2200
        loops: Animation.Infinite
        running: root.visible && !root.previewMode && root.hasBattery && root.fillLevel > 0.0 && root.fillLevel < 1.0 && root.isActivelyCharging
    }

    onAnimCapacityChanged: {
        if (root.visible && !root.previewMode && root.hasBattery && root.fillLevel > 0.0 && root.fillLevel < 1.0) {
            if (!waveAnimation.running) waveAnimation.start();
            if (!root.isActivelyCharging) waveSettleTimer.restart();
        }
    }

    onVisibleChanged: {
        if (!visible) {
            waveAnimation.stop();
            waveSettleTimer.stop();
        } else {
            if (hasBattery && animCapacity !== batCapacity) animCapacity = batCapacity;
            if (!root.previewMode && isActivelyCharging && hasBattery && fillLevel > 0.0 && fillLevel < 1.0) {
                waveAnimation.start();
            }
        }
    }

    onIsChargingChanged: {
        if (root.previewMode) return;
        if (isCharging && visible && hasBattery && fillLevel > 0.0 && fillLevel < 1.0) {
            waveAnimation.start();
            waveSettleTimer.restart();
        } else if (!isCharging) {
            waveSettleTimer.restart();
        }
    }

    readonly property string timeString: {
        if (!hasBattery) return I18n.t("syspanel.battery.not_found", "No battery found");
        if (!UPower.displayDevice.ready) return I18n.t("lock.unknown", "Unknown");
        if (UPower.displayDevice.state === UPowerDeviceState.FullyCharged) return I18n.t("syspanel.battery.fully_charged");
        let secs = isCharging ? UPower.displayDevice.timeToFull : UPower.displayDevice.timeToEmpty;
        let h = Math.floor(secs / 3600);
        let m = Math.round((secs % 3600) / 60);
        if (UPower.displayDevice.state === UPowerDeviceState.Charging) {
            if (h === 0 && m === 0) return I18n.t("syspanel.battery.charging");
            return I18n.t("syspanel.battery.charging_time", { hours: h, mins: m });
        }
        if (h === 0 && m === 0) return I18n.t("syspanel.battery.discharging");
        return I18n.t("syspanel.battery.left_time", { hours: h, mins: m });
    }

    Rectangle {
        id: bgContainer
        anchors.fill: parent
        color: Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity * root.surfaceOpacity)
        radius: ThemeBackend.borderRadius
        clip: true

        WallpaperBlur {
            z: -1
            opacity: root.surfaceOpacity
            anchors.fill: parent
            radius: parent.radius
        }

        FluidWave {
            id: waveCanvas
            anchors.fill: parent
            visible: root.visible && root.hasBattery && root.fillLevel > 0.001
            radius: bgContainer.radius
            fillLevel: root.fillLevel
            waveAmp: (root.fillLevel < 0.99 && root.waveAmp > 0) ? Math.min(root.waveAmp, Math.min(width * root.fillLevel, width * (1.0 - root.fillLevel))) : 0
            phase: root.wavePhase
            vertical: 0.0
            color1: root.batColorFlat
            color2: root.batColorFlat
        }

        Loader {
            active: Festive.decorations && root.hasBattery && root.fillLevel > 0.001
            anchors.fill: parent
            sourceComponent: FestivePillCandy {
                u: Math.max(0.55, Math.min(width, height) / 90)
                radius: bgContainer.radius
                fillRatio: root.fillLevel
                vertical: false
                marching: root.christmasRunning && root.isActivelyCharging
                colorA: Festive.red
                colorB: Festive.cream
                opacity: ThemeBackend.liquidGlass ? 0.16 : 0.22
                enabled: false
            }
        }

        component BatteryContent : Item {
            id: bRoot
            property color contentTextColor: ThemeBackend.text
            property color iconColor: root.batColorFlat

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Scaler.s(16)
                anchors.rightMargin: Scaler.s(16)
                spacing: Scaler.s(14)

                Text {
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: Math.max(Scaler.s(22), Math.min(Scaler.s(36), root.height * 0.36))
                    color: bRoot.iconColor
                    text: {
                        if (!root.hasBattery) return "󰂎";
                        if (root.isCharging) return "󰂄";
                        if (root.batCapacity > 80) return "󰁹";
                        if (root.batCapacity > 60) return "󰂀";
                        if (root.batCapacity > 40) return "󰁾";
                        if (root.batCapacity > 20) return "󰁼";
                        return "󰂃";
                    }
                    Layout.alignment: Qt.AlignVCenter
                }

                ColumnLayout {
                    spacing: Scaler.s(2)
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter

                    Text {
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Black
                        font.pixelSize: Math.max(Scaler.s(14), Math.min(Scaler.s(24), root.height * 0.26))
                        color: bRoot.contentTextColor
                        text: root.hasBattery ? (Math.round(root.animCapacity) + "%") : I18n.t("syspanel.battery.not_found", "No battery found")
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Bold
                        font.pixelSize: Math.max(Scaler.s(9), Math.min(Scaler.s(12), root.height * 0.13))
                        color: bRoot.contentTextColor === ThemeBackend.crust ? Qt.alpha(ThemeBackend.crust, 0.85) : (root.isCharging ? (Festive.decorations ? Festive.green : ThemeBackend.green) : ThemeBackend.subtext0)
                        text: root.hasBattery ? root.timeString : "AC power connected"
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                }
            }
        }

        BatteryContent {
            anchors.fill: parent
            contentTextColor: ThemeBackend.text
            iconColor: root.batColorFlat
        }

        WaveClip {
            anchors.fill: parent
            visible: root.hasBattery
            radius: bgContainer.radius
            fillLevel: root.fillLevel
            waveAmp: waveCanvas.waveAmp
            phase: root.wavePhase

            BatteryContent {
                width: bgContainer.width
                height: bgContainer.height
                contentTextColor: ThemeBackend.crust
                iconColor: ThemeBackend.crust
            }
        }

        Loader {
            active: Festive.decorations
            anchors.fill: parent
            z: 10
            sourceComponent: BatteryChristmasDecor {
                running: root.christmasRunning
                cardRadius: bgContainer.radius
            }
        }
    }
}
