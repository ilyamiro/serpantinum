import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Mpris
import "../reusables"
import "../"

PanelWindow {
    id: sideMusicPopout

    screen: SideMusicController.screen

    WlrLayershell.namespace: "sidemusic"
    WlrLayershell.layer: WlrLayer.Top
    focusable: false
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"

    mask: Region {
        item: (sideMusicPopout.isVisible || menuContainer.animProgress > 0.001) ? menuContainer : null
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    function s(val) { return (typeof Scaler !== "undefined") ? Scaler.s(val) : val; }

    property bool isVisible: SideMusicController.isVisible
    property real targetX: SideMusicController.targetX
    property real targetY: SideMusicController.targetY
    property bool alignRight: SideMusicController.alignRight
    property bool alignBottom: SideMusicController.alignBottom
    property bool isSideBar: SideMusicController.isSideBar

    property int configRevision: 0

    Connections {
        target: (typeof Config !== "undefined") ? Config : null
        function onSettingsLoaded() {
            SideMusicController.hide();
            sideMusicPopout.configRevision++;
        }
    }

    readonly property string barStyle: SurfaceRegistry.barStyle

    onBarStyleChanged: {
        if (mountedReady) SideMusicController.hide();
    }

    readonly property bool isFill: SurfaceRegistry.isFillBar
    readonly property bool isSolid: SurfaceRegistry.isSolidBar || SurfaceRegistry.isFillBar
    readonly property real barHeight: s(SurfaceRegistry.barRawHeight)
    property real cornerRadius: ThemeBackend.borderRadius || s(12)
    property real menuMargin: isSolid ? 0 : s(8)

    property bool mountedReady: false
    Component.onCompleted: Qt.callLater(function() { sideMusicPopout.mountedReady = true; })

    SpringProgress {
        id: reveal
        open: sideMusicPopout.mountedReady && sideMusicPopout.isVisible
        openDuration: 520
        closeDuration: 150
    }

    visible: reveal.active

    property real menuWidth: s(220)
    property real menuHeight: s(140)

    readonly property var playerList: MprisController.players
    readonly property var targetPlayer: MprisController.targetPlayer
    readonly property var playerOptions: MprisController.playerOptions
    readonly property int currentPlayerIndex: MprisController.currentPlayerIndex

    function selectPlayerByIndex(idx) {
        MprisController.selectPlayerByIndex(idx);
    }

    property bool isMediaActive: targetPlayer !== null && targetPlayer.playbackState !== MprisPlaybackState.Stopped && targetPlayer.trackTitle !== ""
    property bool isPlaying: targetPlayer ? (targetPlayer.playbackState === MprisPlaybackState.Playing || targetPlayer.isPlaying) : false

    readonly property bool ambientArtEnabled: {
        let dummy = configRevision;
        let bs = (typeof Config !== "undefined" && Config.rawSettings && Config.rawSettings.bar) ? Config.rawSettings.bar : {};
        return bs.mediaStyle === "ambient";
    }

    readonly property string artUrl: {
        if (!targetPlayer) return "";
        let url = (targetPlayer === MprisController.activePlayer) ? MprisController.artUrl : (targetPlayer.trackArtUrl || "");
        if (!url) return "";
        return (url.startsWith("file://") || url.startsWith("http")) ? url : "file://" + url;
    }

    property real currentLivePosition: {
        if (!targetPlayer) return 0.0;
        let pos = (targetPlayer === MprisController.activePlayer) ? MprisController.livePosition : targetPlayer.position;
        return (typeof pos === "number" && !isNaN(pos)) ? pos : 0.0;
    }

    Connections {
        target: sideMusicPopout.targetPlayer
        function onPositionChanged() {
            if (sideMusicPopout.targetPlayer && sideMusicPopout.targetPlayer !== MprisController.activePlayer) {
                let pos = sideMusicPopout.targetPlayer.position;
                sideMusicPopout.currentLivePosition = (typeof pos === "number" && !isNaN(pos)) ? pos : 0.0;
            }
        }
    }

    Timer {
        interval: 1000
        repeat: true
        running: sideMusicPopout.visible && sideMusicPopout.targetPlayer !== null && sideMusicPopout.isPlaying && sideMusicPopout.targetPlayer !== MprisController.activePlayer
        onTriggered: {
            if (sideMusicPopout.targetPlayer) {
                if (typeof sideMusicPopout.targetPlayer.positionChanged === "function") {
                    sideMusicPopout.targetPlayer.positionChanged();
                }
                let pos = sideMusicPopout.targetPlayer.position;
                sideMusicPopout.currentLivePosition = (typeof pos === "number" && !isNaN(pos)) ? pos : 0.0;
            }
        }
    }

    function formatTime(sec) {
        return MprisController.formatTime(sec);
    }

    property real clampedX: {
        let w = menuWidth;
        let x = 0;
        if (isSideBar) {
            if (alignRight) {
                let barEdge = (targetX > sideMusicPopout.width / 2) ? targetX : (sideMusicPopout.width - barHeight);
                x = isSolid ? (sideMusicPopout.width - barHeight - w) : (barEdge - w - menuMargin);
            } else {
                let barEdge = (targetX > 0 && targetX < sideMusicPopout.width / 2) ? targetX : barHeight;
                x = isSolid ? barHeight : (barEdge + menuMargin);
            }
        } else {
            x = targetX - (w / 2);
        }
        let edgeBound = (isSolid && !isSideBar) ? (cornerRadius + s(4)) : s(8);
        return Math.max(edgeBound, Math.min(sideMusicPopout.width - w - edgeBound, x));
    }

    property real clampedY: {
        let h = menuHeight;
        let y = 0;
        if (isSideBar) {
            y = targetY - (h / 2) + s(4);
        } else {
            if (alignBottom) {
                let barEdge = (targetY > sideMusicPopout.height / 2) ? targetY : (sideMusicPopout.height - barHeight);
                y = isSolid ? (sideMusicPopout.height - barHeight - h) : (barEdge - h - menuMargin);
            } else {
                let barEdge = (targetY > 0 && targetY < sideMusicPopout.height / 2) ? targetY : barHeight;
                y = isSolid ? barHeight : (barEdge + menuMargin);
            }
        }
        let edgeBound = (isSolid && isSideBar) ? (cornerRadius + s(4)) : s(8);
        return Math.max(edgeBound, Math.min(sideMusicPopout.height - h - edgeBound, y));
    }

    function surfaceRect() {
        return SurfaceRegistry.itemSurfaceRect(menuContainer, menuBox);
    }

    AttachedSurface {
        id: musicSurface
        kind: "music"
        visible: menuContainer.animProgress > 0.001 && menuContainer.width > 0 && menuContainer.height > 0
        opacity: menuContainer.opacity
        rects: [sideMusicPopout.surfaceRect()]
        filletRadius: (sideMusicPopout.isSolid && menuContainer.dynamicCornerRadius > 0.5) ? menuContainer.dynamicCornerRadius : 0
        attachTo: sideMusicPopout.isSolid ? ["bar"] : []
        publishShape: sideMusicPopout.isSolid
    }

    Item {
        id: ambientArtBackground
        x: musicSurface.x
        y: musicSurface.y
        width: musicSurface.width
        height: musicSurface.height
        readonly property bool shown: sideMusicPopout.ambientArtEnabled && sideMusicPopout.isMediaActive && sideMusicPopout.artUrl !== "" && popoutArt.status === Image.Ready
        opacity: musicSurface.opacity
        visible: musicSurface.visible && artFade.opacity > 0

        layer.enabled: visible
        layer.samplerName: "src"
        layer.effect: ShaderEffect {
            property vector2d itemSize: musicSurface.itemSize
            property real fillAlpha: 0
            property vector2d origin: musicSurface.origin
            property real smoothing: musicSurface.smoothing
            property real dpr: musicSurface.dpr
            property vector4d s0: musicSurface.s0
            property vector4d s1: musicSurface.s1
            property vector4d s2: musicSurface.s2
            property vector4d s3: musicSurface.s3
            property vector4d s4: musicSurface.s4
            property vector4d s5: musicSurface.s5
            property vector4d r0: musicSurface.r0
            property vector4d r1: musicSurface.r1
            property vector4d r2: musicSurface.r2
            property vector4d r3: musicSurface.r3
            property vector4d r4: musicSurface.r4
            property vector4d r5: musicSurface.r5
            property vector4d k0: musicSurface.k0
            property vector4d k1: musicSurface.k1
            property vector4d o0: musicSurface.o0
            property vector4d o1: musicSurface.o1
            fragmentShader: "file://" + Caching.serpantinumDir + "/assets/shaders/ui/surface_field_tex.frag.qsb"
        }

        Item {
            id: artFade
            anchors.fill: parent
            opacity: ambientArtBackground.shown ? (ThemeBackend.liquidGlass ? 0.62 : 1.0) : 0.0

            Behavior on opacity { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }

            BoundedImage {
                id: popoutArt
                anchors.fill: parent
                anchors.margins: -sideMusicPopout.s(16)
                source: sideMusicPopout.ambientArtEnabled ? sideMusicPopout.artUrl : ""
                fillMode: Image.PreserveAspectCrop
                visible: false
            }

            MultiEffect {
                anchors.fill: popoutArt
                source: popoutArt
                autoPaddingEnabled: false
                blurEnabled: true
                blur: 1.0
                blurMax: 16
            }

            Rectangle {
                anchors.fill: parent
                color: ThemeBackend.base
                opacity: ThemeBackend.liquidGlass ? 0.34 : 0.52
            }
        }
    }

    Item {
        id: menuContainer

        property real dynamicCornerRadius: sideMusicPopout.isSolid ? Math.max(0, Math.min(sideMusicPopout.cornerRadius, (sideMusicPopout.isSideBar ? width : height))) : 0

        readonly property real animProgress: reveal.value

        x: {
            if (sideMusicPopout.isSolid) {
                if (sideMusicPopout.isSideBar) {
                    if (sideMusicPopout.alignRight) {
                        return sideMusicPopout.clampedX + (sideMusicPopout.menuWidth - width);
                    }
                    return sideMusicPopout.clampedX;
                }
                return sideMusicPopout.clampedX;
            }
            let slideOffset = sideMusicPopout.s(16) * (1.0 - animProgress);
            if (sideMusicPopout.isSideBar) {
                return sideMusicPopout.alignRight ? (sideMusicPopout.clampedX + slideOffset) : (sideMusicPopout.clampedX - slideOffset);
            }
            return sideMusicPopout.clampedX;
        }

        y: {
            if (sideMusicPopout.isSolid) {
                if (!sideMusicPopout.isSideBar) {
                    if (sideMusicPopout.alignBottom) {
                        return sideMusicPopout.clampedY + (sideMusicPopout.menuHeight - height);
                    }
                    return sideMusicPopout.clampedY;
                }
                return sideMusicPopout.clampedY;
            }
            let slideOffset = sideMusicPopout.s(16) * (1.0 - animProgress);
            if (!sideMusicPopout.isSideBar) {
                return sideMusicPopout.alignBottom ? (sideMusicPopout.clampedY + slideOffset) : (sideMusicPopout.clampedY - slideOffset);
            }
            return sideMusicPopout.clampedY;
        }

        width: {
            if (sideMusicPopout.isSolid && sideMusicPopout.isSideBar) {
                return sideMusicPopout.menuWidth * animProgress;
            }
            return sideMusicPopout.menuWidth;
        }

        height: {
            if (sideMusicPopout.isSolid && !sideMusicPopout.isSideBar) {
                return sideMusicPopout.menuHeight * animProgress;
            }
            return sideMusicPopout.menuHeight;
        }

        opacity: sideMusicPopout.isSolid ? ((sideMusicPopout.isVisible || animProgress > 0.001) ? 1.0 : 0.0) : Math.max(0.0, Math.min(1.0, animProgress * 1.5))
        scale: !sideMusicPopout.isSolid ? (0.92 + (0.08 * animProgress)) : 1.0

        transformOrigin: {
            if (sideMusicPopout.isSideBar) {
                return sideMusicPopout.alignRight ? Item.Right : Item.Left;
            }
            return sideMusicPopout.alignBottom ? Item.Bottom : Item.Top;
        }

        Rectangle {
            id: menuBox
            anchors.fill: parent
            color: "transparent"
            radius: sideMusicPopout.cornerRadius
            readonly property bool flatCorners: sideMusicPopout.isSolid
            topLeftRadius: (flatCorners && (sideMusicPopout.isSideBar ? !sideMusicPopout.alignRight : !sideMusicPopout.alignBottom)) ? 0 : sideMusicPopout.cornerRadius
            topRightRadius: (flatCorners && (sideMusicPopout.isSideBar ? sideMusicPopout.alignRight : !sideMusicPopout.alignBottom)) ? 0 : sideMusicPopout.cornerRadius
            bottomLeftRadius: (flatCorners && (sideMusicPopout.isSideBar ? !sideMusicPopout.alignRight : sideMusicPopout.alignBottom)) ? 0 : sideMusicPopout.cornerRadius
            bottomRightRadius: (flatCorners && (sideMusicPopout.isSideBar ? sideMusicPopout.alignRight : sideMusicPopout.alignBottom)) ? 0 : sideMusicPopout.cornerRadius
            clip: true

            HoverHandler {
                id: menuHoverHandler
                onHoveredChanged: {
                    SideMusicController.menuHovered = hovered;
                    if (hovered) {
                        SideMusicController.cancelHide();
                    } else {
                        SideMusicController.requestHide();
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                preventStealing: true
            }

            ColumnLayout {
                width: sideMusicPopout.menuWidth - sideMusicPopout.s(24)
                height: sideMusicPopout.menuHeight - sideMusicPopout.s(16)
                anchors.top: (!sideMusicPopout.isSideBar && !sideMusicPopout.alignBottom) ? parent.top : undefined
                anchors.bottom: (!sideMusicPopout.isSideBar && sideMusicPopout.alignBottom) ? parent.bottom : undefined
                anchors.left: (sideMusicPopout.isSideBar && !sideMusicPopout.alignRight) ? parent.left : undefined
                anchors.right: (sideMusicPopout.isSideBar && sideMusicPopout.alignRight) ? parent.right : undefined
                anchors.horizontalCenter: sideMusicPopout.isSideBar ? parent.horizontalCenter : undefined
                anchors.verticalCenter: !sideMusicPopout.isSideBar ? parent.verticalCenter : undefined
                anchors.topMargin: sideMusicPopout.s(8)
                anchors.bottomMargin: sideMusicPopout.s(8)
                anchors.leftMargin: sideMusicPopout.s(12)
                anchors.rightMargin: sideMusicPopout.s(12)
                spacing: sideMusicPopout.s(4)

                MouseArea {
                    Layout.fillWidth: true
                    Layout.preferredHeight: titleSection.implicitHeight
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        ShellRouter.toggle("music", "", sideMusicPopout.screen);
                    }

                    ColumnLayout {
                        id: titleSection
                        anchors.fill: parent
                        spacing: sideMusicPopout.s(2)

                        MarqueeText {
                            Layout.fillWidth: true
                            Layout.preferredHeight: sideMusicPopout.s(18)
                            text: isMediaActive ? (targetPlayer ? targetPlayer.trackTitle : "") : I18n.t("music.nothing_playing")
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Black
                            font.pixelSize: sideMusicPopout.s(13)
                            marqueeSpacing: sideMusicPopout.s(40)
                            pauseDuration: 2500
                            speed: 25
                            active: menuHoverHandler.hovered
                        }

                        Text {
                            Layout.fillWidth: true
                            text: targetPlayer && targetPlayer.trackArtist ? targetPlayer.trackArtist : (targetPlayer ? targetPlayer.identity : "")
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Bold
                            font.pixelSize: sideMusicPopout.s(11)
                            color: ThemeBackend.subtext0
                            elide: Text.ElideRight
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: sideMusicPopout.s(6)

                    Dropdown {
                        id: sourceDropdown
                        visible: sideMusicPopout.playerList.length >= 2
                        Layout.preferredHeight: sideMusicPopout.s(22)
                        implicitHeight: sideMusicPopout.s(22)
                        implicitWidth: sideMusicPopout.s(150)
                        cornerRadius: ThemeBackend.borderRadius
                        options: sideMusicPopout.playerOptions
                        currentIndex: sideMusicPopout.currentPlayerIndex
                        fontPixelSize: sideMusicPopout.s(10)
                        iconSize: sideMusicPopout.s(11)
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface0
                        hoverColor: ThemeBackend.surface1
                        dropdownColor: ThemeBackend.mantle
                        borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                        textColor: ThemeBackend.text
                        activeTextColor: ThemeBackend.crust
                        onValueChanged: (index, value) => {
                            sideMusicPopout.selectPlayerByIndex(index);
                        }
                    }

                    ClickButton {
                        id: sourcePill
                        visible: sideMusicPopout.playerList.length < 2
                        Layout.preferredHeight: sideMusicPopout.s(20)
                        cornerRadius: ThemeBackend.borderRadius
                        horizontalPadding: sideMusicPopout.s(8)
                        buttonText: I18n.t("music.via_source", { "source": sideMusicPopout.targetPlayer ? (sideMusicPopout.targetPlayer.identity || sideMusicPopout.targetPlayer.desktopEntry || "Media") : I18n.t("music.offline") })
                        textFontSize: sideMusicPopout.s(10)
                        accentColor: ThemeBackend.surface0
                        textColor: ThemeBackend.overlay2
                    }
                }

                WavySeekBar {
                    id: popupProgBar
                    Layout.fillWidth: true
                    Layout.preferredHeight: sideMusicPopout.s(26)
                    Layout.alignment: Qt.AlignVCenter
                    from: 0.0
                    to: (targetPlayer && typeof targetPlayer.length === "number" && !isNaN(targetPlayer.length)) ? targetPlayer.length : 100.0
                    value: sideMusicPopout.currentLivePosition
                    playing: sideMusicPopout.isPlaying
                    waveColor: ThemeBackend.mauve

                    property bool seekPending: false

                    Timer {
                        id: seekDebounceTimer
                        interval: 800
                        onTriggered: popupProgBar.seekPending = false
                    }

                    Connections {
                        target: sideMusicPopout
                        function onCurrentLivePositionChanged() {
                            if (!popupProgBar.isDragging && !popupProgBar.seekPending) {
                                popupProgBar.value = sideMusicPopout.currentLivePosition;
                            }
                        }
                    }

                    onIsDraggingChanged: {
                        if (isDragging) SideMusicController.cancelHide();
                        else SideMusicController.requestHide();
                    }

                    onMoved: val => {
                        if (targetPlayer && targetPlayer.canSeek) {
                            popupProgBar.seekPending = true;
                            seekDebounceTimer.restart();
                            popupProgBar.value = val;
                            targetPlayer.position = val;
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: sideMusicPopout.formatTime(sideMusicPopout.currentLivePosition)
                        color: ThemeBackend.subtext1
                        font.family: ThemeBackend.fontFamily
                        font.bold: true
                        font.pixelSize: sideMusicPopout.s(9.5)
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    Text {
                        text: sideMusicPopout.formatTime(targetPlayer ? targetPlayer.length : 0)
                        color: ThemeBackend.subtext1
                        font.family: ThemeBackend.fontFamily
                        font.bold: true
                        font.pixelSize: sideMusicPopout.s(9.5)
                    }
                }
            }
        }
    }
}
