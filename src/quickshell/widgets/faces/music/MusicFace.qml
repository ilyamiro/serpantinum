import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "../../../reusables"
import "../../../reusables/inputs"
import "../../../"
import "../christmas"
import "../../../bar/faces/christmas"

Item {
    id: root
    anchors.fill: parent

    property bool previewMode: false
    property real surfaceOpacity: 1.0

    readonly property bool christmasRunning: Festive.decorations && root.visible && !root.previewMode
    readonly property real decorU: Math.max(0.5, Math.min(root.width, root.height) / 140)

    property real minWidth: 150
    property real minHeight: 64
    property real maxWidth: 800
    property real maxHeight: 300
    property real minAspect: 2.4
    property real maxAspect: 4.4

    property real dynMargin: Math.max(6, Math.min(24, root.height * 0.12))
    property real dynSpacing: Math.max(4, Math.min(20, root.height * 0.08))
    property real btnSize: Math.max(18, Math.min(56, root.height * 0.24))
    property real iconSize: Math.round(btnSize * 0.3)
    property real titleSize: Math.max(10, Math.min(24, root.height * 0.14))
    property real subSize: Math.max(8, Math.min(16, root.height * 0.1))

    property bool showArt: true
    property bool showTime: true
    property bool showArtist: true
    property bool showBars: true
    property bool showVisualizer: true

    property bool isVisVisible: visible && showBars && showVisualizer && !previewMode

    SubscriptionGate {
        id: spectrumGate
        target: Spectrum
        acquire: "registerConsumer"
        release: "unregisterConsumer"
        wanted: root.isVisVisible
    }

    function updateVisibility() {
        if (height >= 65 && width >= 180) showArt = true;
        else if (height <= 58 || width <= 170) showArt = false;

        if (height >= 85) showTime = true;
        else if (height <= 76) showTime = false;

        if (height >= 65) showArtist = true;
        else if (height <= 58) showArtist = false;

        if (height >= 55) showBars = true;
        else if (height <= 48) showBars = false;
    }

    Component.onCompleted: updateVisibility()

    onHeightChanged: updateVisibility()
    onWidthChanged: updateVisibility()

    property var player: MprisController.activePlayer
    property bool isMediaActive: player !== null && player.playbackState !== MprisPlaybackState.Stopped && player.trackTitle !== ""

    property int barCount: 40
    property real barSpacing: Math.max(2, Math.floor(width * 0.008))
    property real qWidth: Math.round(width / 20) * 20
    property int activeBars: Math.min(barCount, Math.max(4, Math.floor(qWidth / (5 + barSpacing))))

    function formatTime(sec) {
        sec = Math.floor(sec || 0);
        let m = Math.floor(sec / 60), s = sec % 60;
        return (m < 10 ? "0" : "") + m + ":" + (s < 10 ? "0" : "") + s;
    }

    Rectangle {
        id: bgContainer
        anchors.fill: parent
        color: Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity * root.surfaceOpacity)
        radius: ThemeBackend.borderRadius

        WallpaperBlur {
            z: -1
            opacity: root.surfaceOpacity
            anchors.fill: parent
            radius: parent.radius
        }

        Loader {
            active: Festive.decorations
            opacity: root.surfaceOpacity
            anchors.fill: parent
            sourceComponent: Rectangle {
                radius: bgContainer.radius
                enabled: false
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.rgba(Festive.green.r, Festive.green.g, Festive.green.b, 0.08) }
                    GradientStop { position: 0.5; color: Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.04) }
                    GradientStop { position: 1.0; color: Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.08) }
                }
            }
        }

        Rectangle {
            id: bgMask
            anchors.fill: parent
            radius: bgContainer.radius
            visible: false
            layer.enabled: root.visible && root.showBars && root.showVisualizer && width > 0 && height > 0
        }

        Item {
            anchors.fill: parent
            visible: root.showBars && root.showVisualizer
            layer.enabled: bgMask.layer.enabled
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: bgMask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1.0
            }

            Visualizer {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: Math.max(20, parent.height * 0.55)
                active: spectrumGate.active
                count: root.activeBars
                spacing: root.barSpacing
                rise: 0.5
                fall: 0.5
                color: Festive.decorations ? Festive.red : ThemeBackend.mauve

                maxLength: height * 0.85 * 0.55
                opacityBase: 0.08
                opacityRange: 0.12 * 0.55
            }
        }

        Item {
            anchors.fill: parent
            anchors.margins: root.dynMargin

            Rectangle {
                id: artRect
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: root.showArt ? Math.min(200, root.height - root.dynMargin * 2) : 0
                height: width
                radius: ThemeBackend.borderRadius
                color: Qt.alpha(ThemeBackend.surface1, ThemeBackend.elementOpacity)
                visible: root.showArt

                Text {
                    anchors.centerIn: parent
                    text: "󰎈"
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: parent.width * 0.35
                    color: ThemeBackend.subtext0
                    visible: !root.isMediaActive || !MprisController.artUrl
                }

                Rectangle {
                    id: artMask
                    anchors.fill: parent
                    radius: artRect.radius
                    visible: false
                    layer.enabled: root.visible && root.showArt && artImg.opacity > 0.001 && width > 0 && height > 0
                }

                Item {
                    id: artMaskedContainer
                    anchors.fill: parent
                    visible: artImg.opacity > 0.001
                    layer.enabled: artMask.layer.enabled
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: artMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1.0
                    }

                    BoundedImage {
                        id: artImg
                        anchors.fill: parent
                        source: (root.isMediaActive && MprisController.artUrl) ? (MprisController.artUrl.startsWith("file://") || MprisController.artUrl.startsWith("http") ? MprisController.artUrl : "file://" + MprisController.artUrl) : ""
                        fillMode: Image.PreserveAspectCrop
                        opacity: (root.isMediaActive && status === Image.Ready && MprisController.artUrl !== "") ? 1.0 : 0.0
                        Behavior on opacity { NumberAnimation { duration: 250 } }
                    }
                }

                Loader {
                    active: Festive.decorations
                    anchors.fill: parent
                    z: 5
                    sourceComponent: Item {
                        anchors.fill: parent
                        enabled: false

                        Rectangle {
                            anchors.fill: parent
                            radius: artRect.radius
                            color: "transparent"
                            border.width: Math.max(1, 1.4 * root.decorU)
                            border.color: Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.72)
                        }

                        SantaHat {
                            id: artSantaHat
                            u: Math.max(0.45, Math.min(1.05, artRect.width / 58))
                            swaying: root.christmasRunning && artRect.visible
                            baseRotation: I18n.rtl ? 16 : -16
                            x: I18n.rtl
                                ? Math.min(parent.width + root.dynMargin - width, parent.width - width * 0.78)
                                : Math.max(-root.dynMargin, -width * 0.22)
                            y: Math.max(-root.dynMargin, -height * 0.34)
                            transform: Scale {
                                origin.x: artSantaHat.width / 2
                                xScale: I18n.rtl ? -1 : 1
                            }
                        }
                    }
                }
            }

            Item {
                id: detailsColumn
                anchors.left: root.showArt ? artRect.right : parent.left
                anchors.leftMargin: root.showArt ? root.dynSpacing : 0
                anchors.right: parent.right
                anchors.top: root.showArt ? artRect.top : parent.top
                anchors.bottom: root.showArt ? artRect.bottom : parent.bottom

                MarqueeText {
                    id: titleClip
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    text: root.isMediaActive ? (MprisController.trackTitle || I18n.t("music.unknown_track", "Unknown track")) : I18n.t("music.nothing_playing")
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.Black
                    font.pixelSize: root.titleSize
                    marqueeSpacing: 30
                    active: root.isMediaActive
                }

                Text {
                    id: artistText
                    anchors.top: titleClip.bottom
                    anchors.topMargin: Math.max(1, root.dynSpacing * 0.2)
                    anchors.left: parent.left
                    anchors.right: parent.right
                    text: root.isMediaActive ? (MprisController.trackArtist || I18n.t("music.unknown_artist", "Unknown artist")) : ""
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.Medium
                    font.pixelSize: root.subSize
                    color: ThemeBackend.subtext1
                    elide: Text.ElideRight
                    visible: root.isMediaActive && root.showArtist
                }

                RowLayout {
                    id: controlsRow
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    spacing: Math.max(2, root.dynSpacing * 0.5)

                    IconButton {
                        Layout.preferredWidth: root.btnSize
                        Layout.preferredHeight: root.btnSize
                        Layout.minimumWidth: 0
                        Layout.minimumHeight: 0
                        cornerRadius: Math.max(4, root.btnSize * 0.2)
                        buttonIcon: "󰒮"
                        iconFontSize: root.iconSize
                        accentColor: ThemeBackend.surface1
                        bgOpacity: ThemeBackend.liquidGlass ? 1.0 : ThemeBackend.elementOpacity
                        textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2
                        onClicked: if (root.player && root.player.canGoPrevious) root.player.previous()
                    }

                    Item {
                        Layout.preferredWidth: root.btnSize
                        Layout.preferredHeight: root.btnSize
                        Layout.minimumWidth: 0
                        Layout.minimumHeight: 0

                        Loader {
                            active: Festive.decorations
                            anchors.fill: parent
                            z: -1
                            sourceComponent: WidgetControlGlow {
                                glowColor: Festive.red
                                activeGlow: root.isMediaActive && MprisController.isPlaying
                                running: root.christmasRunning
                                spreadX: 18
                                spreadY: 16
                            }
                        }

                        IconButton {
                            anchors.fill: parent
                            cornerRadius: Math.max(4, root.btnSize * 0.2)
                            buttonIcon: (root.isMediaActive && MprisController.isPlaying) ? "󰏤" : "󰐊"
                            iconFontSize: root.iconSize
                            accentColor: Festive.decorations ? Qt.tint(ThemeBackend.surface1, Qt.rgba(Festive.red.r, Festive.red.g, Festive.red.b, 0.35)) : ThemeBackend.surface1
                            bgOpacity: ThemeBackend.liquidGlass ? 1.0 : ThemeBackend.elementOpacity
                            textColor: Festive.decorations ? (isHoveredOrHighlighted ? Festive.gold : ((root.isMediaActive && MprisController.isPlaying) ? Festive.gold : Festive.snow)) : (isHoveredOrHighlighted ? ThemeBackend.green : ThemeBackend.text)
                            onClicked: if (root.player && root.player.canTogglePlaying) root.player.togglePlaying()
                        }

                        Loader {
                            active: Festive.decorations
                            anchors.fill: parent
                            z: 10
                            sourceComponent: WidgetControlOver {
                                detailKind: "bow"
                                showSnowCap: true
                                running: root.christmasRunning
                                accentColor: Festive.red
                                seed: 161
                            }
                        }
                    }

                    IconButton {
                        Layout.preferredWidth: root.btnSize
                        Layout.preferredHeight: root.btnSize
                        Layout.minimumWidth: 0
                        Layout.minimumHeight: 0
                        cornerRadius: Math.max(4, root.btnSize * 0.2)
                        buttonIcon: "󰒭"
                        iconFontSize: root.iconSize
                        accentColor: ThemeBackend.surface1
                        bgOpacity: ThemeBackend.liquidGlass ? 1.0 : ThemeBackend.elementOpacity
                        textColor: isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.overlay2
                        onClicked: if (root.player && root.player.canGoNext) root.player.next()
                    }
                }

                Item {
                    id: middleArea
                    anchors.top: artistText.visible ? artistText.bottom : titleClip.bottom
                    anchors.bottom: controlsRow.top
                    anchors.left: parent.left
                    anchors.right: parent.right

                    RowLayout {
                        id: seekRow
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: Math.max(14, Math.round(root.subSize * 1.2))
                        spacing: Math.max(4, root.dynSpacing * 0.4)
                        visible: root.showTime && root.isMediaActive

                        Text {
                            text: root.isMediaActive && root.player ? root.formatTime(MprisController.livePosition) : "--:--"
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Bold
                            font.pixelSize: Math.max(7, root.subSize * 0.85)
                            color: ThemeBackend.subtext0
                            verticalAlignment: Text.AlignVCenter
                            Layout.alignment: Qt.AlignVCenter
                        }

                        WavySeekBar {
                            id: progBar
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.max(14, Math.round(root.subSize * 1.2))
                            Layout.maximumHeight: Math.max(14, Math.round(root.subSize * 1.2))
                            Layout.minimumWidth: 0
                            Layout.alignment: Qt.AlignVCenter
                            from: 0.0
                            to: root.player ? MprisController.trackLength(root.player) : 100.0
                            enabled: !MprisController.isLengthUnknown(root.player)
                            value: MprisController.livePosition
                            playing: root.player ? root.player.isPlaying : false
                            waveColor: Festive.decorations ? Festive.red : ThemeBackend.mauve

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
                                    if (!progBar.isDragging && !progBar.seekPending) {
                                        progBar.value = MprisController.livePosition;
                                    }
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

                        Text {
                            text: root.isMediaActive && root.player ? MprisController.formatLength(root.player) : "--:--"
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Bold
                            font.pixelSize: Math.max(7, root.subSize * 0.85)
                            color: ThemeBackend.subtext0
                            verticalAlignment: Text.AlignVCenter
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }
                }
            }
        }

        Loader {
            active: Festive.decorations
            anchors.fill: parent
            z: 20
            sourceComponent: Item {
                anchors.fill: parent
                enabled: false
                clip: true

                WidgetSnowCap {
                    anchors.fill: parent
                    u: root.decorU
                    radius: bgContainer.radius
                    thickness: 0.9
                    showIcicles: true
                    seed: 141
                }

                WidgetGarland {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    u: root.decorU
                    running: root.christmasRunning
                    inset: Math.max(bgContainer.radius * 0.85, 14 * root.decorU)
                    hookY: 2.5 * root.decorU
                    sag: 3.5 * root.decorU
                    bulbScale: 0.66
                    seed: 241
                }
            }
        }
    }
}
