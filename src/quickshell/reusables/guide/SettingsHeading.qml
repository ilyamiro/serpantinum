import QtQuick
import QtQuick.Layouts
import "../../"

Text {
    Layout.fillWidth: true
    Layout.topMargin: Scaler.s(10)
    Layout.leftMargin: Scaler.s(14)
    Layout.rightMargin: Scaler.s(14)
    Layout.bottomMargin: Scaler.s(2)
    font.family: ThemeBackend.fontFamily
    font.pixelSize: Scaler.s(12)
    font.weight: Font.DemiBold
    color: ThemeBackend.subtext0
    horizontalAlignment: I18n.textAlignment
    elide: Text.ElideRight
}
