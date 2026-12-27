import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/buttons"

Flickable {
    id: weekViewWrapper
    required property var tab
    readonly property var rootObj: tab.rootObj

    anchors.fill: parent
    contentWidth: width
    contentHeight: weekColumn.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    opacity: weekViewWrapper.tab.weekViewFocus
    visible: opacity > 0
    transform: Translate { x: rootObj.s(20) * (1 - weekViewWrapper.tab.weekViewFocus) }

    ScrollBar.vertical: StyledScrollBar {
        policy: ScrollBar.AlwaysOff
        rootObj: weekViewWrapper.rootObj
    }

    ColumnLayout {
        id: weekColumn
        width: weekViewWrapper.width
        spacing: rootObj.s(8)

        Rectangle {
            Layout.fillWidth: true
            visible: weekViewWrapper.tab.loadFailed
            implicitHeight: weekErrorRow.implicitHeight + rootObj.s(18)
            radius: ThemeBackend.borderRadius
            color: Qt.alpha(ThemeBackend.red, 0.14)

            RowLayout {
                id: weekErrorRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: rootObj.s(14)
                anchors.rightMargin: rootObj.s(10)
                spacing: rootObj.s(10)

                Text {
                    text: "󰀦"
                    color: ThemeBackend.red
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: rootObj.s(16)
                    Layout.alignment: Qt.AlignVCenter
                }

                Text {
                    Layout.fillWidth: true
                    text: I18n.t("guide.wellbeing.load_error", "Could not load screen time data")
                    color: ThemeBackend.red
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: rootObj.s(12)
                    wrapMode: Text.WordWrap
                }

                ClickButton {
                    height: rootObj.s(28)
                    horizontalPadding: rootObj.s(10)
                    cornerRadius: Math.min(ThemeBackend.borderRadius, rootObj.s(6))
                    textFontSize: rootObj.s(12)
                    accentColor: ThemeBackend.surface0
                    textColor: ThemeBackend.text
                    action_highlight: activeFocus
                    buttonText: I18n.t("guide.wellbeing.retry", "Retry")
                    onClicked: weekViewWrapper.tab.requestDataUpdate()
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: rootObj.s(8)
            opacity: weekViewWrapper.tab.loadingData ? 0.6 : 1.0
            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            WellbeingWeekChart { tab: weekViewWrapper.tab }

            WellbeingWeekDetails { tab: weekViewWrapper.tab }
        }

        Item { Layout.preferredHeight: rootObj.s(4) }
    }
}
