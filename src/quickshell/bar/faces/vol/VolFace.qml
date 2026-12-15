import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Services.Pipewire
import "../../../reusables"
import "../../../"
import "../../"
import "../christmas"

BarPillFaceBase {
    id: root

    property string moduleKey: "vol"
    property bool isInput: false
    readonly property var audioNode: isInput ? Audio.defaultSource : Audio.defaultSink
    readonly property string panelTab: isInput ? "inputs" : "outputs"

    readonly property color moduleAccent: themeAccent(moduleKey)

    property string volStyle: String(readSetting(moduleKey + "Style", moduleKey + ".style", "button"))
    property bool showIcon: Boolean(readSetting(moduleKey + "ShowIcon", moduleKey + ".showIcon", true))
    property bool showPercent: Boolean(readSetting(moduleKey + "ShowPercent", moduleKey + ".showPercent", true))
    property real lineThickness: Number(readSetting(moduleKey + "LineThickness", moduleKey + ".lineThickness", 2))
    readonly property bool isWaveStyle: volStyle === "wave"
    readonly property bool isCircleStyle: volStyle === "circle" || isWaveStyle

    pillStyle: volStyle
    revealDelay: isVertical ? 0 : 100
    acceptedTextButtons: Qt.LeftButton | Qt.RightButton
    pillSourceComponent: root.isCircleStyle ? circleComponent : (root.isVertical ? sideButtonComponent : topButtonComponent)

    property real sysVolume: isPreview ? 65 : (audioNode && audioNode.audio ? Math.round(audioNode.audio.volume * 100) : 0)
    property bool isMuted: isPreview ? false : (audioNode && audioNode.audio ? audioNode.audio.muted : false)
    property string volPercent: sysVolume + "%"
    property string volIcon: isInput ? (isMuted || sysVolume === 0 ? "󰍭" : "󰍬") : (isMuted || sysVolume === 0 ? "󰖁" : (sysVolume > 50 ? "󰕾" : "󰖀"))
    property bool sysMuted: isMuted

    property bool isDraggingVol: false
    property bool isSoundActive: !isMuted && sysVolume > 0
    readonly property var volPill: pillLoader.item

    WheelStepper {
        id: volWheel
        threshold: 120
        resetInterval: 200
        onStepped: delta => {
            if (root.isPreview || !root.audioNode) return;
            let newVol = Math.max(0, Math.min(100, root.sysVolume + (delta * 5)));
            Audio.setVolume(root.audioNode, newVol);
        }
    }

    onTextClicked: mouse => {
        if (mouse.button === Qt.RightButton) {
            if (root.audioNode) Audio.toggleMute(root.audioNode);
        } else {
            root.togglePanel("volume", root.panelTab);
        }
    }

    onTextWheel: wheel => volWheel.feed(wheel.angleDelta.y)

    Item {
        visible: root.showIcon
        width: root.isVertical ? textIcon.implicitWidth : s(root.isCompact ? 18 : 20)
        height: root.isVertical ? textIcon.implicitHeight : width

        Text {
            id: textIcon
            anchors.centerIn: parent
            text: root.volIcon
            font.family: ThemeBackend.iconFont
            font.pixelSize: s(root.isCompact ? 14 : 15)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: root.textMouseArea.containsMouse ? Qt.lighter(root.moduleAccent, 1.15) : (root.isSoundActive ? root.moduleAccent : ThemeBackend.subtext0)
            Behavior on color { ColorAnimation { duration: 150 } }
        }
    }

    Text {
        visible: root.showPercent
        text: root.volPercent
        font.family: ThemeBackend.fontFamily
        font.pixelSize: root.isVertical ? s(root.isCompact ? 9 : 10) : s(root.isCompact ? 11 : 12)
        font.bold: true
        color: root.textMouseArea.containsMouse ? Qt.lighter(ThemeBackend.text, 1.15) : ThemeBackend.text
        Behavior on color { ColorAnimation { duration: 150 } }
    }

    Component {
        id: topButtonComponent

        ClickButton {
            id: volPill
            property bool initAnimTrigger: root.isPreview
            property bool isActive: root.isSoundActive
            glassFlat: true

            height: s(root.isCompact ? 28 : 30)
            maxWidth: s(root.isCompact ? 96 : 100)
            cornerRadius: Math.max(0, ThemeBackend.borderRadius - s(2))
            horizontalPadding: s(root.isCompact ? 10 : 12)
            buttonIcon: root.showIcon ? root.volIcon : ""
            iconFontSize: s(root.isCompact ? 14 : 15)
            buttonText: root.showPercent ? root.volPercent : ""
            textFontSize: s(root.isCompact ? 11 : 12)
            textFontWeight: ThemeBackend.liquidGlass ? Font.DemiBold : -1
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            accentColor: ThemeBackend.liquidGlass && !root.isChristmasStyle
                ? ThemeBackend.surface0
                : root.festiveFill(isActive ? (root.isCompact ? Qt.lighter(root.moduleAccent, 1.08) : root.moduleAccent) : (root.isCompact ? Qt.lighter(ThemeBackend.surface1, 1.12) : ThemeBackend.surface1), isActive)
            textColor: ThemeBackend.liquidGlass
                ? (isActive ? ThemeBackend.text : Qt.alpha(ThemeBackend.text, 0.65))
                : (isActive ? ThemeBackend.base : (root.isCompact ? ThemeBackend.text : ThemeBackend.subtext0))

            property real targetWidth: (root.showIcon || root.showPercent) ? implicitWidth : 0
            width: targetWidth
            Behavior on width { NumberAnimation { duration: 480; easing.type: Easing.OutQuint } }

            Timer { running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !volPill.initAnimTrigger; interval: 250; onTriggered: volPill.initAnimTrigger = true }
            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate { y: volPill.initAnimTrigger ? 0 : s(15); Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } } }
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

            onClicked: root.togglePanel("volume", root.panelTab)
            onRightClicked: if (!root.isPreview && root.audioNode) Audio.toggleMute(root.audioNode)
            onWheel: wheel => volWheel.feed(wheel.angleDelta.y)

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: volPill.cornerRadius
                    u: root.s(1)
                    compact: root.isCompact
                    hovered: volPill.isHoveredOrHighlighted
                    active: volPill.isActive
                    running: root.isFaceVisible && root.barShown
                    mirrored: I18n.rtl
                    seed: 37
                    bulbColor: Festive.green
                }
            }
        }
    }

    Component {
        id: sideButtonComponent

        IconButton {
            id: volSide
            width: s(root.isCompact ? 28 : 30)
            height: (root.showIcon || root.showPercent) ? s(root.isCompact ? 28 : 30) : 0
            cornerRadius: Math.max(0, ThemeBackend.borderRadius - s(2))
            buttonIcon: root.showIcon ? root.volIcon : ""
            iconFontSize: s(root.isCompact ? 14 : 15)
            accentColor: ThemeBackend.liquidGlass && !root.isChristmasStyle
                ? ThemeBackend.surface0
                : root.festiveFill(root.isSoundActive ? (root.isCompact ? Qt.lighter(root.moduleAccent, 1.08) : root.moduleAccent) : (root.isCompact ? Qt.lighter(ThemeBackend.surface1, 1.12) : ThemeBackend.surface1), root.isSoundActive)
            textColor: ThemeBackend.liquidGlass
                ? (root.isSoundActive ? ThemeBackend.text : Qt.alpha(ThemeBackend.text, 0.65))
                : (root.isSoundActive ? ThemeBackend.base : (root.isCompact ? ThemeBackend.text : ThemeBackend.subtext0))
            onClicked: root.togglePanel("volume", root.panelTab)

            Loader {
                anchors.fill: parent
                active: root.isChristmasStyle
                sourceComponent: FestivePillDecor {
                    radius: volSide.cornerRadius
                    u: root.s(1)
                    compact: root.isCompact
                    hovered: volSide.isHoveredOrHighlighted
                    active: root.isSoundActive
                    running: root.isFaceVisible && root.barShown
                    mirrored: I18n.rtl
                    seed: 37
                    bulbColor: Festive.green
                }
            }
        }
    }

    Component {
        id: circleComponent

        Item {
            id: volCircle
            property bool initAnimTrigger: root.isPreview
            readonly property int circleSize: root.s(root.isCompact ? 22 : 28)
            readonly property bool showSidePercent: !root.isVertical && root.showIcon && root.showPercent
            readonly property bool hovered: circleMouse.containsMouse
            readonly property color ringColor: ThemeBackend.liquidGlass
                ? (root.isSoundActive ? Qt.alpha(ThemeBackend.text, 0.88) : Qt.alpha(ThemeBackend.text, 0.50))
                : (root.isSoundActive ? root.moduleAccent : ThemeBackend.subtext0)

            property real animValue: initAnimTrigger ? Math.max(0, Math.min(1, root.sysVolume / 100)) : 0
            Behavior on animValue { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }

            width: circleRow.implicitWidth
            height: circleRow.implicitHeight

            Timer { running: !root.isPreview && (!module || module.moduleActive) && root.showLayout && !volCircle.initAnimTrigger; interval: 250; onTriggered: volCircle.initAnimTrigger = true }
            opacity: initAnimTrigger ? 1.0 : 0.0
            transform: Translate { y: volCircle.initAnimTrigger ? 0 : root.s(15); Behavior on y { NumberAnimation { duration: 620; easing.type: Easing.OutQuint } } }
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }

            Row {
                id: circleRow
                spacing: root.s(root.isCompact ? 5 : 6)

                Item {
                    width: volCircle.circleSize
                    height: volCircle.circleSize

                    ShaderEffect {
                        anchors.fill: parent
                        property vector2d itemSize: Qt.vector2d(width, height)
                        property real fillRatio: volCircle.animValue
                        property real strokeWidth: (ThemeBackend.liquidGlass ? 1.5 : root.lineThickness) * root.s(100) / 100
                        property real useSineWave: (ThemeBackend.liquidGlass ? false : root.isWaveStyle) ? 1.0 : 0.0
                        property color accentColor: volCircle.hovered ? Qt.lighter(volCircle.ringColor, 1.15) : volCircle.ringColor
                        property vector4d params: Qt.vector4d(root.s(0.9), 0.0, 0.0, 0.0)

                        fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/gauges/circular_wave_gauge.frag.qsb"
                    }

                    Text {
                        anchors.centerIn: parent
                        text: root.showIcon ? root.volIcon : Math.round(root.sysVolume).toString()
                        font.family: root.showIcon ? ThemeBackend.iconFont : ThemeBackend.fontFamily
                        font.pixelSize: root.showIcon ? root.s(root.isCompact ? 10 : 12) : root.s(root.isCompact ? 7.5 : 9)
                        font.bold: !root.showIcon
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        color: root.isSoundActive ? ThemeBackend.text : ThemeBackend.subtext0
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }
                }

                Text {
                    visible: volCircle.showSidePercent
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.volPercent
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(root.isCompact ? 11 : 12)
                    font.bold: true
                    color: volCircle.hovered ? Qt.lighter(ThemeBackend.text, 1.15) : ThemeBackend.text
                    Behavior on color { ColorAnimation { duration: 150 } }
                }
            }

            MouseArea {
                id: circleMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                enabled: !root.isPreview
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) {
                        if (root.audioNode) Audio.toggleMute(root.audioNode);
                    } else {
                        root.togglePanel("volume", root.panelTab);
                    }
                }
                onWheel: wheel => volWheel.feed(wheel.angleDelta.y)
            }
        }
    }
}
