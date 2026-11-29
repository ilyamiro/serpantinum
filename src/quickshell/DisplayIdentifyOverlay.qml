import QtQuick
import Quickshell
import Quickshell.Wayland
import "reusables"

Scope {
    id: root

    function s(val) {
        return (typeof Scaler !== "undefined") ? Scaler.s(val) : val;
    }

    Variants {
        model: DisplayIdentify.active ? Quickshell.screens : []

        PanelWindow {
            id: identifyWindow
            required property var modelData

            screen: modelData
            visible: DisplayIdentify.active
            color: "transparent"
            focusable: false
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "serpantinum-identify"
            WlrLayershell.layer: WlrLayer.Overlay

            anchors {
                bottom: true
                right: true
            }

            margins {
                bottom: root.s(28)
                right: root.s(28)
            }

            implicitWidth: root.s(84)
            implicitHeight: root.s(84)

            mask: Region {
                item: badge
            }

            Rectangle {
                id: badge
                anchors.fill: parent
                radius: root.s(14)
                color: Qt.alpha(ThemeBackend.base, 0.92)
                border.width: Math.max(1, root.s(2))
                border.color: ThemeBackend.mauve

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: root.s(4)
                    radius: root.s(10)
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.alpha(ThemeBackend.mauve, 0.35)
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    anchors.topMargin: root.s(6)
                    text: DisplayIdentify.numberFor(identifyWindow.modelData ? identifyWindow.modelData.name : "")
                    color: ThemeBackend.mauve
                    font.family: ThemeBackend.fontFamily
                    font.bold: true
                    font.pixelSize: root.s(38)
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: root.s(7)
                    width: parent.width - root.s(12)
                    text: identifyWindow.modelData ? identifyWindow.modelData.name : ""
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: root.s(9)
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideMiddle
                }
            }
        }
    }
}
