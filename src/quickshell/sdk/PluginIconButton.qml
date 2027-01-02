import QtQuick
import "../"
import "../reusables"

IconButton {
    id: root

    property alias icon: root.buttonIcon

    size: Math.round(Scaler.s(32))
    iconFontSize: Math.round(Scaler.s(16))
    cornerRadius: ThemeBackend.borderRadius
    textColor: ThemeBackend.text
}
