import QtQuick
import QtQuick.Layouts
import "../../"
import ".."

Item {
    property alias hint: hintText.text

    function s(val) { return Scaler.s(val); }

    width: s(400)
    height: s(100)

    ColumnLayout {
        id: column
        anchors.centerIn: parent
        spacing: s(8)

        Text {
            text: I18n.t("widgets.redactor.no_widgets_active")
            font.family: ThemeBackend.fontFamily
            font.pixelSize: s(20)
            font.bold: true
            color: ThemeBackend.text
            Layout.alignment: Qt.AlignHCenter
        }
        Text {
            id: hintText
            font.family: ThemeBackend.fontFamily
            font.pixelSize: s(14)
            color: ThemeBackend.subtext0
            Layout.alignment: Qt.AlignHCenter
        }
    }
}
