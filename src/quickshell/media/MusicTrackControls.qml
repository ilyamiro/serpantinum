import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import "../"
import "../reusables"
import "../reusables/media"

ColumnLayout {
    id: controls
    required property var root
    Layout.fillWidth: true
    Layout.alignment: Qt.AlignVCenter
    Layout.topMargin: -root.s(14)
    spacing: root.s(12)

    ColumnLayout {
        z: 1
        Layout.fillWidth: true
        Layout.preferredWidth: 0
        spacing: root.s(6)
        opacity: root.introText
        transform: Translate { x: root.s(25) * (1 - root.introText) }
        
        MarqueeText {
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(25)
            text: (root.targetPlayer && root.targetPlayer.trackTitle !== "") ? root.targetPlayer.trackTitle : I18n.t("music.nothing_playing")
            color: root.dynamicTextColor
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(19)
            font.bold: true
            marqueeSpacing: root.s(50)
            speed: 25
            active: root.active

            Behavior on color { ColorAnimation { duration: 600 } }
        }

        Text {
            text: root.targetPlayer && root.targetPlayer.trackArtist ? I18n.t("music.by_artist", { "artist": root.targetPlayer.trackArtist }) : I18n.t("music.by_artist", { "artist": I18n.t("music.unknown_artist") })
            color: root.dynamicTextColor
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(13.5)
            font.bold: true
            elide: Text.ElideRight
            maximumLineCount: 1
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(18)
        }
        RowLayout {
            id: pillRow
            Layout.fillWidth: true
            Layout.preferredWidth: 0
            spacing: root.s(9)
            ClickButton {
                id: devicePill
                maxTextWidth: Math.max(root.s(90), Math.floor((sourceDropdown.visible ? controls.width - pillRow.spacing - sourceDropdown.implicitWidth : controls.width * 0.55) - horizontalPadding * 2))
                Layout.preferredHeight: root.s(22)
                cornerRadius: ThemeBackend.borderRadius
                horizontalPadding: root.s(10)
                buttonText: (root.activeDeviceIcon || "󰓃") + " " + (root.activeDeviceName || I18n.t("music.speaker"))
                textFontSize: root.s(11.5)
                accentColor: ThemeBackend.surface0 || "#313244"
                bgOpacity: ThemeBackend.elementOpacity
                textColor: ThemeBackend.text || "#cdd6f4"
            }
            Dropdown {
                id: sourceDropdown
                visible: root.playerList.length >= 2
                Layout.preferredHeight: root.s(22)
                implicitHeight: root.s(22)
                implicitWidth: root.s(140)
                cornerRadius: ThemeBackend.borderRadius
                options: root.playerOptions
                currentIndex: root.currentPlayerIndex
                fontPixelSize: root.s(11.5)
                iconSize: root.s(12)
                accentColor: Festive.decorations ? Festive.green : (ThemeBackend.mauve || "#cba6f7")
                baseColor: Qt.alpha(ThemeBackend.surface0 || "#313244", ThemeBackend.elementOpacity)
                hoverColor: ThemeBackend.surface1 || "#45475a"
                dropdownColor: ThemeBackend.surface0
                borderColor: Qt.alpha(ThemeBackend.surface2 || "#585b70", 0.6)
                textColor: ThemeBackend.text || "#cdd6f4"
                activeTextColor: Festive.decorations ? Festive.cream : (ThemeBackend.crust || "#11111b")
                onValueChanged: (index, value) => {
                    root.selectPlayerByIndex(index);
                }
            }
            ClickButton {
                id: sourcePill
                visible: root.playerList.length < 2
                maxTextWidth: Math.max(root.s(60), Math.floor(controls.width - pillRow.spacing - devicePill.implicitWidth - horizontalPadding * 2))
                Layout.preferredHeight: root.s(22)
                cornerRadius: ThemeBackend.borderRadius
                horizontalPadding: root.s(10)
                buttonText: I18n.t("music.via_source", { "source": root.targetPlayer ? (root.targetPlayer.identity || root.targetPlayer.desktopEntry || "Media") : I18n.t("music.offline") })
                textFontSize: root.s(11.5)
                accentColor: ThemeBackend.surface0 || "#313244"
                bgOpacity: ThemeBackend.elementOpacity
                textColor: ThemeBackend.subtext0 || "#9399b2"
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.topMargin: -root.s(6)
        spacing: root.s(2)
        opacity: root.introControls
        transform: Translate { x: root.s(18) * (1 - root.introControls); y: root.s(9) * (1 - root.introControls) }

        Item {
            id: progBarSlot
            Layout.fillWidth: true
            Layout.preferredHeight: root.s(50)
            Layout.topMargin: -root.s(16)
            Layout.bottomMargin: -root.s(2)
            Layout.alignment: Qt.AlignVCenter
            readonly property real su: progBar.handleSize > 0 ? progBar.handleSize / 17 : 1

            Loader {
                active: Festive.decorations && controls.root.active
                x: progBar.progressX - width / 2
                y: progBar.cy - height / 2
                width: 56 * progBarSlot.su
                height: 44 * progBarSlot.su
                sourceComponent: Component {
                    MusicControlGlow {
                        tint: progBar.playing
                            ? Qt.tint(Festive.green, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.35))
                            : Festive.red
                        activeState: progBar.playing
                        running: controls.root.active
                        peakAlpha: 0.44
                    }
                }
            }

            WavySeekBar {
                id: progBar
                anchors.fill: parent
                active: root.active
                from: 0.0
                to: root.targetPlayer ? MprisController.trackLength(root.targetPlayer) : 100.0
                enabled: !MprisController.isLengthUnknown(root.targetPlayer)
                value: root.currentLivePosition
                playing: root.targetPlayer ? root.targetPlayer.isPlaying : false
                waveColor: Festive.decorations ? Festive.green : (ThemeBackend.mauve || "#cba6f7")
                handleHoverColor: Festive.decorations ? Qt.lighter(Festive.red, 1.15) : Qt.lighter(waveColor, 1.15)

                property bool seekPending: false

                Timer {
                    id: seekTimer
                    interval: 1000
                    onTriggered: progBar.seekPending = false
                }

                Connections {
                    target: root.targetPlayer
                    function onPositionChanged() {
                        if (!root.active) return;
                        if (!progBar.isDragging && !progBar.seekPending && root.targetPlayer) {
                            progBar.value = root.targetPlayer.position;
                        }
                    }
                }

                onMoved: val => {
                    if (root.targetPlayer && root.targetPlayer.canSeek) {
                        progBar.seekPending = true;
                        seekTimer.restart();
                        progBar.value = val;
                        root.targetPlayer.position = val;
                    }
                }
            }

            Loader {
                anchors.fill: progBar
                active: Festive.decorations && controls.root.active
                sourceComponent: Component {
                    MusicSeekChristmasDecor {
                        cy: progBar.cy
                        progressX: progBar.progressX
                        handleSize: progBar.handleSize
                        dragging: progBar.isDragging
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text { 
                text: root.formatTime(root.currentLivePosition); 
                color: root.dynamicTextColor; 
                font.family: ThemeBackend.fontFamily; 
                font.bold: true; 
                font.pixelSize: root.s(12); 
                Behavior on color { ColorAnimation { duration: 600 } }
            }
            Item { Layout.fillWidth: true }
            Text { 
                text: MprisController.formatLength(root.targetPlayer); 
                color: root.dynamicTextColor; 
                font.family: ThemeBackend.fontFamily; 
                font.bold: true; 
                font.pixelSize: root.s(12); 
                Behavior on color { ColorAnimation { duration: 600 } }
            }
        }
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        spacing: root.s(18)
        opacity: root.introControls
        transform: Translate { y: root.s(18) * (1 - root.introControls) }

        IconButton {
            id: prevMediaBtn
            Layout.preferredWidth: root.s(32)
            Layout.preferredHeight: root.s(32)
            cornerRadius: ThemeBackend.borderRadius
            buttonIcon: "󰒮"
            iconFontSize: root.s(11)
            accentColor: ThemeBackend.surface0 || "#313244"
            bgOpacity: ThemeBackend.liquidGlass ? 1.0 : ThemeBackend.elementOpacity
            textColor: isHoveredOrHighlighted ? (ThemeBackend.text || "#cdd6f4") : (ThemeBackend.subtext0 || "#a6adc8")
            Layout.alignment: Qt.AlignVCenter
            onClicked: if (root.targetPlayer && root.targetPlayer.canGoPrevious) root.targetPlayer.previous()
        }

        Item {
            id: playPauseSlot
            Layout.preferredWidth: root.s(43)
            Layout.preferredHeight: root.s(43)
            Layout.alignment: Qt.AlignVCenter
            readonly property real cu: playPauseBtn.height > 0 ? playPauseBtn.height / 43 : 1
            readonly property bool isPlaying: Boolean(root.targetPlayer && root.targetPlayer.isPlaying)

            Loader {
                active: Festive.decorations && controls.root.active
                anchors.centerIn: playPauseBtn
                width: playPauseBtn.width + 40 * playPauseSlot.cu
                height: playPauseBtn.height + 40 * playPauseSlot.cu
                sourceComponent: Component {
                    MusicControlGlow {
                        tint: playPauseSlot.isPlaying
                            ? Qt.tint(Festive.green, Qt.rgba(Festive.gold.r, Festive.gold.g, Festive.gold.b, 0.25))
                            : Festive.red
                        activeState: playPauseSlot.isPlaying
                        running: controls.root.active
                        peakAlpha: 0.44
                    }
                }
            }

            IconButton {
                id: playPauseBtn
                anchors.fill: parent
                cornerRadius: ThemeBackend.borderRadius
                buttonIcon: playPauseSlot.isPlaying ? "󰏤" : "󰐊"
                iconFontSize: root.s(15)
                accentColor: Festive.decorations
                    ? (playPauseSlot.isPlaying ? Festive.green : Qt.darker(Festive.red, 1.7))
                    : (ThemeBackend.surface0 || "#313244")
                bgOpacity: ThemeBackend.liquidGlass ? 1.0 : ThemeBackend.elementOpacity
                textColor: Festive.decorations
                    ? (ThemeBackend.liquidGlass
                        ? (isHoveredOrHighlighted ? Festive.gold : ThemeBackend.text)
                        : (isHoveredOrHighlighted ? Festive.gold : Festive.cream))
                    : (isHoveredOrHighlighted ? (ThemeBackend.mauve || "#cba6f7") : (ThemeBackend.text || "#cdd6f4"))
                onClicked: if (root.targetPlayer && root.targetPlayer.canTogglePlaying) root.targetPlayer.togglePlaying()
            }

            Loader {
                anchors.fill: playPauseBtn
                active: Festive.decorations && controls.root.active
                sourceComponent: Component {
                    MusicPlayChristmasDecor {
                        cornerRadius: playPauseBtn.cornerRadius
                        playing: playPauseSlot.isPlaying
                        running: controls.root.active
                        mirrored: I18n.rtl
                    }
                }
            }
        }

        IconButton {
            id: nextMediaBtn
            Layout.preferredWidth: root.s(32)
            Layout.preferredHeight: root.s(32)
            cornerRadius: ThemeBackend.borderRadius
            buttonIcon: "󰒭"
            iconFontSize: root.s(11)
            accentColor: ThemeBackend.surface0 || "#313244"
            bgOpacity: ThemeBackend.liquidGlass ? 1.0 : ThemeBackend.elementOpacity
            textColor: isHoveredOrHighlighted ? (ThemeBackend.text || "#cdd6f4") : (ThemeBackend.subtext0 || "#a6adc8")
            Layout.alignment: Qt.AlignVCenter
            onClicked: if (root.targetPlayer && root.targetPlayer.canGoNext) root.targetPlayer.next()
        }
    }
}
