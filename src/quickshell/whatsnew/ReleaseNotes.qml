import QtQuick
import "../"

Item {
    id: root

    readonly property var notes: [
        I18n.t("whatsnew.notes.wellbeing_widget", "Wellbeing desktop widget with default, compact, circle and week variants"),
        I18n.t("whatsnew.notes.weather_widget", "Material weather face and a restyled full weather widget"),
        I18n.t("whatsnew.notes.christmas", "Christmas decorations on the calendar, uptime and cover music faces"),
        I18n.t("whatsnew.notes.lockscreen_editor", "Lock screen editor: duplicate, background-only opacity and arrow key nudging"),
        I18n.t("whatsnew.notes.preset_fonts", "Community presets now include their font when Serpantinum doesn't bundle it")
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
