import QtQuick
import "../"

Item {
    id: root

    readonly property var notes: [
        I18n.t("whatsnew.notes.bar_dock", "Bar dock module with an app picker"),
        I18n.t("whatsnew.notes.video_widget", "Video widget face"),
        I18n.t("whatsnew.notes.github_compact", "Compact variant for the GitHub widget"),
        I18n.t("whatsnew.notes.lyrics_font_size", "Font size control for the lyrics faces"),
        I18n.t("whatsnew.notes.wallpaper_bing", "Wallpaper search now has a Bing fallback")
    ]

    implicitHeight: notesColumn.implicitHeight

    Column {
        id: notesColumn
        width: parent.width
        spacing: Scaler.s(10)

        Repeater {
            model: root.notes

            delegate: Row {
                required property string modelData
                width: notesColumn.width
                spacing: Scaler.s(10)
                layoutDirection: I18n.rtl ? Qt.RightToLeft : Qt.LeftToRight

                Rectangle {
                    y: Scaler.s(7)
                    width: Scaler.s(6)
                    height: Scaler.s(6)
                    radius: width / 2
                    color: ThemeBackend.mauve
                }

                Text {
                    width: parent.width - Scaler.s(16)
                    text: modelData
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Scaler.s(14)
                    wrapMode: Text.WordWrap
                    horizontalAlignment: I18n.rtl ? Text.AlignRight : Text.AlignLeft
                }
            }
        }
    }
}
