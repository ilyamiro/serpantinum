import QtQuick
import "../"

Item {
    id: root

    readonly property var notes: [
        I18n.t("whatsnew.notes.self_update", "Serpantinum now updates itself: new releases download in the background and install when you restart the shell. You can also run serpantinum update"),
        I18n.t("whatsnew.notes.widgets", "Uptime and calendar widgets, a cover variant for the music widget and a duplicate button in the widget redactor"),
        I18n.t("whatsnew.notes.bar_modules", "Screen time and microphone bar modules, with wave and circle styles for volume"),
        I18n.t("whatsnew.notes.accent_colors", "Custom accent colors for bar modules, with a color picker"),
        I18n.t("whatsnew.notes.media_mini", "Mini bar style for the media module"),
        I18n.t("whatsnew.notes.preset_suggestions", "Suggestions beside community presets, and up to 10 images in shared presets")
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
