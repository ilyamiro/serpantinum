import QtQuick
import "../"

Item {
    id: root

    readonly property var notes: [
        I18n.t("whatsnew.notes.community_presets", "Community presets: browse, install and share presets at serpantinum.dev/presets"),
        I18n.t("whatsnew.notes.serp_zip", "Share presets as a .serp.zip file and install them with a double click"),
        I18n.t("whatsnew.notes.lock_intros", "New lockscreen intro animations: Christmas blizzard, liquid drop, tile flip, glitch melt, shatter, page curl and ember burn"),
        I18n.t("whatsnew.notes.lock_blur", "Adjustable lockscreen background blur"),
        I18n.t("whatsnew.notes.bar_accents", "Accent color for each bar module"),
        I18n.t("whatsnew.notes.wallpaper_search", "Faster wallpaper search with resolution badges")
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
