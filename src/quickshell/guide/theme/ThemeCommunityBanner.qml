import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../"
import "../../reusables"

Item {
    id: banner
    required property var tab
    readonly property var rootObj: tab.rootObj
    property Flickable scrollView: null
    readonly property bool onScreen: !scrollView || (y + height >= scrollView.contentY && y <= scrollView.contentY + scrollView.height)
    readonly property bool animActive: banner.visible && banner.tab.visible && banner.onScreen

    Layout.fillWidth: true
    implicitHeight: content.implicitHeight + rootObj.s(20) * 2

    Rectangle {
        id: mask
        anchors.fill: parent
        radius: ThemeBackend.borderRadius
        visible: false
        layer.enabled: true
    }

    Item {
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: mask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }

        Rectangle {
            anchors.fill: parent
            color: Qt.alpha(ThemeBackend.mauve, hover.hovered ? 0.19 : 0.16)
            Behavior on color { ColorAnimation { duration: 160 } }
        }

        Loader {
            anchors.fill: parent
            Component.onCompleted: setSource(Qt.resolvedUrl("../../notifications/styles/MaterialDecor.qml"), { card: decorCard })
        }
    }

    QtObject {
        id: decorCard
        readonly property real iconCenterX: banner.rootObj.s(20) + iconBox.width / 2
        property color accentColor: ThemeBackend.mauve
        property real contentTopPad: banner.height / 2 - s(20)
        property bool showIcon: false
        property bool decorActive: true
        property bool isHovered: hover.hovered
        function s(v) { return v * iconCenterX / 30; }
    }

    HoverHandler {
        id: hover
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (typeof Sounds !== "undefined") Sounds.playSfx("reusables/clickbutton/click.wav");
            Qt.openUrlExternally(CommunityPresets.browseUrl);
        }
    }

    RowLayout {
        id: content
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        anchors.leftMargin: banner.rootObj.s(20)
        anchors.rightMargin: banner.rootObj.s(20)
        spacing: banner.rootObj.s(14)
        layoutDirection: I18n.layoutDirection

        Item {
            id: iconBox
            Layout.preferredWidth: banner.rootObj.s(44)
            Layout.preferredHeight: banner.rootObj.s(44)
            Layout.alignment: Qt.AlignVCenter

            LoaderIcon {
                anchors.centerIn: parent
                width: parent.width / 0.72
                height: width
                accentColor: ThemeBackend.mauve
                running: banner.animActive
                morphSpeed: 0.3
            }

            Text {
                anchors.centerIn: parent
                text: "󰏘"
                color: ThemeBackend.crust
                font.family: ThemeBackend.iconFont
                font.pixelSize: banner.rootObj.s(19)
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: banner.rootObj.s(3)

            RowLayout {
                Layout.fillWidth: true
                spacing: banner.rootObj.s(8)
                layoutDirection: I18n.layoutDirection

                Rectangle {
                    id: newBadge
                    property real glow: 0.0
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: newLabel.implicitWidth + banner.rootObj.s(16)
                    implicitHeight: newLabel.implicitHeight + banner.rootObj.s(6)
                    radius: height / 2
                    color: Qt.alpha(ThemeBackend.mauve, 0.18 + 0.08 * glow)

                    SequentialAnimation on glow {
                        running: banner.animActive
                        loops: Animation.Infinite
                        NumberAnimation { from: 0.0; to: 1.0; duration: 1600; easing.type: Easing.InOutSine }
                        NumberAnimation { from: 1.0; to: 0.0; duration: 1600; easing.type: Easing.InOutSine }
                    }

                    Text {
                        id: newLabel
                        anchors.centerIn: parent
                        text: I18n.t("guide.theme.community_banner.new", "New")
                        color: ThemeBackend.mauve
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: banner.rootObj.s(11)
                        font.weight: Font.DemiBold
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: I18n.t("guide.theme.community_banner.title", "Try community presets")
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: banner.rootObj.s(17)
                    font.bold: true
                    horizontalAlignment: I18n.textAlignment
                    elide: Text.ElideRight
                }
            }

            Text {
                Layout.fillWidth: true
                text: I18n.t("guide.theme.community_banner.desc", "Find themes made by other people and install them in one click")
                color: ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: banner.rootObj.s(12)
                horizontalAlignment: I18n.textAlignment
                wrapMode: Text.WordWrap
            }
        }

        ClickButton {
            Layout.alignment: Qt.AlignVCenter
            implicitHeight: banner.rootObj.s(30)
            buttonText: I18n.t("guide.theme.community_banner.open", "Open in settings")
            buttonIcon: "󰡉"
            accentColor: ThemeBackend.liquidGlass ? ThemeBackend.surface1 : Qt.darker(ThemeBackend.mauve, 1.3)
            textColor: ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.crust
            cornerRadius: Math.min(ThemeBackend.borderRadius, banner.rootObj.s(8))
            horizontalPadding: banner.rootObj.s(14)
            iconFontSize: banner.rootObj.s(13)
            textFontSize: banner.rootObj.s(12)
            onTriggered: banner.rootObj.gotoTab("general", "general_presets_community")
        }

        ClickButton {
            Layout.alignment: Qt.AlignVCenter
            implicitHeight: banner.rootObj.s(30)
            buttonText: I18n.t("guide.theme.community_banner.website", "Visit website")
            buttonIcon: "󰏌"
            accentColor: ThemeBackend.blue
            textColor: ThemeBackend.crust
            cornerRadius: Math.min(ThemeBackend.borderRadius, banner.rootObj.s(8))
            horizontalPadding: banner.rootObj.s(14)
            iconFontSize: banner.rootObj.s(13)
            textFontSize: banner.rootObj.s(12)
            onTriggered: Qt.openUrlExternally(CommunityPresets.browseUrl)
        }
    }
}
