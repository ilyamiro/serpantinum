import QtQuick
import "../"

Addition {
    property bool checked: false
    property string icon: ""
    property string text: ""
    property color color: ThemeBackend.mauve

    signal clicked()
    signal rightClicked()
}
