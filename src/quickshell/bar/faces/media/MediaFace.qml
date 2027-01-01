import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Services.Mpris
import "../../../reusables"
import "../../../"
import "../../"
import "../christmas"

BarFaceBase {
    id: root

    readonly property string infoMode: String(readSetting("mediaInfoMode", "", "duration"))
    readonly property real configuredWidth: Number(readSetting("mediaWidth", "", 120))
    readonly property bool showControls: Boolean(readSetting("mediaShowControls", "", true))
    readonly property bool hideWhenIdle: Boolean(readSetting("mediaHideWhenIdle", "", false))
    readonly property bool idleHidden: hideWhenIdle && !isPreview && !isMediaActive
    readonly property bool isFaceVisible: !idleHidden
    readonly property bool showIcon: isVertical ? (Boolean(readSetting("mediaShowIcon", "", true)) || !showControls) : Boolean(readSetting("mediaShowIcon", "", true))
    readonly property string mediaStyle: String(readSetting("mediaStyle", "", "classic"))
    readonly property bool isAmbient: mediaStyle === "ambient"
    readonly property bool showArtBackground: isAmbient
    readonly property bool isChristmas: mediaStyle === "christmas"
    readonly property bool isMini: mediaStyle === "mini"
    readonly property bool showRemaining: String(readSetting("mediaTimeMode", "", "elapsed")) === "remaining"
    readonly property color miniAccent: themeAccent("media")
    readonly property real miniPillThickness: s(isCompact ? 28 : 30)
    readonly property real miniPillRadius: Math.max(0, ThemeBackend.borderRadius - s(2))
    readonly property real miniThumbSize: s(isCompact ? 20 : 22)
    readonly property real miniThumbInset: (miniPillThickness - miniThumbSize) / 2
    readonly property real miniGap: s(isVertical ? 3 : 6)
    readonly property real miniFontSize: s(isVertical ? (isCompact ? 8 : 9) : (isCompact ? 11 : 12))
    readonly property bool miniShowTime: Boolean(readSetting("mediaShowTime", "", true))
    readonly property bool miniShowThumb: !miniShowTime || Boolean(readSetting("mediaShowIcon", "", true))
    readonly property real miniTextPad: s(isCompact ? 9 : 10)
    readonly property real miniLeadPad: miniShowThumb ? miniThumbInset : miniTextPad
    readonly property real miniPillLength: {
        let both = miniShowThumb && miniShowTime;
        let thumb = miniShowThumb ? miniThumbSize : 0;
        let gap = both ? miniGap : 0;
        if (isVertical) {
            let text = miniShowTime ? miniTimeMetrics.height : 0;
            return Math.max(miniPillThickness, miniThumbInset * 2 + thumb + gap + text);
        }
        let tail = miniShowTime ? Math.ceil(miniTimeMetrics.width) + miniTextPad : miniThumbInset;
        return miniLeadPad + thumb + gap + tail;
    }
    readonly property bool hatOnThumb: isChristmas && showIcon
    readonly property bool hatOnPlay: isChristmas && !showIcon && showControls
    readonly property real christmasUnit: s(isCompact ? 0.7 : 0.8)
    readonly property real hatRoom: (isChristmas && isVertical && hatOnThumb) ? s(isCompact ? 8 : 9) : 0
    readonly property color buttonFill: {
        let base = isCompact ? Qt.lighter(ThemeBackend.surface0, 1.18) : ThemeBackend.surface0;
        return isChristmas ? Qt.tint(base, Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.2)) : base;
    }
    readonly property bool christmasRunning: isChristmas && isFaceVisible && root.visible && moduleActive && barShown && (!barWindow || (barWindow.visible !== false && barWindow.isStartupReady !== false))
    readonly property var progressPlayer: isVertical ? targetPlayer : player
    readonly property real playProgress: {
        if (isPreview) return 0.42;
        let len = MprisController.trackLength(progressPlayer);
        if (!(len > 0)) return 0;
        return Math.max(0, Math.min(1, MprisController.livePosition / len));
    }

    property var player: MprisController.activePlayer
    readonly property bool hasArt: !isPreview && isMediaActive && !!MprisController.artUrl

    readonly property var targetPlayer: MprisController.targetPlayer
    property bool hasTargetPlayer: targetPlayer !== null
    property bool isMediaActive: isVertical
        ? (targetPlayer !== null && targetPlayer.playbackState !== MprisPlaybackState.Stopped && targetPlayer.trackTitle !== "")
        : (isPreview || (player !== null && player.playbackState !== MprisPlaybackState.Stopped && player.trackTitle !== ""))
    readonly property bool isPlaying: isVertical
        ? (targetPlayer ? (targetPlayer.playbackState === MprisPlaybackState.Playing || targetPlayer.isPlaying) : false)
        : (isPreview || (isMediaActive && (player ? (player.playbackState === MprisPlaybackState.Playing || player.isPlaying) : MprisController.isPlaying)))

    property string rawArtUrl: {
        if (!targetPlayer) return "";
        if (targetPlayer === MprisController.activePlayer) {
            return MprisController.artUrl;
        }
        return targetPlayer.trackArtUrl || "";
    }

    property string activeArtUrl: {
        if (isPreview || !rawArtUrl) return "";
        if (rawArtUrl.startsWith("file://") || rawArtUrl.startsWith("http")) return rawArtUrl;
        return "file://" + rawArtUrl;
    }

    readonly property string ambientArtUrl: {
        if (isVertical) return isMediaActive ? activeArtUrl : "";
        if (!hasArt) return "";
        let url = MprisController.artUrl;
        return (url.startsWith("file://") || url.startsWith("http")) ? url : "file://" + url;
    }

    readonly property string miniTimeText: {
        if (isPreview) return showRemaining ? "-02:18" : "01:24";
        if (!isMediaActive || !progressPlayer) return "--:--";
        let pos = MprisController.livePosition;
        let len = MprisController.trackLength(progressPlayer);
        if (showRemaining && len > 0) return "-" + MprisController.formatTime(len - pos);
        return MprisController.formatTime(pos);
    }

    TextMetrics {
        id: miniTimeMetrics
        font.family: ThemeBackend.fontFamily
        font.weight: Font.Bold
        font.pixelSize: root.miniFontSize
        text: root.miniTimeText.replace(/[0-9]/g, "0")
    }

    property real colWidth: s(configuredWidth - (isCompact ? 4 : 0))
    property real innerSpacing: s(isCompact ? 6 : 8)
    property real btnSpacing: s(isCompact ? 3 : 4)
    property real sidePadding: s(isCompact ? 6 : 8)

    property real baseHeight: {
        let h = s(isCompact ? 8 : 9) + hatRoom;
        if (showIcon) h += s(isCompact ? 26 : 28);
        if (showIcon && showControls) h += s(isCompact ? 4 : 5);
        if (showControls) h += s(isCompact ? 74 : 80) + s(isCompact ? 6 : 8);
        return h;
    }

    property real targetLength: {
        if (module && !module.moduleActive) return 0;
        if (idleHidden) return 0;
        if (isMini) return miniPillLength + s(isCompact ? 8 : 10);
        if (isVertical) return baseHeight;
        let iconW = 0;
        if (showIcon) {
            let thumbW = s(isCompact ? 26 : 28);
            let gapInfo = s(isCompact ? 8 : 10);
            iconW = thumbW + gapInfo;
        }
        let btnW = 0;
        if (showControls) {
            btnW = s(isCompact ? 28 : 30) * 3 + btnSpacing * 2 + innerSpacing;
        }
        let margins = sidePadding * 2;
        return iconW + colWidth + btnW + margins;
    }

    implicitWidth: isVertical ? (isPreview ? s(56) : (activeTarget ? activeTarget.width : 0)) : targetLength
    implicitHeight: isVertical ? targetLength : s(isCompact ? 40 : 44)

    Item {
        id: ambientBackground
        anchors.fill: parent
        readonly property bool artReady: root.ambientArtUrl !== "" && ambientArt.status === Image.Ready
        readonly property bool shown: root.showArtBackground && (root.isPreview || artReady)
        opacity: shown ? 1.0 : 0.0
        visible: opacity > 0 && width > 0 && height > 0

        Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

        layer.enabled: visible
        layer.effect: ShaderEffect {
            property vector2d itemSize: Qt.vector2d(width, height)
            property vector2d feather: root.isVertical
                ? Qt.vector2d(0, Math.min(height * 0.5, width))
                : Qt.vector2d(Math.min(width * 0.5, height), 0)
            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/effects/soft_edge_mask.frag.qsb"
        }

        Item {
            id: ambientSource
            anchors.fill: parent
            anchors.margins: -root.s(16)

            layer.enabled: ambientBackground.visible
            layer.effect: MultiEffect {
                autoPaddingEnabled: false
                blurEnabled: true
                blur: 1.0
                blurMax: 16
            }

            Rectangle {
                anchors.fill: parent
                visible: root.isPreview
                gradient: Gradient {
                    orientation: root.isVertical ? Gradient.Vertical : Gradient.Horizontal
                    GradientStop { position: 0.0; color: ThemeBackend.mauve }
                    GradientStop { position: 1.0; color: ThemeBackend.blue }
                }
            }

            BoundedImage {
                id: ambientArt
                anchors.centerIn: parent
                width: root.isVertical ? parent.width : parent.width * 0.8
                height: root.isVertical ? parent.height * 0.8 : parent.height
                source: root.ambientArtUrl
                fillMode: Image.PreserveAspectCrop
            }

            ShaderEffectSource {
                anchors.left: parent.left
                anchors.top: parent.top
                width: root.isVertical ? parent.width : ambientArt.x + 1
                height: root.isVertical ? ambientArt.y + 1 : parent.height
                sourceItem: ambientArt
                sourceRect: root.isVertical ? Qt.rect(0, 0, ambientArt.width, 1) : Qt.rect(0, 0, 1, ambientArt.height)
            }

            ShaderEffectSource {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: root.isVertical ? parent.width : ambientArt.x + 1
                height: root.isVertical ? ambientArt.y + 1 : parent.height
                sourceItem: ambientArt
                sourceRect: root.isVertical ? Qt.rect(0, ambientArt.height - 1, ambientArt.width, 1) : Qt.rect(ambientArt.width - 1, 0, 1, ambientArt.height)
            }
        }

        Rectangle {
            anchors.fill: parent
            color: ThemeBackend.base
            opacity: 0.52
        }
    }

    Loader {
        active: root.isChristmas
        anchors.fill: parent
        sourceComponent: Component {
            MediaChristmasDecor {
                u: root.christmasUnit
                running: root.christmasRunning
                snowVisible: root.isMediaActive
                snowMoving: root.isPlaying
                showProgress: root.isMediaActive && !root.isVertical
                showGarland: !root.isVertical
                progress: root.playProgress
                cornerInset: Math.min(root.height / 2, (root.module && root.module.radius !== undefined) ? root.module.radius : ThemeBackend.borderRadius) * 0.8
                sideInset: root.s(8)
            }
        }
    }

    Loader {
        anchors.fill: parent
        sourceComponent: root.isMini ? miniBody : (root.isVertical ? verticalBody : horizontalBody)
    }

    component ChristmasHat: SantaHat {
        u: root.christmasUnit * 0.75
        swaying: root.christmasRunning
        baseRotation: root.isVertical ? 6 : 14
        x: root.isVertical ? (root.s(root.isCompact ? 26 : 28) - width) / 2 + root.s(1) : -root.s(3)
        y: -height + root.s(root.isCompact ? 5 : 6)
        z: 5
    }

    component ButtonDecor: Loader {
        id: buttonDecor
        property color bulbColor: Festive.red
        property int seed: 1
        anchors.fill: parent
        active: root.isChristmas
        sourceComponent: FestivePillDecor {
            radius: buttonDecor.parent ? buttonDecor.parent.cornerRadius : 0
            u: root.s(1)
            compact: true
            hovered: buttonDecor.parent ? buttonDecor.parent.isHoveredOrHighlighted : false
            running: root.christmasRunning
            mirrored: I18n.rtl
            seed: buttonDecor.seed
            bulbColor: buttonDecor.bulbColor
            bulbPeriod: 1100 + buttonDecor.seed * 90
            showHolly: false
            showSparkle: false
            showGarland: false
            showHat: false
        }
    }

    Component {
        id: horizontalBody

        Item {
            Item {
                id: mediaLayoutContainer
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: root.sidePadding
                anchors.right: parent.right
                anchors.rightMargin: root.sidePadding
                height: parent.height
                clip: true

                Row {
                    id: innerMediaLayout
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: root.innerSpacing

                    MouseArea {
                        id: mediaInfoMouse
                        width: infoLayout.implicitWidth
                        height: mediaLayoutContainer.height
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.togglePanel("music")

                        Row {
                            id: infoLayout
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: root.s(root.isCompact ? 8 : 10)
                            transformOrigin: Item.Left

                            scale: mediaInfoMouse.containsMouse ? 1.01 : 1.0
                            Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }

                            Rectangle {
                                id: mediaThumbBox
                                visible: root.showIcon
                                width: root.s(root.isCompact ? 26 : 28)
                                height: root.s(root.isCompact ? 26 : 28)
                                radius: root.s(root.isCompact ? 9 : 10)
                                color: mediaThumbGlass.active ? "transparent" : (root.isCompact ? Qt.lighter(ThemeBackend.surface1, 1.1) : ThemeBackend.surface1)
                                clip: !mediaThumbGlass.active && !root.isChristmas
                                anchors.verticalCenter: parent.verticalCenter

                                GlassFill {
                                    id: mediaThumbGlass
                                    anchors.fill: parent
                                    radius: parent.radius
                                    tintColor: ThemeBackend.surface1
                                    tintAmount: 0.3
                                }

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰎈"
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: root.s(root.isCompact ? 13 : 14)
                                    color: root.isCompact ? ThemeBackend.text : ThemeBackend.subtext0
                                    visible: !root.hasArt
                                }

                                BoundedImage {
                                    id: mediaArtImg
                                    anchors.fill: parent
                                    source: root.hasArt ? (MprisController.artUrl.startsWith("file://") || MprisController.artUrl.startsWith("http") ? MprisController.artUrl : "file://" + MprisController.artUrl) : ""
                                    fillMode: Image.PreserveAspectCrop
                                    visible: false
                                }

                                MultiEffect {
                                    anchors.fill: mediaArtImg
                                    source: mediaArtImg
                                    maskEnabled: true
                                    maskSource: mediaArtMask
                                    maskThresholdMin: 0.5
                                    maskSpreadAtMin: 1.0
                                    visible: root.hasArt && mediaArtImg.status === Image.Ready
                                }

                                Item {
                                    id: mediaArtMask
                                    anchors.fill: parent
                                    layer.enabled: true
                                    visible: false

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: mediaThumbBox.radius
                                        color: "black"
                                    }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: parent.radius
                                    color: ThemeBackend.surface0
                                    opacity: 0.15
                                    visible: root.hasArt && mediaArtImg.status === Image.Ready
                                }

                                Loader {
                                    z: 5
                                    active: root.hatOnThumb
                                    sourceComponent: ChristmasHat {}
                                }
                            }

                            Column {
                                spacing: -2
                                anchors.verticalCenter: parent.verticalCenter
                                width: root.colWidth

                                MarqueeText {
                                    width: parent.width
                                    text: root.isPreview ? I18n.t("guide.bar.media.preview.title", "Song title") : (isMediaActive ? (player ? player.trackTitle : "") : I18n.t("music.nothing_playing"))
                                    color: ThemeBackend.text
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.Black
                                    font.pixelSize: root.s(root.isCompact ? 11 : 12)
                                    marqueeSpacing: root.s(40)
                                    speed: 30
                                    active: Boolean(root.visible && (!barWindow || barWindow.visible) && (!module || module.moduleActive) && root.isPlaying)
                                }

                                Text {
                                    text: root.infoMode === "author"
                                        ? (root.isPreview ? I18n.t("guide.bar.media.preview.author", "Song author") : (isMediaActive && player ? (player.trackArtist || "") : ""))
                                        : (root.isPreview ? "01:24 / 03:42" : (isMediaActive && player ? (MprisController.formatTime(MprisController.livePosition) + " / " + MprisController.formatLength(player)) : ""))
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.Black
                                    font.pixelSize: root.s(root.isCompact ? 9 : 10)
                                    color: root.isCompact ? ThemeBackend.overlay2 : ThemeBackend.subtext0
                                    width: parent.width
                                    elide: Text.ElideRight
                                    visible: isMediaActive
                                }
                            }
                        }
                    }

                    Row {
                        id: buttonRow
                        visible: root.showControls
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: root.btnSpacing

                        IconButton {
                            id: prevMediaButton
                            height: root.s(root.isCompact ? 28 : 30)
                            width: root.s(root.isCompact ? 28 : 30)
                            cornerRadius: root.s(root.isCompact ? 9 : 10)
                            buttonIcon: "󰒮"
                            iconFontSize: root.s(root.isCompact ? 7 : 8)
                            accentColor: root.buttonFill
                            bgOpacity: ThemeBackend.liquidGlass ? 1.0 : root.barOpacity
                            textColor: isHoveredOrHighlighted ? ThemeBackend.text : (root.isCompact ? ThemeBackend.subtext0 : ThemeBackend.overlay2)
                            anchors.verticalCenter: parent.verticalCenter
                            onClicked: if (player && player.canGoPrevious) player.previous()

                            ButtonDecor {
                                bulbColor: Festive.red
                                seed: 3
                            }
                        }

                        IconButton {
                            id: playMediaButton
                            height: root.s(root.isCompact ? 28 : 30)
                            width: root.s(root.isCompact ? 28 : 30)
                            cornerRadius: root.s(root.isCompact ? 9 : 10)
                            buttonIcon: root.isPlaying ? "󰏤" : "󰐊"
                            iconFontSize: root.s(root.isCompact ? 9 : 10)
                            accentColor: root.buttonFill
                            bgOpacity: ThemeBackend.liquidGlass ? 1.0 : root.barOpacity
                            textColor: isHoveredOrHighlighted ? ThemeBackend.green : (root.isCompact ? Qt.lighter(ThemeBackend.text, 1.1) : ThemeBackend.text)
                            anchors.verticalCenter: parent.verticalCenter
                            onClicked: if (player && player.canTogglePlaying) player.togglePlaying()

                            ButtonDecor {
                                bulbColor: Festive.gold
                                seed: 5
                            }

                            Loader {
                                z: 5
                                active: root.hatOnPlay
                                sourceComponent: ChristmasHat {}
                            }
                        }

                        IconButton {
                            id: nextMediaButton
                            height: root.s(root.isCompact ? 28 : 30)
                            width: root.s(root.isCompact ? 28 : 30)
                            cornerRadius: root.s(root.isCompact ? 9 : 10)
                            buttonIcon: "󰒭"
                            iconFontSize: root.s(root.isCompact ? 7 : 8)
                            accentColor: root.buttonFill
                            bgOpacity: ThemeBackend.liquidGlass ? 1.0 : root.barOpacity
                            textColor: isHoveredOrHighlighted ? ThemeBackend.text : (root.isCompact ? ThemeBackend.subtext0 : ThemeBackend.overlay2)
                            anchors.verticalCenter: parent.verticalCenter
                            onClicked: if (player && player.canGoNext) player.next()

                            ButtonDecor {
                                bulbColor: Festive.green
                                seed: 7
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: verticalBody

        Item {
            MouseArea {
                id: widgetMouse
                anchors.fill: parent
                enabled: !root.isPreview
                hoverEnabled: !root.isPreview
                cursorShape: Qt.PointingHandCursor
                onEntered: {
                    let pt = root.anchorPointFor(module ? module : root);
                    SideMusicController.itemEntered(barWindow ? barWindow.screen : null, pt.x, pt.y, root.isRightBar, false, true);
                }
                onExited: {
                    SideMusicController.itemExited();
                }
                onClicked: {
                    let pt = root.anchorPointFor(module ? module : root);
                    SideMusicController.toggle(barWindow ? barWindow.screen : null, pt.x, pt.y, root.isRightBar, false, true);
                }
            }

            Column {
                id: baseCol
                anchors.centerIn: parent
                anchors.verticalCenterOffset: root.hatRoom / 2
                spacing: root.s(root.isCompact ? 4 : 5)

                Rectangle {
                    id: thumbBox
                    visible: root.showIcon
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: root.s(root.isCompact ? 26 : 28)
                    height: root.s(root.isCompact ? 26 : 28)
                    radius: root.s(root.isCompact ? 7 : 8)
                    color: sideThumbGlass.active ? "transparent" : (root.isCompact ? Qt.lighter(ThemeBackend.surface1, 1.1) : ThemeBackend.surface1)
                    clip: !sideThumbGlass.active && !root.isChristmas

                    GlassFill {
                        id: sideThumbGlass
                        anchors.fill: parent
                        radius: parent.radius
                        tintColor: ThemeBackend.surface1
                        tintAmount: 0.3
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "󰎈"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: root.s(root.isCompact ? 12 : 13)
                        color: root.isCompact ? ThemeBackend.text : ThemeBackend.subtext0
                        visible: !isMediaActive || root.activeArtUrl === ""
                    }

                    BoundedImage {
                        id: sideArtImg
                        anchors.fill: parent
                        source: isMediaActive ? root.activeArtUrl : ""
                        fillMode: Image.PreserveAspectCrop
                        visible: false
                    }

                    MultiEffect {
                        anchors.fill: sideArtImg
                        source: sideArtImg
                        maskEnabled: true
                        maskSource: sideArtMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1.0
                        visible: isMediaActive && root.activeArtUrl !== "" && sideArtImg.status === Image.Ready
                    }

                    Item {
                        id: sideArtMask
                        anchors.fill: parent
                        layer.enabled: true
                        visible: false

                        Rectangle {
                            anchors.fill: parent
                            radius: thumbBox.radius
                            color: "black"
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: ThemeBackend.surface0
                        opacity: 0.15
                        visible: isMediaActive && root.activeArtUrl !== "" && sideArtImg.status === Image.Ready
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.togglePanel("music")
                    }

                    Loader {
                        z: 5
                        active: root.hatOnThumb
                        sourceComponent: ChristmasHat {}
                    }
                }

                Column {
                    visible: root.showControls
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: root.s(root.isCompact ? 3 : 4)

                    IconButton {
                        width: root.s(root.isCompact ? 24 : 26)
                        height: root.s(root.isCompact ? 24 : 26)
                        cornerRadius: root.s(root.isCompact ? 7 : 8)
                        buttonIcon: "󰒮"
                        iconFontSize: root.s(root.isCompact ? 6 : 7)
                        accentColor: root.buttonFill
                        bgOpacity: ThemeBackend.liquidGlass ? 1.0 : root.barOpacity
                        textColor: isHoveredOrHighlighted ? ThemeBackend.text : (root.isCompact ? ThemeBackend.subtext0 : ThemeBackend.overlay2)
                        anchors.horizontalCenter: parent.horizontalCenter
                        onClicked: if (targetPlayer && targetPlayer.canGoPrevious) targetPlayer.previous()

                        ButtonDecor {
                            bulbColor: Festive.red
                            seed: 3
                        }
                    }

                    IconButton {
                        width: root.s(root.isCompact ? 26 : 28)
                        height: root.s(root.isCompact ? 26 : 28)
                        cornerRadius: root.s(root.isCompact ? 7 : 8)
                        buttonIcon: (isMediaActive && isPlaying) ? "󰏤" : "󰐊"
                        iconFontSize: root.s(root.isCompact ? 8 : 9)
                        accentColor: root.buttonFill
                        bgOpacity: ThemeBackend.liquidGlass ? 1.0 : root.barOpacity
                        textColor: isHoveredOrHighlighted ? ThemeBackend.green : (root.isCompact ? Qt.lighter(ThemeBackend.text, 1.1) : ThemeBackend.text)
                        anchors.horizontalCenter: parent.horizontalCenter
                        onClicked: if (targetPlayer && targetPlayer.canTogglePlaying) targetPlayer.togglePlaying()

                        ButtonDecor {
                            bulbColor: Festive.gold
                            seed: 5
                        }

                        Loader {
                            z: 5
                            active: root.hatOnPlay
                            sourceComponent: ChristmasHat {}
                        }
                    }

                    IconButton {
                        width: root.s(root.isCompact ? 24 : 26)
                        height: root.s(root.isCompact ? 24 : 26)
                        cornerRadius: root.s(root.isCompact ? 7 : 8)
                        buttonIcon: "󰒭"
                        iconFontSize: root.s(root.isCompact ? 6 : 7)
                        accentColor: root.buttonFill
                        bgOpacity: ThemeBackend.liquidGlass ? 1.0 : root.barOpacity
                        textColor: isHoveredOrHighlighted ? ThemeBackend.text : (root.isCompact ? ThemeBackend.subtext0 : ThemeBackend.overlay2)
                        anchors.horizontalCenter: parent.horizontalCenter
                        onClicked: if (targetPlayer && targetPlayer.canGoNext) targetPlayer.next()

                        ButtonDecor {
                            bulbColor: Festive.green
                            seed: 7
                        }
                    }
                }
            }
        }
    }

    Component {
        id: miniBody

        Item {
            ClickButton {
                id: miniPill
                anchors.centerIn: parent
                width: root.isVertical ? root.miniPillThickness : root.miniPillLength
                height: root.isVertical ? root.miniPillLength : root.miniPillThickness
                cornerRadius: root.miniPillRadius
                horizontalPadding: 0
                accentColor: root.isCompact ? Qt.lighter(root.miniAccent, 1.08) : root.miniAccent
                textColor: ThemeBackend.base
                enabled: !root.isPreview

                onIsHoveredOrHighlightedChanged: {
                    if (!root.isVertical || root.isPreview) return;
                    if (isHoveredOrHighlighted) {
                        let pt = root.anchorPointFor(module ? module : root);
                        SideMusicController.itemEntered(barWindow ? barWindow.screen : null, pt.x, pt.y, root.isRightBar, false, true);
                    } else {
                        SideMusicController.itemExited();
                    }
                }

                onClicked: {
                    if (!root.isVertical) {
                        root.togglePanel("music");
                        return;
                    }
                    let pt = root.anchorPointFor(module ? module : root);
                    SideMusicController.toggle(barWindow ? barWindow.screen : null, pt.x, pt.y, root.isRightBar, false, true);
                }

                Grid {
                    x: root.isVertical ? (parent.width - width) / 2 : (I18n.rtl ? parent.width - width - root.miniLeadPad : root.miniLeadPad)
                    y: (parent.height - height) / 2
                    columns: root.isVertical ? 1 : 2
                    columnSpacing: root.miniGap
                    rowSpacing: root.miniGap
                    layoutDirection: I18n.layoutDirection
                    horizontalItemAlignment: Grid.AlignHCenter
                    verticalItemAlignment: Grid.AlignVCenter

                    Rectangle {
                        id: miniThumb
                        visible: root.miniShowThumb
                        width: root.miniThumbSize
                        height: root.miniThumbSize
                        radius: Math.max(root.s(4), root.miniPillRadius - root.miniThumbInset)
                        color: Qt.alpha(ThemeBackend.crust, 0.18)

                        Text {
                            anchors.centerIn: parent
                            text: "󰎈"
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: root.s(root.isCompact ? 11 : 12)
                            color: miniPill.displayTextColor
                            visible: !miniArtEffect.visible
                        }

                        BoundedImage {
                            id: miniArtImg
                            anchors.fill: parent
                            source: root.ambientArtUrl
                            fillMode: Image.PreserveAspectCrop
                            visible: false
                        }

                        MultiEffect {
                            id: miniArtEffect
                            anchors.fill: miniArtImg
                            source: miniArtImg
                            maskEnabled: true
                            maskSource: miniArtMask
                            maskThresholdMin: 0.5
                            maskSpreadAtMin: 1.0
                            visible: root.ambientArtUrl !== "" && miniArtImg.status === Image.Ready
                        }

                        Item {
                            id: miniArtMask
                            anchors.fill: parent
                            layer.enabled: true
                            visible: false

                            Rectangle {
                                anchors.fill: parent
                                radius: miniThumb.radius
                                color: "black"
                            }
                        }
                    }

                    Text {
                        visible: root.miniShowTime
                        width: root.isVertical ? Math.min(Math.ceil(miniTimeMetrics.width), miniPill.width - root.s(4)) : Math.ceil(miniTimeMetrics.width)
                        text: root.miniTimeText
                        font.family: ThemeBackend.fontFamily
                        font.weight: Font.Bold
                        font.pixelSize: root.miniFontSize
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: root.s(6)
                        horizontalAlignment: Text.AlignHCenter
                        color: miniPill.displayTextColor
                    }
                }
            }
        }
    }
}
