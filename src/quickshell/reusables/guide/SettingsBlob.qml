import QtQuick
import QtQuick.Layouts
import "../../"
import "../"

Rectangle {
    id: root
    Layout.fillWidth: true

    readonly property bool isSettingsBlob: true

    property real cornerRadius: ThemeBackend.borderRadius
    property color baseColor: Qt.alpha(ThemeBackend.surface0, 0.4)

    default property alias content: blobCol.data

    radius: root.cornerRadius
    color: ThemeBackend.liquidGlass ? ThemeBackend.glassPlatter : root.baseColor
    border.width: ThemeBackend.liquidGlass ? 1 : 0
    border.color: ThemeBackend.glassSubtleBorder
    clip: true

    implicitHeight: blobCol.implicitHeight
    Layout.preferredHeight: implicitHeight

    ColumnLayout {
        id: blobCol
        readonly property bool isBlobColumn: true
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 0
    }
}
