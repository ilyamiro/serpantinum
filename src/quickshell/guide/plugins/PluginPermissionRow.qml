import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"

RowLayout {
    id: root

    property var rootObj: null
    property string title: ""
    property string description: ""
    property bool granted: true
    property bool added: false
    property bool switchable: true

    signal toggled(bool value)

    function s(val) {
        return rootObj ? rootObj.s(val) : Math.round(Scaler.s(val));
    }

    layoutDirection: I18n.layoutDirection
    spacing: s(12)

    ColumnLayout {
        Layout.fillWidth: true
        spacing: root.s(1)

        Text {
            Layout.fillWidth: true
            text: root.title
            textFormat: Text.PlainText
            color: root.granted ? ThemeBackend.text : ThemeBackend.subtext0
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(12)
            horizontalAlignment: I18n.textAlignment
            elide: Text.ElideRight
        }

        Text {
            Layout.fillWidth: true
            visible: text !== ""
            text: root.description
            color: ThemeBackend.subtext0
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.s(10)
            horizontalAlignment: I18n.textAlignment
            wrapMode: Text.WordWrap
        }
    }

    Text {
        Layout.alignment: Qt.AlignVCenter
        visible: root.added
        text: I18n.t("guide.plugins.popup.new", "New")
        color: ThemeBackend.text
        font.family: ThemeBackend.fontFamily
        font.pixelSize: root.s(11)
        font.bold: true
    }

    Toggle {
        Layout.alignment: Qt.AlignVCenter
        enabled: root.enabled && root.switchable
        accentColor: ThemeBackend.mauve
        baseColor: ThemeBackend.surface1
        handleColor: ThemeBackend.crust
        handleOffColor: ThemeBackend.text
        Binding on checked { value: root.granted }
        onToggled: function(value) { root.toggled(value); }
    }
}
