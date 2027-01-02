import QtQuick
import QtQuick.Window
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import "../"
import "../reusables"
import "../bar/faces/christmas"

HostedPanel {
    id: root
    enabled: visible

    readonly property string barPosition: SurfaceRegistry.barPosition
    readonly property bool isLeftAnchored: barPosition === "right"
    readonly property real slideDistance: sidebarPanel.width > 0 ? sidebarPanel.width : root.s(420)
    readonly property real rowSlideDistance: root.s(36)

    readonly property bool isDesktop: SysData.isDesktop

    readonly property real boxRadius: Math.min(ThemeBackend.borderRadius, root.s(20))
    readonly property real cardRadius: Math.min(ThemeBackend.borderRadius, root.s(14))

    readonly property color briColor: Qt.lighter(ThemeBackend.mauve, 1.1)
    readonly property color volColor: Qt.lighter(ThemeBackend.sapphire, 1.5)
    readonly property color profileColor: Qt.lighter(ThemeBackend.blue, 1.55)
    readonly property int batCapacity: SysData.batteryCapacity
    readonly property bool isCharging: SysData.isCharging
    readonly property string batStatus: SysData.batteryStatus

    readonly property int batHours: {
        if (!UPower.displayDevice.ready) return 0;
        let secs = isCharging ? UPower.displayDevice.timeToFull : UPower.displayDevice.timeToEmpty;
        return Math.floor(secs / 3600);
    }

    readonly property int batMins: {
        if (!UPower.displayDevice.ready) return 0;
        let secs = isCharging ? UPower.displayDevice.timeToFull : UPower.displayDevice.timeToEmpty;
        return Math.round((secs % 3600) / 60);
    }

    readonly property string batTimeLabel: {
        if (!UPower.displayDevice.ready || (batHours === 0 && batMins === 0) || batCapacity === 100) return "";
        if (UPower.displayDevice.state === UPowerDeviceState.Charging) return I18n.t("syspanel.battery.until_full");
        if (UPower.displayDevice.state === UPowerDeviceState.Discharging) return I18n.t("syspanel.battery.remaining");
        return "";
    }

    readonly property string powerProfile: {
        switch (PowerProfiles.profile) {
            case PowerProfile.Performance: return "performance";
            case PowerProfile.PowerSaver: return "power-saver";
            default: return "balanced";
        }
    }

    readonly property real sysVolume: Audio.sinkVolumePercent
    readonly property bool sysMuted: Audio.sinkMuted
    readonly property real sysBrightness: Brightness.value
    readonly property bool wifiRadioEnabled: Connectivity.wifiEnabled
    readonly property bool btRadioEnabled: Connectivity.bluetoothEnabled
    readonly property bool usesDdcBrightness: Brightness.isDdc

    property bool isDraggingVol: false
    property bool isDraggingBri: false
    property bool _destroyed: false

    property bool canHibernate: false

    readonly property color batColorFlat: {
        if (!UPower.displayDevice.ready) return ThemeBackend.blue;
        if (isCharging) return ThemeBackend.green;
        if (batCapacity <= 20) return ThemeBackend.red;
        return ThemeBackend.blue;
    }

    property real animCapacity: 0
    Behavior on animCapacity {
        enabled: root.visible
        NumberAnimation { duration: 1200; easing.type: Easing.OutQuint }
    }

    onBatCapacityChanged: {
        if (root.visible) {
            animCapacity = batCapacity;
        }
    }

    onSysVolumeChanged: {
        if (root.visible && slidersBox.volumeSlider && !root.isDraggingVol && slidersBox.volumeSlider.value !== sysVolume) {
            slidersBox.volumeSlider.value = sysVolume;
        }
    }

    onSysBrightnessChanged: {
        if (root.visible && slidersBox.brightnessSlider && !root.isDraggingBri && slidersBox.brightnessSlider.value !== sysBrightness) {
            slidersBox.brightnessSlider.value = sysBrightness;
        }
    }

    Process {
        id: hibernateCheck
        running: false
        command: ["serpantinum-core", "system", "can-hibernate"]
        stdout: StdioCollector {
            onStreamFinished: {
                let out = this.text.trim();
                root.canHibernate = (out === "yes");
            }
        }
    }

    property real introContent: 0.0
    property real introTop: 0.0
    property real introSliders: 0.0
    property real introQuickActions: 0.0
    property real introNotifs: 0.0
    property real introActions: 0.0
    property real introCore: 0.0

    function resetAndPlayIntro() {
        introContent = 0.0;
        introTop = 0.0;
        introSliders = 0.0;
        introQuickActions = 0.0;
        introNotifs = 0.0;
        introActions = 0.0;
        introCore = 0.0;
        closeSequence.stop();
        startupSequence.restart();
    }

    onVisibleChanged: {
        NotificationManager.sysPanelOpen = visible;
        if (visible) {
            root.scheduleFocus();
            resetAndPlayIntro();

            animCapacity = batCapacity;

            if (slidersBox.volumeSlider && !root.isDraggingVol) {
                slidersBox.volumeSlider.value = root.sysVolume;
            }

            if (slidersBox.brightnessSlider && !root.isDraggingBri) {
                slidersBox.brightnessSlider.value = root.sysBrightness;
            }

            if (!Brightness.isBacklight) {
                Brightness.refresh();
                briPollerTimer.interval = 10000;
                briPollerTimer.restart();
            }
        } else {
            root.stopFocusTimer();
            briPollerTimer.stop();
            startupSequence.stop();
            closeSequence.stop();
            Qt.callLater(function() {
                if (!root._destroyed && !root.visible) gc();
            });
        }
    }

    Component.onCompleted: {
        hibernateCheck.running = true;
        if (visible) {
            NotificationManager.sysPanelOpen = true;
            resetAndPlayIntro();
            root.scheduleFocus();
            if (!Brightness.isBacklight) {
                Brightness.refresh();
                briPollerTimer.interval = 10000;
                briPollerTimer.restart();
            }
            animCapacity = batCapacity;
        }
    }

    Component.onDestruction: {
        root._destroyed = true;
        NotificationManager.sysPanelOpen = false;
        briPollerTimer.stop();
    }

    Timer {
        id: briPollerTimer
        interval: 10000
        repeat: true
        onTriggered: {
            if (root.visible && root.usesDdcBrightness && !root.isDraggingBri) {
                Brightness.refresh();
            }
        }
    }

    ParallelAnimation {
        id: startupSequence
        NumberAnimation { target: root; property: "introContent"; to: 1.0; duration: 250; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "introTop"; from: 0; to: 1.0; duration: 250; easing.type: Easing.OutCubic }

        SequentialAnimation {
            PauseAnimation { duration: 30 }
            NumberAnimation { target: root; property: "introSliders"; from: 0; to: 1.0; duration: 250; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: 55 }
            NumberAnimation { target: root; property: "introQuickActions"; from: 0; to: 1.0; duration: 250; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: 80 }
            NumberAnimation { target: root; property: "introNotifs"; from: 0; to: 1.0; duration: 330; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: 105 }
            NumberAnimation { target: root; property: "introActions"; from: 0; to: 1.0; duration: 330; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: 130 }
            NumberAnimation { target: root; property: "introCore"; from: 0; to: 1.0; duration: 340; easing.type: Easing.OutCubic }
        }
    }

    property alias closeAnim: closeSequence

    function startExit(onFinished) {
        startupSequence.stop();
        exitCallback = onFinished;
        closeSequence.restart();
    }

    SequentialAnimation {
        id: closeSequence
        ParallelAnimation {
            NumberAnimation { target: root; property: "introContent"; to: 0.0; duration: 250; easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "introTop"; to: 0.0; duration: 250; easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "introSliders"; to: 0.0; duration: 250; easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "introQuickActions"; to: 0.0; duration: 250; easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "introNotifs"; to: 0.0; duration: 250; easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "introActions"; to: 0.0; duration: 250; easing.type: Easing.InCubic }
            NumberAnimation { target: root; property: "introCore"; to: 0.0; duration: 250; easing.type: Easing.InCubic }
        }
        ScriptAction {
            script: root.finishExit()
        }
    }

    component BatteryContent : Item {
        id: bRoot
        property color contentTextColor: ThemeBackend.text
        property color iconColor: root.batColorFlat
        property bool glass: false
        property bool festive: false
        property color festiveHalo: "transparent"

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: root.s(20)
            anchors.rightMargin: root.s(20)
            spacing: root.s(16)

            Text {
                font.family: ThemeBackend.iconFont
                font.pixelSize: root.s(32)
                color: bRoot.iconColor
                style: bRoot.festive ? Text.Outline : Text.Normal
                styleColor: bRoot.festiveHalo
                text: SysData.batteryIcon
                Behavior on color {
                    enabled: root.visible
                    ColorAnimation { duration: 400 }
                }
                Layout.alignment: Qt.AlignVCenter
            }

            ColumnLayout {
                spacing: root.s(2)
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter

                Text {
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.Black
                    font.pixelSize: root.s(20)
                    color: bRoot.contentTextColor
                    style: bRoot.festive ? Text.Outline : Text.Normal
                    styleColor: bRoot.festiveHalo
                    text: Math.round(root.animCapacity) + "%"
                    Behavior on color {
                        enabled: root.visible
                        ColorAnimation { duration: 400 }
                    }
                }

                Text {
                    property string timeString: {
                        if (root.batStatus === "Fully Charged") return I18n.t("syspanel.battery.fully_charged");
                        if (root.batStatus === "Charging") {
                            if (root.batHours === 0 && root.batMins === 0) return I18n.t("syspanel.battery.charging");
                            return I18n.t("syspanel.battery.charging_time", { hours: root.batHours, mins: root.batMins });
                        }
                        if (root.batHours === 0 && root.batMins === 0) return I18n.t("syspanel.battery.discharging");
                        return I18n.t("syspanel.battery.left_time", { hours: root.batHours, mins: root.batMins });
                    }

                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.Bold
                    font.pixelSize: root.s(10)
                    color: bRoot.festive ? Qt.alpha(bRoot.contentTextColor, 0.9) : (bRoot.glass ? Qt.alpha(bRoot.contentTextColor, 0.75) : (bRoot.contentTextColor === ThemeBackend.crust ? Qt.alpha(ThemeBackend.crust, 0.85) : (root.isCharging ? ThemeBackend.green : ThemeBackend.subtext0)))
                    style: bRoot.festive ? Text.Outline : Text.Normal
                    styleColor: bRoot.festiveHalo
                    text: timeString
                    Behavior on color {
                        enabled: root.visible
                        ColorAnimation { duration: 250 }
                    }
                }
            }

            Item { Layout.fillWidth: true }
        }
    }

    Rectangle {
        id: sidebarPanel
        readonly property Item glassBackdropItem: sidebarBlur
        readonly property Item glassWallpaperProvider: wallpaperProvider
        anchors.fill: parent
        color: Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity)
        radius: Math.min(ThemeBackend.borderRadius, root.s(28))
        topLeftRadius: root.isLeftAnchored ? 0 : radius
        bottomLeftRadius: root.isLeftAnchored ? 0 : radius
        topRightRadius: root.isLeftAnchored ? radius : 0
        bottomRightRadius: root.isLeftAnchored ? radius : 0
        clip: true
        opacity: root.introContent

        WallpaperLayerProvider {
            id: wallpaperProvider
            hostScreen: QsWindow.window ? QsWindow.window.screen : null
            active: root.visible
        }

        WallpaperBlur {
            id: sidebarBlur
            z: -1
            anchors.fill: parent
            surfaceEnabled: root.visible
            topLeftRadius: parent.topLeftRadius
            topRightRadius: parent.topRightRadius
            bottomLeftRadius: parent.bottomLeftRadius
            bottomRightRadius: parent.bottomRightRadius
        }
        transform: Translate { x: (root.isLeftAnchored ? -root.slideDistance : root.slideDistance) * (1.0 - root.introContent) }

        Loader {
            z: 0
            anchors.fill: parent
            active: Festive.decorations && root.visible
            sourceComponent: Component {
                SystemPanelChristmasUnder {
                    panel: root
                    sidebar: sidebarPanel
                }
            }
        }

        Item {
            z: 1
            anchors.fill: parent

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.s(8)
                spacing: root.s(5)

                Rectangle {
                    id: userBox
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.s(54)
                    Layout.maximumHeight: root.s(54)
                    radius: root.boxRadius
                    color: userGlass.active ? "transparent" : ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.04))
                    opacity: root.introTop
                    transform: Translate { x: (root.isLeftAnchored ? -root.rowSlideDistance : root.rowSlideDistance) * (1.0 - root.introTop) }

                    GlassFill {
                        id: userGlass
                        anchors.fill: parent
                        radius: parent.radius
                        tintColor: ThemeBackend.surface0
                        tintAmount: 0.3
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.margins: root.s(10)
                        spacing: root.s(10)

                        ImageBox {
                            Layout.alignment: Qt.AlignTop
                            Layout.preferredWidth: root.s(34)
                            Layout.preferredHeight: root.s(34)
                            size: root.s(34)
                            cornerRadius: root.s(8)
                            imageRadius: root.s(8)
                            source: Caching.fileUrl(SystemInfo.avatarPath)
                            backgroundColor: SystemInfo.avatarPath === "" ? ThemeBackend.surface1 : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: ""
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: root.s(18)
                                color: ThemeBackend.text
                                visible: SystemInfo.avatarPath === ""
                            }

                            Loader {
                                z: 5
                                anchors.fill: parent
                                active: Festive.decorations && root.visible
                                sourceComponent: Component {
                                    Item {
                                        id: avatarHatWrap
                                        anchors.fill: parent
                                        enabled: false
                                        transform: Scale {
                                            origin.x: avatarHatWrap.width / 2
                                            xScale: I18n.rtl ? -1 : 1
                                        }

                                        SantaHat {
                                            u: root.s(0.68)
                                            swaying: root.visible && visible
                                            baseRotation: 14
                                            x: avatarHatWrap.width * 0.12
                                            y: -height * 0.54
                                        }
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                            Layout.alignment: Qt.AlignTop
                            Layout.fillWidth: true
                            Layout.maximumWidth: implicitWidth
                            spacing: 0

                            Text {
                                Layout.fillWidth: true
                                text: SystemInfo.username !== "" ? SystemInfo.username : I18n.t("syspanel.user.default_name")
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Black
                                font.pixelSize: root.s(15)
                                color: ThemeBackend.text
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                text: SystemInfo.osName !== "" ? SystemInfo.osName : I18n.t("syspanel.user.default_os")
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.Medium
                                font.pixelSize: root.s(10)
                                color: ThemeBackend.subtext0
                                elide: Text.ElideRight
                            }
                        }

                        Item { Layout.fillWidth: true }

                        Repeater {
                            model: PluginManager.additionsFor("system.header").slice(0, 4)

                            IconButton {
                                required property var modelData

                                Layout.alignment: Qt.AlignTop
                                size: root.s(34)
                                cornerRadius: root.s(12)
                                buttonIcon: modelData.icon
                                iconFontSize: root.s(14)
                                accentColor: Festive.decorations ? Qt.darker(Festive.red, 1.65) : ThemeBackend.surface2
                                textColor: Festive.decorations ? Festive.cream : ThemeBackend.text
                                onClicked: PluginManager.runAddition(modelData)
                            }
                        }

                        Item {
                            id: logoutBtnSlot
                            Layout.alignment: Qt.AlignTop | Qt.AlignRight
                            Layout.preferredWidth: root.s(92)
                            Layout.preferredHeight: root.s(34)
                            implicitWidth: logoutBtn.implicitWidth
                            implicitHeight: logoutBtn.implicitHeight

                            Loader {
                                anchors.fill: parent
                                active: Festive.decorations && root.visible
                                sourceComponent: Component {
                                    SystemPanelControlGlow {
                                        panel: root
                                        tint: Qt.tint(Festive.red, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.25))
                                        active: logoutBtn.isHoveredOrHighlighted
                                        u: logoutBtn.height > 0 ? logoutBtn.height / 34 : 1
                                        spreadX: 30
                                        spreadY: 20
                                    }
                                }
                            }

                            ClickButton {
                                id: logoutBtn
                                anchors.fill: parent
                                horizontalPadding: root.s(10)
                                cornerRadius: root.s(12)
                                buttonText: I18n.t("syspanel.user.logout")
                                textFontSize: root.s(11)
                                buttonIcon: "󰍃"
                                iconFontSize: root.s(14)
                                accentColor: Festive.decorations ? Qt.darker(Festive.red, 1.65) : ThemeBackend.surface2
                                textColor: Festive.decorations ? Festive.cream : ThemeBackend.text

                                Timer {
                                    id: logoutOpenTimer
                                    interval: 150
                                    onTriggered: {
                                        ShellRouter.close("system");
                                        Quickshell.execDetached(["bash", Caching.serpantinumDir + "/scripts/system/exit.sh"]);
                                    }
                                }

                                onTriggered: {
                                    logoutOpenTimer.start();
                                }
                            }

                            Loader {
                                anchors.fill: parent
                                active: Festive.decorations && root.visible
                                sourceComponent: Component {
                                    SystemPanelButtonChristmasDecor {
                                        panel: root
                                        cornerRadius: logoutBtn.cornerRadius
                                        hovered: logoutBtn.isHoveredOrHighlighted
                                    }
                                }
                            }
                        }
                    }
                }

                SystemPanelSliders {
                    id: slidersBox
                    panel: root
                }

                SystemPanelQuickActions {
                    id: quickActionsBox
                    panel: root
                }

                Flickable {
                    id: sectionsView
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(contentHeight, sidebarPanel.height * 0.4)
                    visible: PluginManager.additionsFor("system.section").length > 0
                    contentHeight: sectionsColumn.height
                    clip: contentHeight > height + 1
                    boundsBehavior: Flickable.StopAtBounds
                    opacity: root.introQuickActions
                    transform: Translate { x: (root.isLeftAnchored ? -root.rowSlideDistance : root.rowSlideDistance) * (1.0 - root.introQuickActions) }
                    ScrollBar.vertical: StyledScrollBar {
                        rootObj: root
                        visible: sectionsView.clip
                    }

                    Column {
                        id: sectionsColumn
                        width: parent.width
                        spacing: root.s(5)

                        Repeater {
                            model: PluginManager.additionsFor("system.section")

                            Rectangle {
                                id: sectionBox
                                required property var modelData

                                width: parent.width
                                height: section.implicitHeight > 0 ? section.implicitHeight + root.s(24) : 0
                                radius: root.boxRadius
                                color: sectionGlass.active ? "transparent" : ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.04))

                                GlassFill {
                                    id: sectionGlass
                                    anchors.fill: parent
                                    radius: parent.radius
                                    tintColor: ThemeBackend.surface0
                                    tintAmount: 0.3
                                }

                                PluginPart {
                                    id: section
                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: root.s(12)
                                    entry: sectionBox.modelData
                                    shown: root.visible
                                }
                            }
                        }
                    }
                }

                NotificationBox {
                    id: notifsBox
                    Layout.fillWidth: true
                    Layout.topMargin: sectionsView.visible && sectionsView.contentHeight === 0 ? -root.s(5) : 0
                    Layout.fillHeight: true
                    Layout.minimumHeight: root.s(68)
                    cornerRadius: root.boxRadius
                    cardRadius: root.cardRadius
                    baseColor: ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.04))
                    rootContext: root
                    opacity: root.introNotifs
                    transform: Translate { x: (root.isLeftAnchored ? -root.rowSlideDistance : root.rowSlideDistance) * (1.0 - root.introNotifs) }
                }

                SystemPanelPowerActions {
                    panel: root
                }

                Rectangle {
                    id: batteryBox
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.isDesktop ? root.s(52) : root.s(72)
                    Layout.maximumHeight: Layout.preferredHeight
                    radius: root.isDesktop ? root.s(15) : root.boxRadius
                    color: (root.isDesktop || batteryGlass.active) ? "transparent" : ThemeBackend.faded(Qt.darker(ThemeBackend.surface0, 1.04))
                    clip: true
                    opacity: root.introCore
                    transform: Translate { x: (root.isLeftAnchored ? -root.rowSlideDistance : root.rowSlideDistance) * (1.0 - root.introCore) }

                    property real fillLevel: root.animCapacity / 100
                    property real maxWaveAmp: root.isCharging ? root.s(10) : root.s(6.5)
                    property real waveAmp: (fillLevel < 0.99 && fillLevel > 0.01) ? maxWaveAmp * Math.sin(fillLevel * Math.PI) : 0
                    readonly property real clampedWaveAmp: (fillLevel < 0.99 && waveAmp > 0) ? Math.min(waveAmp, Math.min(width * fillLevel, width * (1.0 - fillLevel))) : 0
                    property real wavePhase: 0.0
                    NumberAnimation on wavePhase {
                        running: root.visible && !root.isDesktop && batteryBox.fillLevel > 0.0 && batteryBox.fillLevel < 1.0 && (!Festive.decorations || batteryGlass.active)
                        loops: Animation.Infinite
                        from: 0; to: Math.PI * 2; duration: root.isCharging ? 1200 : 2200
                    }

                    readonly property bool festiveBatLow: !root.isDesktop && !root.isCharging && root.batCapacity <= 20
                    readonly property color festiveCandyA: festiveBatLow ? Festive.red : (root.isCharging ? Festive.green : Festive.red)
                    readonly property color festiveCandyB: festiveBatLow ? Qt.darker(Festive.red, 2.1) : Festive.cream
                    readonly property color festiveInk: festiveBatLow ? Festive.cream : Qt.darker(festiveCandyA, 3.2)
                    readonly property color festiveHalo: festiveBatLow ? Qt.alpha(Qt.darker(Festive.red, 2.6), 0.9) : Qt.alpha(Festive.cream, 0.85)

                    GlassFill {
                        id: batteryGlass
                        anchors.fill: parent
                        allowed: !root.isDesktop
                        radius: parent.radius
                        tintColor: ThemeBackend.surface0
                        tintAmount: 0.3
                    }

                    Loader {
                        anchors.fill: parent
                        active: !Festive.decorations && !batteryGlass.active && root.visible && !root.isDesktop && batteryBox.fillLevel > 0.001
                        sourceComponent: Component {
                            FluidWave {
                                anchors.fill: parent
                                radius: batteryBox.radius
                                fillLevel: batteryBox.fillLevel
                                waveAmp: batteryBox.clampedWaveAmp
                                phase: batteryBox.wavePhase
                                vertical: 0.0
                                color1: root.batColorFlat
                                color2: root.batColorFlat
                            }
                        }
                    }

                    Loader {
                        anchors.fill: parent
                        active: batteryGlass.active && root.visible && !root.isDesktop && batteryBox.fillLevel > 0.001
                        sourceComponent: Component {
                            LiquidFill {
                                anchors.fill: parent
                                radius: batteryBox.radius
                                fillLevel: batteryBox.fillLevel
                                waveAmp: batteryBox.clampedWaveAmp
                                phase: batteryBox.wavePhase
                                color1: Qt.alpha(Qt.lighter(root.batColorFlat, 1.1), 0.6)
                                color2: Qt.alpha(root.batColorFlat, 0.6)
                                bodyAlpha: 0.18
                            }
                        }
                    }

                    Loader {
                        anchors.fill: parent
                        active: Festive.decorations && !root.isDesktop && root.visible
                        sourceComponent: Component {
                            FestivePillCandy {
                                visible: root.visible && batteryBox.fillLevel > 0.001
                                radius: batteryBox.radius
                                u: root.s(2.2)
                                fillRatio: batteryBox.fillLevel
                                marching: root.isCharging && root.visible && batteryBox.fillLevel < 0.995
                                colorA: batteryBox.festiveCandyA
                                colorB: batteryBox.festiveCandyB
                                opacity: batteryGlass.active ? 0.28 : 1.0
                            }
                        }
                    }

                    Loader {
                        anchors.fill: parent
                        active: !root.isDesktop
                        sourceComponent: Component {
                            BatteryContent {
                                anchors.fill: parent
                                contentTextColor: ThemeBackend.text
                                iconColor: root.batColorFlat
                                glass: batteryGlass.active
                            }
                        }
                    }

                    Loader {
                        anchors.fill: parent
                        active: !root.isDesktop
                        sourceComponent: Component {
                            WaveClip {
                                anchors.fill: parent
                                radius: batteryBox.radius
                                fillLevel: batteryBox.fillLevel
                                waveAmp: (!Festive.decorations || batteryGlass.active) ? batteryBox.clampedWaveAmp : 0
                                phase: batteryBox.wavePhase

                                BatteryContent {
                                    width: batteryBox.width
                                    height: batteryBox.height
                                    festive: Festive.decorations && !batteryGlass.active
                                    festiveHalo: batteryBox.festiveHalo
                                    contentTextColor: festive ? batteryBox.festiveInk : (batteryGlass.active ? ThemeBackend.text : ThemeBackend.crust)
                                    iconColor: festive ? batteryBox.festiveInk : (batteryGlass.active ? ThemeBackend.text : ThemeBackend.crust)
                                    glass: batteryGlass.active
                                }
                            }
                        }
                    }

                    Item {
                        id: profileSwitchWrapper
                        anchors.fill: root.isDesktop ? parent : undefined
                        anchors.right: root.isDesktop ? undefined : parent.right
                        anchors.verticalCenter: root.isDesktop ? undefined : parent.verticalCenter
                        anchors.rightMargin: root.isDesktop ? 0 : root.s(12)
                        implicitWidth: root.isDesktop ? parent.width : profileSwitch.implicitWidth
                        implicitHeight: profileSwitch.implicitHeight

                        Rectangle {
                            id: profileSwitchShadow
                            visible: !root.isDesktop && !profileSwitch.glassActive
                            anchors.fill: parent
                            anchors.topMargin: root.s(1.5)
                            anchors.bottomMargin: -root.s(1.5)
                            radius: profileSwitch.cornerRadius
                            color: Qt.rgba(0, 0, 0, 0.25)
                        }

                        Loader {
                            anchors.fill: parent
                            active: Festive.decorations && root.visible && profileSwitch.width > root.s(20) && profileSwitch.height > root.s(12)
                            sourceComponent: Component {
                                SystemPanelControlGlow {
                                    panel: root
                                    tint: root.powerProfile === "power-saver" ? Festive.green : (root.powerProfile === "performance" ? Festive.red : Festive.gold)
                                    active: true
                                    u: profileSwitch.height > 0 ? profileSwitch.height / 48 : 1
                                    spreadX: 34
                                    spreadY: 22
                                }
                            }
                        }

                        Switch {
                            id: profileSwitch
                            anchors.fill: parent
                            implicitWidth: root.isDesktop ? parent.width : (PowerProfiles.hasPerformanceProfile ? root.s(240) : root.s(162))
                            implicitHeight: root.isDesktop ? root.s(48) : root.s(52)
                            cornerRadius: root.s(15)
                            fontFamily: root.isDesktop ? ThemeBackend.fontFamily : ThemeBackend.iconFont
                            fontPixelSize: root.isDesktop ? root.s(14) : root.s(22)
                            options: {
                                if (root.isDesktop) {
                                    return PowerProfiles.hasPerformanceProfile
                                        ? ["󰌪 " + I18n.t("syspanel.profiles.power_saver"), "󰗑 " + I18n.t("syspanel.profiles.balanced"), "󰓅 " + I18n.t("syspanel.profiles.performance")]
                                        : ["󰌪 " + I18n.t("syspanel.profiles.power_saver"), "󰗑 " + I18n.t("syspanel.profiles.balanced")];
                                } else {
                                    return PowerProfiles.hasPerformanceProfile
                                        ? ["󰌪", "󰗑", "󰓅"]
                                        : ["󰌪", "󰗑"];
                                }
                            }
                            accentColor: Festive.decorations ? (root.powerProfile === "power-saver" ? Festive.green : (root.powerProfile === "performance" ? Festive.red : Festive.gold)) : root.profileColor
                            baseColor: Festive.decorations ? Qt.darker(Festive.red, 1.75) : ThemeBackend.surface1
                            textColor: Festive.decorations ? Festive.cream : ThemeBackend.text
                            activeTextColor: Festive.decorations ? (root.powerProfile === "balanced" ? Qt.darker(Festive.gold, 3.2) : Festive.cream) : ThemeBackend.crust
                            currentIndex: {
                                if (PowerProfiles.hasPerformanceProfile) {
                                    if (root.powerProfile === "power-saver") return 0;
                                    if (root.powerProfile === "balanced") return 1;
                                    return 2;
                                } else {
                                    if (root.powerProfile === "power-saver") return 0;
                                    return 1;
                                }
                            }

                            onValueChanged: (idx, val) => {
                                if (PowerProfiles.hasPerformanceProfile) {
                                    if (idx === 0) PowerProfiles.profile = PowerProfile.PowerSaver;
                                    else if (idx === 1) PowerProfiles.profile = PowerProfile.Balanced;
                                    else PowerProfiles.profile = PowerProfile.Performance;
                                } else {
                                    if (idx === 0) PowerProfiles.profile = PowerProfile.PowerSaver;
                                    else PowerProfiles.profile = PowerProfile.Balanced;
                                }
                            }
                        }

                        Loader {
                            z: 10
                            anchors.fill: parent
                            active: Festive.decorations && root.visible && profileSwitch.width > root.s(20) && profileSwitch.height > root.s(12)
                            sourceComponent: Component {
                                SystemPanelSwitchChristmasDecor {
                                    panel: root
                                    cornerRadius: profileSwitch.cornerRadius
                                }
                            }
                        }
                    }
                }
            }
        }

        Loader {
            z: 200
            anchors.fill: parent
            active: Festive.decorations && root.visible
            sourceComponent: Component {
                SystemPanelChristmasOver {
                    panel: root
                    sidebar: sidebarPanel
                }
            }
        }
    }
}
