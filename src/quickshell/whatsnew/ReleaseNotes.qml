import QtQuick
import "../"

Item {
    id: root

    readonly property var notes: [
        I18n.t("whatsnew.notes.wallpaper_picker", "New wallpaper picker styles: grid and gallery"),
        I18n.t("whatsnew.notes.user_widget", "New material variant of the user widget with a frosted glass frame"),
        I18n.t("whatsnew.notes.theme_presets", "Redesigned theme presets with preview cards and a create button in the theme editor"),
        I18n.t("whatsnew.notes.community_presets", "Community presets in the theme tab: apply with one click, filter by liked presets and browse popular tags"),
        I18n.t("whatsnew.notes.preset_display", "Preset pages show which display a preset was made for"),
        I18n.t("whatsnew.notes.christmas_bars", "Bar styles switch to Christmas variants while Christmas decorations are on")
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
