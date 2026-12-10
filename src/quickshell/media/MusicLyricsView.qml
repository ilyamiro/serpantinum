import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import "../"
import "../reusables"
import "../reusables/media"

Item {
    id: lyricsView
    required property var root
    anchors.fill: parent
    clip: true

    LyricsView {
        id: popupLyricsViewport
        anchors.fill: parent
        visible: Lyrics.hasLyrics
        sideMargin: root.s(4)
        baseActiveFont: root.s(18)
        lineHeight: Math.max(root.s(30), baseActiveFont * 1.4)
        lineSpacing: Math.max(root.s(6), baseActiveFont * 0.25)
        activeLineColor: Festive.decorations ? Festive.red : (ThemeBackend.mauve || root.dynamicTextColor)
        inactiveLineColor: ThemeBackend.text || "#cdd6f4"
        fontFamily: ThemeBackend.fontFamily
    }

    HoverHandler { id: lyricsHover }

    function fmtOffset(v) {
        let t = Math.abs(v) < 0.005 ? "0.0" : (v > 0 ? "+" : "−") + Math.abs(v).toFixed(Math.abs(v) < 10 ? 2 : 1);
        return t + " s";
    }

    // Timing and source controls: shown on hover, while tap-to-sync is armed or the list is open
    Rectangle {
        id: syncBar
        readonly property bool shown: Lyrics.hasLyrics && (lyricsHover.hovered || Lyrics.tapSyncArmed)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: root.s(6)
        z: 10
        width: syncRow.implicitWidth + root.s(10)
        height: root.s(34)
        radius: ThemeBackend.borderRadius
        color: ThemeBackend.mantle || "#181825"
        opacity: shown ? 0.97 : 0.0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }

        RowLayout {
            id: syncRow
            anchors.centerIn: parent
            spacing: root.s(4)

            IconButton {
                Layout.preferredWidth: root.s(26); Layout.preferredHeight: root.s(26)
                cornerRadius: ThemeBackend.borderRadius
                buttonIcon: "󰍴"
                iconFontSize: root.s(11)
                visible: !Lyrics.unsynced
                accentColor: ThemeBackend.surface0 || "#313244"
                textColor: ThemeBackend.text || "#cdd6f4"
                onClicked: Lyrics.nudgeSync(-0.1)
            }

            Text {
                visible: !Lyrics.unsynced
                Layout.preferredWidth: root.s(58)
                horizontalAlignment: Text.AlignHCenter
                text: lyricsView.fmtOffset(Lyrics.syncOffset)
                font.family: ThemeBackend.fontFamily
                font.weight: Font.DemiBold
                font.pixelSize: root.s(11.5)
                color: Lyrics.syncMode === "learned" ? (ThemeBackend.green || "#a6e3a1") : (ThemeBackend.text || "#cdd6f4")

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Lyrics.resetSync()
                }
            }

            IconButton {
                Layout.preferredWidth: root.s(26); Layout.preferredHeight: root.s(26)
                cornerRadius: ThemeBackend.borderRadius
                buttonIcon: "󰐕"
                iconFontSize: root.s(11)
                visible: !Lyrics.unsynced
                accentColor: ThemeBackend.surface0 || "#313244"
                textColor: ThemeBackend.text || "#cdd6f4"
                onClicked: Lyrics.nudgeSync(0.1)
            }

            IconButton {
                Layout.preferredWidth: root.s(26); Layout.preferredHeight: root.s(26)
                cornerRadius: ThemeBackend.borderRadius
                buttonIcon: "󰳽"
                iconFontSize: root.s(12)
                visible: !Lyrics.unsynced
                accentColor: Lyrics.tapSyncArmed ? (ThemeBackend.mauve || "#cba6f7") : (ThemeBackend.surface0 || "#313244")
                textColor: Lyrics.tapSyncArmed ? (ThemeBackend.base || "#1e1e2e") : (ThemeBackend.text || "#cdd6f4")
                onClicked: Lyrics.tapSyncArmed = !Lyrics.tapSyncArmed
            }
        }
    }

    // What the controls are doing right now, above the bar
    Text {
        id: syncHint
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: syncBar.top
        anchors.bottomMargin: root.s(4)
        z: 10
        width: parent.width - root.s(16)
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: {
            if (Lyrics.tapSyncArmed) return I18n.t("music.lyrics_sync.tap_hint", "Click the line being sung right now");
            let src = Lyrics.source !== "" ? I18n.t("music.lyrics_sync.source", "Lyrics: %1").replace("%1", Lyrics.source) : "";
            if (Lyrics.unsynced) return src + " · " + I18n.t("music.lyrics_sync.unsynced", "no timestamps");
            if (Lyrics.syncMode === "learned") return src + " · " + I18n.t("music.lyrics_sync.learned", "usual delay of %1").replace("%1", Lyrics.playerName);
            if (Lyrics.syncMode === "manual") return src + " · " + I18n.t("music.lyrics_sync.manual", "timing set by hand");
            return src;
        }
        font.family: ThemeBackend.fontFamily
        font.pixelSize: root.s(10.5)
        color: ThemeBackend.subtext0 || "#a6adc8"
        opacity: syncBar.opacity * 0.95
        visible: syncBar.visible && text !== ""
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: root.s(6)
        visible: !Lyrics.hasLyrics
        z: 5

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: "󰎈"
            font.family: ThemeBackend.iconFont
            font.pixelSize: root.s(28)
            color: root.dynamicTextColor
            opacity: 0.75
        }

        Text {
            Layout.alignment: Qt.AlignHCenter
            text: {
                if (!root.hasTargetPlayer || !root.targetPlayer.trackTitle) return I18n.t("music.nothing_playing");
                if (Lyrics.loading) return I18n.t("music.searching_lyrics");
                return I18n.t("music.no_lyrics");
            }
            font.family: ThemeBackend.fontFamily
            font.weight: Font.DemiBold
            font.pixelSize: root.s(12)
            color: ThemeBackend.subtext0 || "#a6adc8"
        }
    }
}
