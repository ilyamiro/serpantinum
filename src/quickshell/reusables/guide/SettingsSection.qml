import QtQuick
import QtQuick.Layouts
import "../../"
import "../"

Rectangle {
    id: root

    property string title: ""
    default property alias content: contentColumn.data

    Layout.fillWidth: true
    implicitHeight: column.implicitHeight
    radius: ThemeBackend.borderRadius
    color: cardGlass.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

    GlassFill {
        id: cardGlass
        anchors.fill: parent
        radius: root.radius
        tintColor: ThemeBackend.surface0
        tintAmount: 0.26
    }

    ColumnLayout {
        id: column
        width: parent.width
        spacing: 0

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: Scaler.s(34)
            topLeftRadius: root.radius
            topRightRadius: root.radius
            color: Qt.alpha(ThemeBackend.surface1, 0.4)

            Text {
                anchors.fill: parent
                anchors.leftMargin: Scaler.s(14)
                anchors.rightMargin: Scaler.s(14)
                text: root.title
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Scaler.s(13)
                font.weight: Font.Bold
                color: ThemeBackend.text
                horizontalAlignment: I18n.textAlignment
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }
        }

        ColumnLayout {
            id: contentColumn
            readonly property bool isBlobColumn: true
            readonly property bool isSectionColumn: true
            spacing: 0
        }
    }
}
