import QtQuick
import "../"

Item {
    id: root

    readonly property var notes: [
        I18n.t("whatsnew.notes.clipboard", "Clipboard history is now kept by Serpantinum itself, without cliphist: copied files paste back as files, and password manager secrets are never saved"),
        I18n.t("whatsnew.notes.preset_comments", "Comments on community presets, with comment counts on preset cards"),
        I18n.t("whatsnew.notes.video_presets", "Video wallpapers in community presets"),
        I18n.t("whatsnew.notes.lockscreen_presets", "Presets save and share the lockscreen layout, with lockscreen previews on preset pages"),
        I18n.t("whatsnew.notes.preset_video_frame", "Personal preset cards show a frame of their live wallpaper"),
        I18n.t("whatsnew.notes.user_widget", "Restyled material user widget with a decorated header and a reboot button")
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
