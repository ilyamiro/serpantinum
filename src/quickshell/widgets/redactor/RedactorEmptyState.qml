import QtQuick
import QtQuick.Layouts
import "../../"
import ".."

Rectangle {
    function s(val) { return Scaler.s(val); }

    width: column.implicitWidth + s(48)
    height: column.implicitHeight + s(40)
    radius: ThemeBackend.borderRadius
    color: ThemeBackend.base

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
            text: I18n.t("widgets.redactor.click_to_add")
            font.family: ThemeBackend.fontFamily
            font.pixelSize: s(14)
            color: ThemeBackend.subtext0
            Layout.alignment: Qt.AlignHCenter
        }
    }
}
