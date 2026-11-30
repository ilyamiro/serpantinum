import QtQuick
import "../"

Item {
    id: root

    readonly property var notes: [
        I18n.t("whatsnew.notes.preset_sharing", "Preset sharing fixes: shared presets now keep all their settings, bar styles and widgets"),
        I18n.t("whatsnew.notes.preset_scaling", "Preset widgets adapt to your screen size and aspect ratio"),
        I18n.t("whatsnew.notes.preset_images", "Image widgets in presets now come with their pictures"),
        I18n.t("whatsnew.notes.preset_widgets", "Notes, user and GitHub widgets can now be shared in presets")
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
                    color: ThemeBackend.primary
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
