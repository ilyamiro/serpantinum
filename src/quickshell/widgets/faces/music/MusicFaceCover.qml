import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Services.Mpris
import "../../../reusables"
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent

    property bool previewMode: false
    property bool showVisualizer: true
    property real surfaceOpacity: 1.0

    property real minWidth: 200
    property real minHeight: 180
    property real maxWidth: 640
    property real maxHeight: 640
    property real minAspect: 0.7
    property real maxAspect: 1.8

    readonly property real k: Math.max(0.6, Math.min(1.8, Math.min(root.width / 300, root.height / 300)))
    function u(v) { return v * root.k; }

    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode

    property var player: MprisController.activePlayer
    property bool isMediaActive: player !== null && player.playbackState !== MprisPlaybackState.Stopped && player.trackTitle !== ""
    readonly property string artSource: (root.isMediaActive && MprisController.artUrl) ? (MprisController.artUrl.startsWith("file://") || MprisController.artUrl.startsWith("http") ? MprisController.artUrl : "file://" + MprisController.artUrl) : ""

    SubscriptionGate {
        id: spectrumGate
        target: Spectrum
        acquire: "registerConsumer"
        release: "unregisterConsumer"
        wanted: root.visible && root.showVisualizer && !root.previewMode
    }

    function formatTime(sec) {
        sec = Math.floor(sec || 0);
        let m = Math.floor(sec / 60), s = sec % 60;
        return m + ":" + (s < 10 ? "0" : "") + s;
    }

    Rectangle {
        id: bgMask
        anchors.fill: parent
        radius: ThemeBackend.borderRadius
        antialiasing: true
        visible: false
        layer.enabled: root.visible && width > 0 && height > 0
        layer.smooth: true
        layer.samples: ThemeBackend.liquidGlass ? 4 : 0
    }

    Item {
        anchors.fill: parent
        layer.enabled: bgMask.layer.enabled
        layer.smooth: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: bgMask
            maskThresholdMin: ThemeBackend.liquidGlass ? 0.45 : 0.0
            maskSpreadAtMin: ThemeBackend.liquidGlass ? 0.12 : 1.0
        }

        Rectangle {
            anchors.fill: parent
            color: (ThemeBackend.liquidGlass && widgetBgBlur.active) ? "transparent" : Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity * root.surfaceOpacity)

            WallpaperBlur {
                id: widgetBgBlur
                z: -1
                surfaceEnabled: root.visible && !(artImg.opacity >= 0.999 && root.surfaceOpacity >= 0.999)
                opacity: root.surfaceOpacity
                anchors.fill: parent
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: parent.height * 0.18
            text: "󰎈"
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.u(64)
            color: ThemeBackend.surface2
            visible: artImg.opacity < 1
        }

        BoundedImage {
            id: artImg
            anchors.fill: parent
            source: root.artSource
            fillMode: Image.PreserveAspectCrop
            opacity: (status === Image.Ready && root.artSource !== "") ? root.surfaceOpacity : 0.0
            Behavior on opacity { NumberAnimation { duration: 250 } }
        }

        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.alpha(ThemeBackend.crust, 0.15 * root.surfaceOpacity) }
                GradientStop { position: 0.45; color: Qt.alpha(ThemeBackend.crust, 0.3 * root.surfaceOpacity) }
                GradientStop { position: 1.0; color: Qt.alpha(ThemeBackend.crust, 0.9 * root.surfaceOpacity) }
            }
        }

        Visualizer {
            visible: root.showVisualizer
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: root.u(28)
            active: spectrumGate.active
            count: Math.min(40, Math.max(4, Math.floor(Math.round(root.width / 20) * 20 / (5 + spacing))))
            spacing: Math.max(2, Math.floor(root.width * 0.008))
            rise: 0.5
            fall: 0.5
            color: Festive.decorations ? Festive.red : ThemeBackend.mauve
            opacityBase: 0.35
            opacityRange: 0.3
        }
    }

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: root.u(16)
        anchors.rightMargin: root.u(16)
        anchors.bottomMargin: root.u(root.showVisualizer ? 34 : 16)
        spacing: root.u(4)

        MarqueeText {
            Layout.fillWidth: true
            text: root.isMediaActive ? MprisController.trackTitle : I18n.t("music.nothing_playing")
            color: ThemeBackend.text
            font.family: ThemeBackend.fontFamily
            font.weight: Font.Bold
            font.pixelSize: root.u(16)
            marqueeSpacing: 30
            active: root.isMediaActive && !root.previewMode
        }

        Text {
            Layout.fillWidth: true
            text: root.isMediaActive ? (MprisController.trackArtist || "") : ""
            visible: text !== ""
            elide: Text.ElideRight
            color: ThemeBackend.subtext1
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.u(12)
        }

        WavySeekBar {
            id: progBar
            Layout.fillWidth: true
            Layout.leftMargin: -root.u(3)
            Layout.rightMargin: -root.u(3)
            Layout.preferredHeight: root.u(16)
            from: 0.0
            to: root.player ? root.player.length : 100.0
            value: MprisController.livePosition
            active: root.visible && !root.previewMode
            playing: root.player ? root.player.isPlaying : false
            waveColor: Festive.decorations ? Festive.red : ThemeBackend.mauve
            strokeWidth: handleSize * 0.5
            enabled: root.isMediaActive

            Loader {
                active: Festive.decorations
                anchors.fill: parent
                z: 10
                sourceComponent: MusicSeekCapDecor {
                    cy: progBar.cy
                    progressX: progBar.progressX
                    handleSize: progBar.handleSize
                    dragging: progBar.isDragging
                }
            }

            property bool seekPending: false

            Timer {
                id: seekTimer
                interval: 1000
                onTriggered: progBar.seekPending = false
            }

            Connections {
                target: MprisController
                function onLivePositionChanged() {
                    if (!progBar.isDragging && !progBar.seekPending) progBar.value = MprisController.livePosition;
                }
            }

            onMoved: val => {
                if (root.player && root.player.canSeek) {
                    progBar.seekPending = true;
                    seekTimer.restart();
                    progBar.value = val;
                    root.player.position = val;
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: root.u(34)

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                text: root.isMediaActive ? root.formatTime(MprisController.livePosition) : "--:--"
                color: ThemeBackend.liquidGlass ? ThemeBackend.subtext1 : ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Math.max(8, root.u(10))
                font.weight: Font.Bold
            }

            Row {
                anchors.centerIn: parent
                spacing: root.u(6)

                Repeater {
                    model: ["previous", "toggle", "next"]

                    IconButton {
                        required property string modelData
                        width: root.u(34)
                        height: root.u(34)
                        size: root.u(34)
                        cornerRadius: Math.max(4, width * 0.2)
                        buttonIcon: modelData === "previous" ? "󰒮" : modelData === "next" ? "󰒭" : ((root.isMediaActive && MprisController.isPlaying) ? "󰏤" : "󰐊")
                        iconFontSize: root.u(modelData === "toggle" ? 20 : 16)
                        accentColor: ThemeBackend.text
                        bgOpacity: isHoveredOrHighlighted ? 0.12 : 0.0
                        textColor: Festive.decorations && modelData === "toggle" ? Festive.gold : ThemeBackend.text
                        onClicked: {
                            if (!root.player) return;
                            if (modelData === "previous" && root.player.canGoPrevious) root.player.previous();
                            else if (modelData === "next" && root.player.canGoNext) root.player.next();
                            else if (modelData === "toggle" && root.player.canTogglePlaying) root.player.togglePlaying();
                        }
                    }
                }
            }

            Text {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                text: root.isMediaActive && root.player ? root.formatTime(root.player.length) : "--:--"
                color: ThemeBackend.liquidGlass ? ThemeBackend.subtext1 : ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Math.max(8, root.u(10))
                font.weight: Font.Bold
            }
        }
    }

    Loader {
        active: Festive.decorations
        anchors.fill: parent
        z: 10
        sourceComponent: WidgetCardDecor {
            running: root.christmasRunning
            cardRadius: bgMask.radius
            seed: 829
        }
    }
}
