import QtQuick
import QtQuick.Layouts
import "../../"
import "../"

ColumnLayout {
    id: root

    property var names: ThemeBackend.accentNames
    property string value: ""
    property var scaleFunc: null
    property var rootObj: null

    readonly property bool isCustom: value.charAt(0) === "#"
    readonly property real singleRowWidth: Math.ceil(names.length * s(32) + (names.length - 1) * s(8)) + 1

    signal selected(string value)

    function s(val) {
        return root.scaleFunc ? root.scaleFunc(val) : val;
    }

    function openCustomPicker() {
        customPopup.active = true;
        customPopup.item.openWith(ThemeBackend.accentColor(root.value));
    }

    spacing: s(12)

    Flow {
        id: swatchFlow
        readonly property real swatchSize: root.s(32)
        readonly property int perRow: Math.max(1, Math.min(swatchRepeater.count, Math.floor((width + spacing) / (swatchSize + spacing))))

        Layout.fillWidth: true
        layoutDirection: I18n.layoutDirection
        spacing: root.s(8)
        leftPadding: Math.max(0, (width - perRow * swatchSize - (perRow - 1) * spacing) / 2)
        rightPadding: leftPadding

        Repeater {
            id: swatchRepeater
            model: root.names

            delegate: Item {
                id: swatch
                required property string modelData
                readonly property bool selected: root.value === modelData

                width: swatchFlow.swatchSize
                height: width

                Rectangle {
                    anchors.fill: parent
                    radius: ThemeBackend.borderRadius + root.s(5)
                    color: "transparent"
                    border.width: root.s(2)
                    border.color: ThemeBackend.accentColor(swatch.modelData)
                    opacity: swatch.selected ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: root.s(22)
                    height: width
                    radius: ThemeBackend.borderRadius
                    color: ThemeBackend.accentColor(swatch.modelData)
                    scale: swatchMouse.containsMouse && !swatch.selected ? 1.12 : 1
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                }

                MouseArea {
                    id: swatchMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selected(swatch.modelData)
                }
            }
        }
    }

    Loader {
        id: customPopup
        active: false
        visible: false
        sourceComponent: ColorPickerPopup {
            rootObj: root.rootObj
            onColorSelected: (c) => root.selected(c)
        }
    }
}
