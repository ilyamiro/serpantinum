import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"

Rectangle {
    id: tile

    required property var rootObj
    property string title: ""
    property string subtitle: ""
    property color subtitleColor: ThemeBackend.subtext0
    property string preview: ""
    property string icon: ""
    property string pluginDir: ""
    property bool selectable: false
    property bool selected: false
    property bool muted: false

    default property alias content: column.data

    signal picked()

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    Layout.alignment: Qt.AlignTop
    implicitHeight: column.implicitHeight + rootObj.s(16)
    radius: ThemeBackend.borderRadius + (selected ? 0.8 * Math.min(8, ThemeBackend.borderRadius) : 0)
    Behavior on radius { NumberAnimation { duration: 400; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.42, 1.67, 0.21, 0.9, 1, 1] } }
    color: ThemeBackend.liquidGlass ? "transparent" : (selected
        ? Qt.lighter(ThemeBackend.surface0, 1.24)
        : (mouse.containsMouse ? Qt.lighter(ThemeBackend.surface0, 1.1) : Qt.alpha(ThemeBackend.surface0, 0.6)))

    Behavior on color { ColorAnimation { duration: 150 } }

    GlassFill {
        anchors.fill: parent
        radius: parent.radius
        tintColor: ThemeBackend.surface0
        tintAmount: tile.selected ? 0.45 : 0.25
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: tile.selectable
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            Sounds.playSfx("reusables/clickbutton/click.wav");
            tile.picked();
        }
    }

    ColumnLayout {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: tile.rootObj.s(8)
        spacing: tile.rootObj.s(8)

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(width * 0.625)
            radius: ThemeBackend.borderRadius
            color: ThemeBackend.mantle

            PluginIconBox {
                anchors.centerIn: parent
                visible: !image.ready
                rootObj: tile.rootObj
                icon: tile.icon
                pluginDir: tile.pluginDir
                boxSize: 48
                glyphSize: 24
                muted: tile.muted
            }

            PluginPreview {
                id: image
                anchors.fill: parent
                source: tile.preview
                decodeWidth: Math.min(1280, tile.rootObj.s(560))
                muted: tile.muted
            }

            Rectangle {
                visible: tile.muted
                anchors.top: parent.top
                anchors.right: I18n.rtl ? undefined : parent.right
                anchors.left: I18n.rtl ? parent.left : undefined
                anchors.margins: tile.rootObj.s(8)
                implicitWidth: disabledText.implicitWidth + tile.rootObj.s(16)
                implicitHeight: tile.rootObj.s(22)
                radius: Math.min(ThemeBackend.borderRadius, height / 2)
                color: ThemeBackend.surface1

                Text {
                    id: disabledText
                    anchors.centerIn: parent
                    text: I18n.t("guide.plugins.badge.disabled", "Disabled")
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: tile.rootObj.s(11)
                    font.weight: Font.Bold
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.leftMargin: tile.rootObj.s(2)
            Layout.rightMargin: tile.rootObj.s(2)
            Layout.bottomMargin: tile.rootObj.s(2)
            spacing: tile.rootObj.s(2)

            Text {
                Layout.fillWidth: true
                text: tile.title
                textFormat: Text.PlainText
                color: tile.muted ? ThemeBackend.subtext0 : ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: tile.rootObj.s(13)
                font.weight: Font.Bold
                horizontalAlignment: I18n.textAlignment
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: tile.subtitle
                textFormat: Text.PlainText
                color: tile.subtitleColor
                font.family: ThemeBackend.fontFamily
                font.pixelSize: tile.rootObj.s(11)
                horizontalAlignment: I18n.textAlignment
                elide: Text.ElideRight
            }
        }
    }
}
