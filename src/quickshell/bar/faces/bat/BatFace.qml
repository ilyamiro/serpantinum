import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import "../../../reusables"
import "../../../"
import "../../"
import "../christmas"

BarPillFaceBase {
    id: root

    readonly property color moduleAccent: themeAccent("bat")

    property string batStyle: String(readSetting("batStyle", "bat.style", "classic"))
    property bool showPercent: Boolean(readSetting("batShowPercent", "bat.showPercent", true))
    property bool showIcon: Boolean(readSetting("batShowIcon", "bat.showIcon", true))

    pillStyle: batStyle
    useImplicitPillLength: true
    previewPadding: false
    slideVertical: true
    revealDelay: 100
    textSpacingHorizontal: root.isDesktop ? 0 : s(root.isCompact ? 5 : 6)
    pillSourceComponent: root.batStyle === "button" ? buttonLayoutComponent : (root.isVertical ? sideLayoutComponent : topLayoutComponent)

    readonly property bool effectiveShowPercent: root.isDesktop ? false : showPercent
    readonly property bool effectiveShowIcon: root.isDesktop ? true : showIcon
    readonly property bool skipIntroAnim: root.isPreview || (activeTarget ? activeTarget.skipIntroAnim === true : false)

    property bool isDesktop: isPreview ? false : (UPower.displayDevice.ready ? !UPower.displayDevice.isLaptopBattery : SystemInfo.isDesktop)
    readonly property int batCap: isPreview ? 82 : (UPower.displayDevice.ready ? Math.round(UPower.displayDevice.percentage * 100) : 0)
    readonly property string batPercent: batCap + "%"
    readonly property bool isCharging: isPreview ? false : (UPower.displayDevice.ready && (UPower.displayDevice.state === UPowerDeviceState.Charging || UPower.displayDevice.state === UPowerDeviceState.FullyCharged))
    readonly property bool isActivelyCharging: isCharging && UPower.displayDevice.changeRate > 0.5

    readonly property string batStatus: isPreview ? "Discharging" : (UPower.displayDevice.ready ? (UPower.displayDevice.state === UPowerDeviceState.FullyCharged ? "Full" : (UPower.displayDevice.state === UPowerDeviceState.Charging ? "Charging" : "Unknown")) : "Unknown")
    readonly property string batIcon: isDesktop ? "󰐥" : (isCharging ? "󰂄" : (batCap > 20 ? "󰁹" : "󰂃"))

    property real wavePhase: 0.8

    Timer {
        id: waveSettleTimer
        interval: root.isCharging ? 30000 : 1800
        repeat: false
        onTriggered: {
            if (!root.isActivelyCharging) waveAnimation.stop();
        }
    }

    readonly property bool waveAllowed: root.visible && !root.isDesktop && !root.isChristmasStyle && root.batStyle !== "text" && (typeof batPill !== "undefined" && batPill ? (batPill.fillRatio > 0.0 && batPill.fillRatio < 1.0) : false)

    NumberAnimation {
        id: waveAnimation
        target: root
        property: "wavePhase"
        from: 0
        to: Math.PI * 2
        duration: root.isCharging ? 1200 : 2200
        loops: Animation.Infinite
        running: root.waveAllowed && root.isActivelyCharging
    }

    onIsChargingChanged: {
        if (isCharging && root.waveAllowed) {
            waveAnimation.start();
            waveSettleTimer.restart();
        } else if (!isCharging) {
            waveSettleTimer.restart();
        }
    }

    onWaveAllowedChanged: {
        if (!root.waveAllowed) {
            waveAnimation.stop();
            waveSettleTimer.stop();
        } else if (root.isActivelyCharging) {
            waveAnimation.start();
        }
    }

    property color batDynamicColor: {
        if (isDesktop) return ThemeBackend.red;
        if (isCharging) return isVertical ? ThemeBackend.green : Qt.lighter(ThemeBackend.green, 1.15);
        if (batCap <= 15) return ThemeBackend.red;
        if (batCap <= 25) return ThemeBackend.peach;
        return root.moduleAccent;
    }

    property color calmBatFillColor: {
        if (isDesktop) return ThemeBackend.subtext0;
        if (isCharging) return ThemeBackend.green;
        if (batCap <= 15) return ThemeBackend.red;
        if (batCap <= 25) return ThemeBackend.peach;
        return root.moduleAccent;
    }

    property color calmBatBorderColor: {
        if (isDesktop) return ThemeBackend.subtext0;
        if (isCharging) return ThemeBackend.green;
        if (batCap <= 15) return ThemeBackend.red;
        if (batCap <= 25) return ThemeBackend.peach;
        return ThemeBackend.subtext0;
    }

    readonly property bool batLow: !isDesktop && !isCharging && batCap <= 15
    readonly property bool batWarn: !isDesktop && !isCharging && batCap > 15 && batCap <= 25
    readonly property color candyA: batLow ? Festive.red : (isCharging ? Festive.green : (batWarn ? Festive.gold : Festive.red))
    readonly property color candyB: batLow ? Qt.darker(Festive.red, 2.1) : Festive.cream
    readonly property color festiveInk: batLow ? Festive.cream : Qt.darker(candyA, 3.2)
    readonly property color festiveHalo: batLow ? Qt.alpha(Qt.darker(Festive.red, 2.6), 0.9) : Qt.alpha(Festive.cream, 0.85)
    readonly property color festiveBulb: batLow ? Festive.red : (isCharging ? Festive.green : (batWarn ? Festive.gold : Festive.red))

    readonly property var batPill: pillLoader.item ? pillLoader.item.pill : null
    readonly property bool lockLook: activeTarget ? activeTarget.lockLook === true : false
    readonly property int pillHeight: s(lockLook ? 36 : (root.isCompact ? 28 : 30))
    readonly property color lockBatColor: {
        if (isDesktop) return ThemeBackend.red;
        if (isCharging) return ThemeBackend.green;
        if (batCap <= 15) return ThemeBackend.red;
        if (batCap <= 25) return ThemeBackend.peach;
        return ThemeBackend.text;
    }

    onTextClicked: root.togglePanel("system")

    Item {
        visible: root.effectiveShowIcon
        width: root.isVertical ? textIcon.implicitWidth : s(root.isCompact ? 18 : 20)
        height: root.isVertical ? textIcon.implicitHeight : width

        Text {
            id: textIcon
            anchors.centerIn: parent
            text: root.batIcon
            font.family: ThemeBackend.iconFont
            font.pixelSize: root.isVertical ? (root.isDesktop ? s(root.isCompact ? 15 : 16) : s(root.isCompact ? 13 : 14)) : s(root.isCompact ? 14 : 15)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: root.textMouseArea.containsMouse ? Qt.lighter(root.batDynamicColor, 1.15) : root.batDynamicColor
            Behavior on color { ColorAnimation { duration: 150 } }
        }
    }

    Text {
        visible: !root.isDesktop && root.effectiveShowPercent
        text: root.batPercent
        font.family: ThemeBackend.fontFamily
        font.pixelSize: root.isVertical ? s(root.isCompact ? 9 : 10) : s(root.isCompact ? 11 : 12.6)
        font.bold: true
        color: root.textMouseArea.containsMouse ? Qt.lighter(ThemeBackend.text, 1.15) : ThemeBackend.text
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    Component {
        id: buttonLayoutComponent

        Item {
            id: buttonLayout
            readonly property var pill: null
            implicitWidth: batButton.width
            implicitHeight: batButton.height

            ClickButton {
                id: batButton
                glassFlat: true
                height: root.pillHeight
                width: root.isVertical ? height : Math.max(s(root.isCompact ? 32 : 36), implicitWidth)
                cornerRadius: root.lockLook ? ThemeBackend.borderRadius : Math.max(0, ThemeBackend.borderRadius - s(2))
                horizontalPadding: s(root.isCompact ? 10 : 12)
                buttonIcon: root.effectiveShowIcon ? root.batIcon : ""
                iconFontSize: s(root.isCompact ? 14 : 15)
                buttonText: (!root.isVertical && root.effectiveShowPercent) ? root.batPercent : ""
                textFontSize: s(root.isCompact ? 11 : 12)
                textFontWeight: ThemeBackend.liquidGlass ? Font.DemiBold : -1
                accentColor: ThemeBackend.liquidGlass ? ThemeBackend.surface0 : Qt.lighter(ThemeBackend.surface0, root.isCompact && !root.lockLook ? 1.18 : 1.28)
                textColor: ThemeBackend.liquidGlass
                    ? ((!root.isDesktop && !root.isCharging && root.batCap < 10) ? ThemeBackend.red : ThemeBackend.text)
                    : (root.lockLook ? root.lockBatColor : root.batDynamicColor)
                onClicked: root.togglePanel("system")
            }
        }
    }

    Component {
        id: topLayoutComponent

        Row {
            id: sysLayout
            spacing: 0
            readonly property var pill: batPill

            Rectangle {
                id: batPill
                property bool initAnimTrigger: root.skipIntroAnim

                property real value: root.isDesktop ? 0.0 : (root.isPreview ? 0.82 : (UPower.displayDevice.ready ? UPower.displayDevice.percentage : 0.0))
                property real animValue: value
                Behavior on animValue { NumberAnimation { duration: 600; easing.type: Easing.OutQuint } }

                property real fillRatio: Math.max(0.0, Math.min(1.0, isNaN(animValue) ? 0.0 : animValue))

                readonly property real maxWaveAmp: root.isCharging ? root.s(4.5) : root.s(2.5)
                readonly property real waveAmp: (fillRatio < 0.99 && fillRatio > 0.01) ? maxWaveAmp * Math.sin(fillRatio * Math.PI) : 0
                onFillRatioChanged: {
                    if (root.visible && (!root.isDesktop) && fillRatio > 0.0 && fillRatio < 1.0) {
                        if (!waveAnimation.running) waveAnimation.start();
                        if (!root.isActivelyCharging) waveSettleTimer.restart();
                    }
                }

                property color baseAccentColor: root.batDynamicColor
                property color accentColor: batMouseArea.pressed ? Qt.darker(baseAccentColor, 1.15) : (batMouseArea.containsMouse ? Qt.lighter(baseAccentColor, 1.08) : baseAccentColor)

                Text {
                    id: dummyPercentMetrics
                    visible: false
                    text: root.batPercent ? root.batPercent : "100%"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: s(root.isCompact ? 11 : 12.6)
                    font.bold: true
                }

                Text {
                    id: dummyIconMetrics
                    visible: false
                    text: (!root.isDesktop && root.batStyle === "minimal" && root.isCharging) ? "󱐋" : (root.batIcon ? root.batIcon : "󰁹")
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.isDesktop ? s(root.isCompact ? 15 : 16) : s(root.isCompact ? 12 : 13.5)
                }

                property real fullWidthWithPercent: dummyIconMetrics.implicitWidth + s(root.isCompact ? 5 : 6) + dummyPercentMetrics.implicitWidth + s(root.isCompact ? 16 : 18)

                height: root.pillHeight
                property real targetWidth: root.isDesktop ? s(root.isCompact ? 30 : 32) : (root.effectiveShowPercent ? Math.max(fullWidthWithPercent, contentRow.implicitWidth + s(root.isCompact ? 16 : 18)) : fullWidthWithPercent)
                width: targetWidth
                Behavior on width { NumberAnimation { duration: 480; easing.type: Easing.OutQuint } }

                scale: ThemeBackend.liquidGlass ? (batMouseArea.pressed ? 0.96 : 1.0) : (batMouseArea.pressed ? 0.94 : (batMouseArea.containsMouse ? 1.04 : 1.0))
                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                radius: ThemeBackend.liquidGlass ? ThemeBackend.glassControlRadius(Math.max(0, ThemeBackend.borderRadius - s(2)), height) : Math.max(0, ThemeBackend.borderRadius - s(2))
                property color baseColor: root.isCompact ? Qt.lighter(ThemeBackend.surface0, 1.18) : ThemeBackend.surface0
                color: ThemeBackend.liquidGlass
                    ? (batMouseArea.pressed ? ThemeBackend.glassPlatterPressed : (batMouseArea.containsMouse ? ThemeBackend.glassPlatterHover : "transparent"))
                    : (batMouseArea.pressed ? Qt.darker(baseColor, 1.15) : (batMouseArea.containsMouse ? Qt.lighter(baseColor, 1.08) : baseColor))
                Behavior on color { enabled: !ThemeBackend.liquidGlass; ColorAnimation { duration: 150 } }
                property color baseBorderColor: root.isCompact ? ThemeBackend.surface2 : ThemeBackend.surface1
                clip: true

                Timer {
                    running: !root.skipIntroAnim && (!module || module.moduleActive) && root.showLayout && !batPill.initAnimTrigger
                    interval: 150
                    onTriggered: batPill.initAnimTrigger = true
                }

                opacity: initAnimTrigger ? 1.0 : 0.0
                transform: Translate {
                    y: batPill.initAnimTrigger ? 0 : s(15)
                    Behavior on y { enabled: !root.skipIntroAnim; NumberAnimation { duration: 620; easing.type: Easing.OutQuint } }
                }
                Behavior on opacity { enabled: !root.skipIntroAnim; NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

                Loader {
                    anchors.fill: parent
                    active: root.isChristmasStyle
                    sourceComponent: FestivePillCandy {
                        visible: !root.isDesktop && batPill.fillRatio > 0.001
                        radius: batPill.radius
                        u: root.s(1)
                        fillRatio: batPill.fillRatio
                        marching: root.isActivelyCharging && batPill.fillRatio < 0.995 && root.isFaceVisible
                        colorA: root.candyA
                        colorB: root.candyB
                        opacity: ThemeBackend.liquidGlass ? 0.0 : 1.0
                    }
                }

                FluidWave {
                    id: pillWave
                    anchors.fill: parent
                    visible: !root.isChristmasStyle && !root.isDesktop && batPill.fillRatio > 0.001
                    radius: batPill.radius
                    fillLevel: batPill.fillRatio
                    waveAmp: (batPill.fillRatio < 0.99 && batPill.waveAmp > 0) ? Math.min(batPill.waveAmp, Math.min(width * batPill.fillRatio, width * (1.0 - batPill.fillRatio))) : 0
                    phase: root.wavePhase
                    vertical: 0.0
                    color1: (root.batStyle === "minimal") ? root.calmBatFillColor : Qt.lighter(batPill.accentColor, 1.20)
                    color2: (root.batStyle === "minimal") ? root.calmBatFillColor : batPill.accentColor
                    opacity: ThemeBackend.liquidGlass ? 0.0 : 1.0
                }

                Row {
                    id: contentRow
                    anchors.centerIn: parent
                    spacing: root.isDesktop ? 0 : s(root.isCompact ? 5 : 6)
                    readonly property bool festive: root.isChristmasStyle && !root.isDesktop && !ThemeBackend.liquidGlass

                    Text {
                        id: batIconText
                        visible: root.effectiveShowIcon
                        text: (!root.isDesktop && root.batStyle === "minimal" && root.isCharging) ? "󱐋" : root.batIcon
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.isDesktop ? s(root.isCompact ? 15 : 16) : s(root.isCompact ? 12 : 13.5)
                        color: ThemeBackend.liquidGlass
                            ? ((!root.isDesktop && !root.isCharging && root.batCap < 10) ? ThemeBackend.red : ThemeBackend.text)
                            : (contentRow.festive ? root.festiveInk : (root.isDesktop ? ThemeBackend.red : (root.isCompact ? ThemeBackend.text : ThemeBackend.subtext0)))
                        style: contentRow.festive ? Text.Outline : Text.Normal
                        styleColor: root.festiveHalo
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        id: batPercentText
                        visible: !root.isDesktop && root.effectiveShowPercent
                        text: root.batPercent
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(root.isCompact ? 11 : 12.6)
                        font.weight: ThemeBackend.liquidGlass ? Font.DemiBold : Font.Bold
                        color: ThemeBackend.liquidGlass
                            ? ((!root.isDesktop && !root.isCharging && root.batCap < 10) ? ThemeBackend.red : ThemeBackend.text)
                            : (contentRow.festive ? root.festiveInk : ThemeBackend.text)
                        style: contentRow.festive ? Text.Outline : Text.Normal
                        styleColor: root.festiveHalo
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                WaveClip {
                    id: waveClipBox
                    anchors.fill: parent
                    visible: !ThemeBackend.liquidGlass && !root.isChristmasStyle && !root.isDesktop
                    radius: batPill.radius
                    fillLevel: batPill.fillRatio
                    waveAmp: pillWave.waveAmp
                    phase: root.wavePhase

                    Row {
                        x: contentRow.x
                        y: contentRow.y
                        spacing: contentRow.spacing

                        Text {
                            visible: batIconText.visible
                            text: batIconText.text
                            font.family: batIconText.font.family
                            font.pixelSize: batIconText.font.pixelSize
                            color: ThemeBackend.liquidGlass ? ThemeBackend.text : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.85)
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            visible: batPercentText.visible
                            text: batPercentText.text
                            font.family: batPercentText.font.family
                            font.pixelSize: batPercentText.font.pixelSize
                            font.bold: batPercentText.font.bold
                            color: ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.crust
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                MouseArea {
                    id: batMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !root.isPreview
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.togglePanel("system")
                }

                Loader {
                    anchors.fill: parent
                    z: 5
                    active: root.isChristmasStyle
                    sourceComponent: FestivePillDecor {
                        radius: batPill.radius
                        u: root.s(1)
                        compact: root.isCompact
                        hovered: batMouseArea.containsMouse
                        active: false
                        ringAlways: root.batLow
                        running: root.isFaceVisible && root.barShown
                        mirrored: I18n.rtl
                        seed: 53
                        bulbColor: root.festiveBulb
                        bulbPeriod: root.batLow ? 260 : 1300
                        showHolly: false
                        showSparkle: !root.isVertical
                        showGarland: false
                        showHat: false
                        idleRing: 0
                    }
                }
            }

            Item {
                id: batCapBox
                visible: !root.isDesktop && root.batStyle === "minimal"
                width: visible ? s(root.isCompact ? 4 : 5) : 0
                height: root.pillHeight

                Rectangle {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: s(root.isCompact ? 3 : 4)
                    height: Math.round(root.pillHeight * 0.38)
                    radius: s(1.5)
                    color: batPill.baseBorderColor
                }
            }
        }
    }

    Component {
        id: sideLayoutComponent

        Column {
            id: sysSideLayout
            spacing: 0
            readonly property var pill: batBtn

            Item {
                id: sideBatCapBox
                visible: !root.isDesktop && root.batStyle === "minimal"
                width: batBtn.width
                height: visible ? s(root.isCompact ? 3 : 4) : 0

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    width: Math.round(batBtn.width * 0.38)
                    height: s(root.isCompact ? 2.5 : 3)
                    radius: s(1)
                    color: batBtn.baseBorderColor
                }
            }

            Rectangle {
                id: batBtn
                width: s(root.isCompact ? (root.isDesktop ? 28 : 26) : (root.isDesktop ? 30 : 28))
                height: root.isDesktop ? width : s(root.isCompact ? 36 : 40)
                Behavior on width { NumberAnimation { duration: 480; easing.type: Easing.OutQuint } }
                Behavior on height { NumberAnimation { duration: 480; easing.type: Easing.OutQuint } }

                radius: ThemeBackend.liquidGlass ? ThemeBackend.glassControlRadius(Math.max(0, ThemeBackend.borderRadius - s(2)), width) : Math.max(0, ThemeBackend.borderRadius - s(2))
                property color baseColor: root.isCompact ? Qt.lighter(ThemeBackend.surface0, 1.18) : ThemeBackend.surface0
                color: ThemeBackend.liquidGlass
                    ? (sideBatMouseArea.pressed ? ThemeBackend.glassPlatterPressed : (sideBatMouseArea.containsMouse ? ThemeBackend.glassPlatterHover : "transparent"))
                    : (sideBatMouseArea.pressed ? Qt.darker(baseColor, 1.15) : (sideBatMouseArea.containsMouse ? Qt.lighter(baseColor, 1.08) : baseColor))
                Behavior on color { enabled: !ThemeBackend.liquidGlass; ColorAnimation { duration: 150 } }
                property color baseBorderColor: root.isCompact ? ThemeBackend.surface2 : ThemeBackend.surface1
                clip: true

                scale: ThemeBackend.liquidGlass ? (sideBatMouseArea.pressed ? 0.96 : 1.0) : (sideBatMouseArea.pressed ? 0.94 : (sideBatMouseArea.containsMouse ? 1.04 : 1.0))
                Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

                property real value: root.isDesktop ? 0.0 : (root.isPreview ? 0.82 : (UPower.displayDevice.ready ? UPower.displayDevice.percentage : 0.0))
                property color baseAccentColor: root.batDynamicColor
                property color accentColor: sideBatMouseArea.pressed ? Qt.darker(baseAccentColor, 1.15) : (sideBatMouseArea.containsMouse ? Qt.lighter(baseAccentColor, 1.08) : baseAccentColor)
                property bool initAnimTrigger: root.skipIntroAnim

                property real animValue: value
                Behavior on animValue { NumberAnimation { duration: 600; easing.type: Easing.OutQuint } }

                property real fillRatio: Math.max(0.0, Math.min(1.0, isNaN(animValue) ? 0.0 : animValue))

                readonly property real maxWaveAmp: root.isCharging ? root.s(4.5) : root.s(2.5)
                readonly property real waveAmp: (fillRatio < 0.99 && fillRatio > 0.01) ? maxWaveAmp * Math.sin(fillRatio * Math.PI) : 0

                onFillRatioChanged: {
                    if (root.visible && (!root.isDesktop) && fillRatio > 0.0 && fillRatio < 1.0) {
                        if (!waveAnimation.running) waveAnimation.start();
                        if (!root.isActivelyCharging) waveSettleTimer.restart();
                    }
                }

                Timer {
                    running: !root.skipIntroAnim && (!module || module.moduleActive) && root.showLayout && !batBtn.initAnimTrigger
                    interval: 150
                    onTriggered: batBtn.initAnimTrigger = true
                }

                opacity: initAnimTrigger ? 1.0 : 0.0
                transform: Translate {
                    x: batBtn.initAnimTrigger ? 0 : s(15)
                    Behavior on x { enabled: !root.skipIntroAnim; NumberAnimation { duration: 620; easing.type: Easing.OutQuint } }
                }
                Behavior on opacity { enabled: !root.skipIntroAnim; NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

                Loader {
                    anchors.fill: parent
                    active: root.isChristmasStyle
                    sourceComponent: FestivePillCandy {
                        visible: !root.isDesktop && batBtn.fillRatio > 0.001
                        vertical: true
                        radius: batBtn.radius
                        u: root.s(1)
                        fillRatio: batBtn.fillRatio
                        marching: root.isActivelyCharging && batBtn.fillRatio < 0.995 && root.isFaceVisible
                        colorA: root.candyA
                        colorB: root.candyB
                        opacity: ThemeBackend.liquidGlass ? 0.0 : 1.0
                    }
                }

                FluidWave {
                    id: sideBatWave
                    anchors.fill: parent
                    visible: !root.isChristmasStyle && !root.isDesktop && batBtn.fillRatio > 0.001
                    radius: batBtn.radius
                    fillLevel: batBtn.fillRatio
                    waveAmp: (batBtn.fillRatio < 0.99 && batBtn.waveAmp > 0) ? Math.min(batBtn.waveAmp, Math.min(height * batBtn.fillRatio, height * (1.0 - batBtn.fillRatio))) : 0
                    phase: root.wavePhase
                    vertical: 1.0
                    color1: (root.batStyle === "minimal") ? root.calmBatFillColor : Qt.lighter(batBtn.accentColor, 1.20)
                    color2: (root.batStyle === "minimal") ? root.calmBatFillColor : batBtn.accentColor
                    opacity: ThemeBackend.liquidGlass ? 0.0 : 1.0
                }

                Item {
                    id: sideContentBox
                    anchors.centerIn: parent
                    visible: root.effectiveShowIcon
                    width: sideBatIconText.implicitWidth
                    height: sideBatIconText.implicitHeight

                    Text {
                        id: sideBatIconText
                        anchors.centerIn: parent
                        text: (!root.isDesktop && root.batStyle === "minimal" && root.isCharging) ? "󱐋" : root.batIcon
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.isDesktop ? s(root.isCompact ? 15 : 16) : s(root.isCompact ? 12 : 13)
                        readonly property bool festive: root.isChristmasStyle && !root.isDesktop && !ThemeBackend.liquidGlass
                        color: ThemeBackend.liquidGlass
                            ? ((!root.isDesktop && !root.isCharging && root.batCap < 10) ? ThemeBackend.red : ThemeBackend.text)
                            : (festive ? root.festiveInk : (root.isDesktop ? ThemeBackend.red : (root.isCompact ? ThemeBackend.text : ThemeBackend.subtext0)))
                        style: festive ? Text.Outline : Text.Normal
                        styleColor: root.festiveHalo
                    }
                }

                WaveClip {
                    id: sideWaveClipBox
                    anchors.fill: parent
                    visible: !ThemeBackend.liquidGlass && !root.isChristmasStyle && !root.isDesktop && root.effectiveShowIcon
                    radius: batBtn.radius
                    fillLevel: batBtn.fillRatio
                    waveAmp: sideBatWave.waveAmp
                    phase: root.wavePhase
                    vertical: true

                    Text {
                        x: sideContentBox.x
                        y: sideContentBox.y
                        text: sideBatIconText.text
                        font.family: sideBatIconText.font.family
                        font.pixelSize: sideBatIconText.font.pixelSize
                        color: ThemeBackend.liquidGlass ? ThemeBackend.text : Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, 0.85)
                    }
                }

                MouseArea {
                    id: sideBatMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: !root.isPreview
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.togglePanel("system")
                }

                Loader {
                    anchors.fill: parent
                    z: 5
                    active: root.isChristmasStyle
                    sourceComponent: FestivePillDecor {
                        radius: batBtn.radius
                        u: root.s(1)
                        compact: root.isCompact
                        hovered: sideBatMouseArea.containsMouse
                        active: false
                        ringAlways: root.batLow
                        running: root.isFaceVisible && root.barShown
                        mirrored: I18n.rtl
                        seed: 53
                        bulbColor: root.festiveBulb
                        bulbPeriod: root.batLow ? 260 : 1300
                        showHolly: false
                        showSparkle: !root.isVertical
                        showGarland: false
                        showHat: false
                        idleRing: 0
                    }
                }
            }
        }
    }
}
