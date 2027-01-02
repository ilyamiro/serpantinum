import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../../reusables/buttons"
import "../plugins"

Flickable {
    id: dailyViewWrapper
    required property var tab
    readonly property var rootObj: tab.rootObj
    readonly property real focusAway: Math.max(dailyViewWrapper.tab.weekViewFocus, dailyViewWrapper.tab.settingsViewFocus)

    anchors.fill: parent
    contentWidth: width
    contentHeight: dailyColumn.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    opacity: 1.0 - focusAway
    visible: opacity > 0
    transform: Translate { x: rootObj.s(-20) * dailyViewWrapper.focusAway }

    onDraggingChanged: if (dragging) scrollTopAnim.stop()
    onFlickingChanged: if (flicking) scrollTopAnim.stop()

    NumberAnimation {
        id: scrollTopAnim
        target: dailyViewWrapper
        property: "contentY"
        to: 0
        duration: 180
        easing.type: Easing.OutCubic
    }

    Connections {
        target: dailyViewWrapper.tab
        function onSelectedAppClassChanged() {
            if (dailyViewWrapper.contentY > 0) scrollTopAnim.restart();
        }
    }

    ScrollBar.vertical: StyledScrollBar {
        policy: ScrollBar.AlwaysOff
        rootObj: dailyViewWrapper.rootObj
    }

    ColumnLayout {
        id: dailyColumn
        width: dailyViewWrapper.width
        spacing: rootObj.s(8)

        Rectangle {
            Layout.fillWidth: true
            visible: dailyViewWrapper.tab.loadFailed
            implicitHeight: errorRow.implicitHeight + rootObj.s(18)
            radius: ThemeBackend.borderRadius
            color: Qt.alpha(ThemeBackend.red, 0.14)

            RowLayout {
                id: errorRow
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
                    onClicked: dailyViewWrapper.tab.requestDataUpdate()
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: rootObj.s(8)
            opacity: dailyViewWrapper.tab.loadingData ? 0.6 : 1.0
            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            WellbeingMidRow { tab: dailyViewWrapper.tab }

            WellbeingBottomPanel { tab: dailyViewWrapper.tab }
        }

        PluginCards { page: "wellbeing"; tab: dailyViewWrapper.tab }

        Item { Layout.preferredHeight: rootObj.s(4) }
    }
}
