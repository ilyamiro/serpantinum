import QtQuick
import "../"

Item {
    id: root

    readonly property var notes: [
        I18n.t("whatsnew.notes.prism_focus", "New Prism look for the focus module"),
        I18n.t("whatsnew.notes.preset_leaderboard", "Preset author leaderboard, sorted by downloads, likes or trending"),
        I18n.t("whatsnew.notes.dock_reorder", "Drag to reorder apps in the bar dock"),
        I18n.t("whatsnew.notes.gallery_drag", "Drag scrolling in the gallery wallpaper picker"),
        I18n.t("whatsnew.notes.performance", "Performance improvements: lower CPU and memory use across the shell")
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
