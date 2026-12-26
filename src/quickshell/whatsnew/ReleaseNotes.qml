import QtQuick
import "../"

Item {
    id: root

    readonly property var notes: [
        I18n.t("whatsnew.notes.plugins", "Plugins: add bar modules, widgets and more from the marketplace on serpantinum.dev"),
        I18n.t("whatsnew.notes.draw", "Draw on screenshots right in the overlay"),
        I18n.t("whatsnew.notes.recording", "Quality and frame rate options for screen recordings"),
        I18n.t("whatsnew.notes.privacy", "Privacy indicator: see which apps use your camera or microphone"),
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
