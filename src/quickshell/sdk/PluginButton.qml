import QtQuick
import "../"
import "../reusables"

ClickButton {
    id: root

    property alias text: root.buttonText
    property alias icon: root.buttonIcon

    acceptedButtons: Qt.LeftButton | Qt.RightButton
    implicitHeight: Math.round(Scaler.s(32))
    horizontalPadding: Math.round(Scaler.s(14))
    iconFontSize: Math.round(Scaler.s(15))
    textFontSize: Math.round(Scaler.s(12))
    cornerRadius: ThemeBackend.borderRadius
    accentColor: ThemeBackend.surface1
}
