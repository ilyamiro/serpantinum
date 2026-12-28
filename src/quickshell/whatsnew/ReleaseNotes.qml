import QtQuick
import "../"

Item {
    id: root

    readonly property var notes: [
        I18n.t("whatsnew.notes.wellbeing", "Redesigned digital wellbeing: clearer charts, easier navigation, and undo for removed limits"),
        I18n.t("whatsnew.notes.settings_tabs", "Plugins can add their own tabs to the settings"),
        I18n.t("whatsnew.notes.marketplace", "Open the plugin marketplace right from the welcome tab"),
        I18n.t("whatsnew.notes.fixes", "Bug fixes and performance improvements")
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
