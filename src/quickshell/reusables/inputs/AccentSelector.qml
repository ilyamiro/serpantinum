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
    property real cornerRadius: ThemeBackend.borderRadius

    readonly property bool isCustom: value.charAt(0) === "#"
    readonly property int fillSize: Math.round(s(22))
    readonly property int ringGap: Math.round(s(5))
    readonly property int swatchSize: fillSize + ringGap * 2
    readonly property int swatchSpacing: Math.round(s(8))
    readonly property int singleRowWidth: names.length * (swatchSize + swatchSpacing) - swatchSpacing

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
        readonly property int perRow: Math.max(1, Math.min(swatchRepeater.count, Math.floor((width + spacing) / (root.swatchSize + spacing))))

        Layout.fillWidth: true
        layoutDirection: I18n.layoutDirection
        spacing: root.swatchSpacing
        leftPadding: Math.max(0, Math.floor((width - perRow * root.swatchSize - (perRow - 1) * spacing) / 2))
        rightPadding: leftPadding

        Repeater {
            id: swatchRepeater
            model: root.names

            delegate: Item {
                id: swatch
                required property string modelData
                readonly property bool selected: root.value === modelData

                width: root.swatchSize
                height: width

                Rectangle {
                    anchors.fill: parent
                    radius: root.cornerRadius + root.ringGap
                    color: "transparent"
                    border.width: Math.round(root.s(2))
                    border.color: ThemeBackend.accentColor(swatch.modelData)
                    opacity: swatch.selected ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 150 } }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: root.fillSize
                    height: width
                    radius: root.cornerRadius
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
