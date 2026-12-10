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

    function altLabel(alt) {
        let parts = [alt.source || ""];
        let who = [alt.title || "", alt.artist || ""].filter(function(x) { return x !== ""; }).join(" — ");
        if (who !== "") parts.push(who);
        if (alt.duration > 0) {
            let d = Math.round(alt.duration);
            parts.push(Math.floor(d / 60) + ":" + String(d % 60).padStart(2, "0"));
        }
        return parts.join(" · ");
    }

    function altFirstLine(alt) {
        let ls = alt.lines || [];
        for (let i = 0; i < ls.length; i++) {
            if (ls[i].text && ls[i].text.trim() !== "") return ls[i].text;
        }
        return "";
    }

    // The other lyrics the search found: a button in the corner on hover, and the list it opens
    IconButton {
        id: altButton
        readonly property bool shown: Lyrics.hasLyrics && Lyrics.alternatives.length > 0 && (lyricsHover.hovered || altList.visible)
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: root.s(6)
        z: 10
        width: root.s(28); height: root.s(28)
        cornerRadius: ThemeBackend.borderRadius
        buttonIcon: "󰇘"
        iconFontSize: root.s(12)
        accentColor: altList.visible ? (ThemeBackend.surface1 || "#45475a") : (ThemeBackend.surface0 || "#313244")
        textColor: ThemeBackend.text || "#cdd6f4"
        opacity: shown ? 1.0 : 0.0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        onClicked: altList.visible = !altList.visible
    }

    Rectangle {
        id: altList
        visible: false
        z: 11
        anchors.right: parent.right
        anchors.bottom: altButton.top
        anchors.margins: root.s(6)
        width: Math.min(parent.width - root.s(16), root.s(420))
        height: Math.min(altColumn.implicitHeight + root.s(12), parent.height * 0.7)
        radius: ThemeBackend.borderRadius
        color: ThemeBackend.mantle || "#181825"
        border.width: 1
        border.color: ThemeBackend.surface0 || "#313244"
        clip: true

        Connections {
            target: Lyrics
            function onActiveFetchKeyChanged() { altList.visible = false; }
        }

        Flickable {
            anchors.fill: parent
            anchors.margins: root.s(6)
            contentHeight: altColumn.implicitHeight
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: altColumn
                width: parent.width
                spacing: root.s(2)

                Text {
                    width: parent.width
                    leftPadding: root.s(6)
                    bottomPadding: root.s(2)
                    text: I18n.t("music.lyrics_alternatives.title", "Other lyrics found")
                    font.family: ThemeBackend.fontFamily
                    font.weight: Font.DemiBold
                    font.pixelSize: root.s(11)
                    color: ThemeBackend.subtext0 || "#a6adc8"
                }

                Repeater {
                    model: Lyrics.alternatives
                    delegate: Rectangle {
                        width: altColumn.width
                        height: altCol.implicitHeight + root.s(10)
                        radius: ThemeBackend.borderRadius
                        color: altMa.containsMouse ? (ThemeBackend.surface0 || "#313244") : "transparent"

                        Column {
                            id: altCol
                            anchors.verticalCenter: parent.verticalCenter
                            x: root.s(6)
                            width: parent.width - root.s(12)
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: lyricsView.altLabel(modelData)
                                font.family: ThemeBackend.fontFamily
                                font.weight: Font.DemiBold
                                font.pixelSize: root.s(11.5)
                                color: ThemeBackend.text || "#cdd6f4"
                            }
                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: lyricsView.altFirstLine(modelData)
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: root.s(10.5)
                                color: ThemeBackend.subtext0 || "#a6adc8"
                            }
                        }

                        MouseArea {
                            id: altMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                altList.visible = false;
                                Lyrics.useAlternative(index);
                            }
                        }
                    }
                }
            }
        }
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
