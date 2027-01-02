import QtQuick
import "../"

Addition {
    property string icon: ""
    property url image
    property string badge: ""
    property bool running: false
    property color color: ThemeBackend.text

    signal clicked()
    signal rightClicked()
    signal middleClicked()
}
