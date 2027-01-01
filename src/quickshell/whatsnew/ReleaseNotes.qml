import QtQuick
import "../"

Item {
    id: root

    readonly property var notes: [
        I18n.t("whatsnew.notes.widget_editor", "Redesigned widget editor: the desktop zooms out, and a sidebar shows live previews of every widget"),
        I18n.t("whatsnew.notes.lock_editor", "The lock screen editor has the same new look"),
        I18n.t("whatsnew.notes.lock_plugins", "Plugin widgets can be placed on the lock screen"),
        I18n.t("whatsnew.notes.plugins_page", "Redesigned plugins page, with each plugin's settings next to the list"),
        I18n.t("whatsnew.notes.settings_window", "Settings can open as a window"),
        I18n.t("whatsnew.notes.screenshot_folders", "Screenshots can be sorted into folders by date"),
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
