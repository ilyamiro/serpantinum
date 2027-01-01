import QtQuick
import QtQuick.Layouts
import "../"
import "../reusables"

Item {
    id: header
    required property var popup
    property var page: null

    readonly property real sideMargin: popup.s(8)
    property real contentWidth: popup.pageWidth(width - sideMargin * 2, !page || page.wide)
    Behavior on contentWidth {
        enabled: header.popup.introContent >= 1 && header.popup.leavingSlot !== ""
        NumberAnimation { duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] }
    }

    implicitHeight: popup.s(56)

    component Title: Item {
        id: title
        property bool isCurrent: false
        property bool instant: false
        property real shift: 0

        visible: opacity > 0.001
        opacity: 0
        transform: Translate { y: title.shift }

        function update() {
            enterAnim.stop();
            leaveAnim.stop();
            if (instant || header.popup.settledSlot === "") {
                opacity = isCurrent ? 1 : 0;
                shift = 0;
                return;
            }
            let distance = header.popup.pageDirection * header.popup.s(18);
            if (isCurrent) {
                if (opacity < 0.01) shift = distance;
                enterAnim.start();
            } else if (opacity > 0) {
                leaveAnim.to = -distance;
                leaveAnim.start();
            }
        }

        onIsCurrentChanged: update()
        Component.onCompleted: opacity = isCurrent ? 1 : 0

        ParallelAnimation {
            id: enterAnim
            SequentialAnimation {
                PauseAnimation { duration: 70 }
                NumberAnimation { target: title; property: "opacity"; to: 1; duration: 210; easing.type: Easing.OutCubic }
            }
            NumberAnimation { target: title; property: "shift"; to: 0; duration: 480; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] }
        }

        ParallelAnimation {
            id: leaveAnim
            property real to: 0
            NumberAnimation { target: title; property: "opacity"; to: 0; duration: 90; easing.type: Easing.OutQuad }
            NumberAnimation { target: title; property: "shift"; to: leaveAnim.to; duration: 160; easing.type: Easing.OutCubic }
        }
    }

    Item {
        id: bar
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: header.popup.s(12)
        width: header.contentWidth
        height: header.popup.s(36)

        Repeater {
            model: header.popup.tabsDefinition.length

            Title {
                id: entry
                required property int index
                readonly property var tab: header.popup.tabsModel[index]
                readonly property int liveSub: isCurrent ? header.popup.currentSubTab : -1
                property int sub: 0
                onLiveSubChanged: if (liveSub >= 0) sub = liveSub

                isCurrent: header.popup.currentTab === index
                width: parent.width - actionLoader.width - (actionLoader.width > 0 ? header.popup.s(12) : 0)
                x: I18n.rtl ? parent.width - width : 0
                height: parent.height

                Text {
                    id: titleText
                    x: I18n.rtl ? parent.width - width : 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width)
                    text: header.popup.tabTitle(entry.tab)
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: header.popup.s(20)
                    font.weight: Font.Bold
                    color: ThemeBackend.text
                    elide: Text.ElideRight
                }

                Repeater {
                    model: entry.tab.subtabs && entry.tab.subtabs.length > 1 ? entry.tab.subtabs : []

                    Title {
                        id: subTitle
                        required property var modelData
                        required property int index
                        readonly property real offset: titleText.width + header.popup.s(12)

                        isCurrent: entry.sub === index
                        instant: entry.opacity < 0.01
                        x: I18n.rtl ? 0 : offset
                        width: Math.max(0, entry.width - offset)
                        height: entry.height

                        Text {
                            x: I18n.rtl ? parent.width - width : 0
                            y: titleText.y + titleText.baselineOffset - baselineOffset
                            width: Math.min(implicitWidth, parent.width)
                            text: header.popup.tabTitle(subTitle.modelData)
                            textFormat: Text.PlainText
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: header.popup.s(14)
                            font.weight: Font.Medium
                            color: ThemeBackend.subtext0
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }

        Loader {
            id: actionLoader
            x: I18n.rtl ? 0 : parent.width - width
            anchors.verticalCenter: parent.verticalCenter
            sourceComponent: header.page ? header.page.headerAction : null
            width: item ? item.implicitWidth : 0
            opacity: 0
            onLoaded: {
                opacity = 0;
                actionFade.restart();
            }
            NumberAnimation {
                id: actionFade
                target: actionLoader
                property: "opacity"
                to: 1
                duration: 220
                easing.type: Easing.OutCubic
            }
        }
    }
}
