import QtQuick
import QtQuick.Layouts
import "../../"

Text {
    required property var slider

    Layout.alignment: Qt.AlignVCenter
    Layout.minimumWidth: Scaler.s(44)
    text: slider.valueFormatter(slider.effectiveValue)
    font.family: ThemeBackend.fontFamily
    font.pixelSize: Scaler.s(11)
    color: ThemeBackend.subtext0
    horizontalAlignment: Text.AlignRight
}
