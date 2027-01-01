import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../"
import "../reusables"
import "../reusables/buttons"

Rectangle {
    id: sidebar
    required property var popup
    property alias tabsView: tabsFlickable
    property alias tabsItems: tabsRepeater

    readonly property real rowHeight: popup.s(34)
    readonly property real gap: popup.s(2)
    readonly property real iconBox: popup.s(24)
    readonly property color activeColor: ThemeBackend.mauve
    readonly property color activeInk: ThemeBackend.liquidGlass ? ThemeBackend.mauve : ThemeBackend.crust

    x: I18n.rtl ? (parent.width - width) : 0
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: popup.compact ? popup.s(64) : popup.s(232)
    color: sidebarGlass.active ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

    topLeftRadius: !I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
    bottomLeftRadius: !I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
    topRightRadius: I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
    bottomRightRadius: I18n.rtl ? ThemeBackend.clampedBorderRadius : 0

    Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

    opacity: popup.introSidebar
    transform: Translate { x: (I18n.rtl ? popup.s(30) : popup.s(-30)) * (1.0 - popup.introSidebar) }

    GlassFill {
        id: sidebarGlass
        anchors.fill: parent
        topLeftRadius: sidebar.topLeftRadius
        topRightRadius: sidebar.topRightRadius
        bottomLeftRadius: sidebar.bottomLeftRadius
        bottomRightRadius: sidebar.bottomRightRadius
        tintColor: ThemeBackend.surface0
        tintAmount: 0.2
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: popup.s(12)
        spacing: popup.s(8)

        RowLayout {
            layoutDirection: I18n.layoutDirection
            Layout.fillWidth: true
            Layout.preferredHeight: popup.s(40)
            spacing: popup.s(8)

            Text {
                visible: !popup.compact
                Layout.fillWidth: true
                Layout.leftMargin: popup.s(10)
                horizontalAlignment: I18n.textAlignment
                text: I18n.t("guide.settings", "Settings")
                font.family: ThemeBackend.fontFamily
                font.pixelSize: popup.s(15)
                font.bold: true
                color: ThemeBackend.text
            }

            Item { visible: popup.compact; Layout.fillWidth: true }

            IconButton {
                id: searchBtn
                size: popup.s(34)
                Layout.preferredWidth: popup.s(34)
                Layout.preferredHeight: popup.s(34)
                Layout.alignment: Qt.AlignVCenter
                cornerRadius: ThemeBackend.borderRadius
                buttonIcon: "󰍉"
                iconFontSize: popup.s(16)
                glassShadow: 0
                accentColor: popup.searchActive ? Qt.alpha(ThemeBackend.mauve, 0.16) : Qt.alpha(ThemeBackend.surface0, 0.7)
                textColor: popup.searchActive ? ThemeBackend.mauve : ThemeBackend.text
                onClicked: popup.searchActive ? popup.closeSearch() : popup.openSearch()
            }

            Item { visible: popup.compact; Layout.fillWidth: true }
        }

        Flickable {
            id: tabsFlickable
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentHeight: tabsCol.implicitHeight + popup.s(8)
            contentWidth: width
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Rectangle {
                id: pill
                readonly property Item row: {
                    void tabsRepeater.count;
                    let item = tabsRepeater.itemAt(sidebar.popup.currentTab);
                    return item ? item.row : null;
                }
                readonly property real targetY: row ? row.parent.y + row.y : 0

                z: -1
                visible: row !== null && sidebar.popup.visible
                width: tabsCol.width
                y: Math.max(0, morph.start)
                height: Math.max(0, morph.start + morph.stretch + sidebar.rowHeight - y)
                radius: Math.min(sidebar.rowHeight / 2, ThemeBackend.borderRadius)
                color: pillGlass.active ? "transparent" : sidebar.activeColor
                opacity: sidebar.popup.getTabOpacity(sidebar.popup.currentTab)
                transform: Translate { x: (I18n.rtl ? popup.s(24) : popup.s(-24)) * (1.0 - popup.getTabProgress(sidebar.popup.currentTab)) }

                property real lift: pillGlass.active && morph.stretch > 0.5 ? 1.0 : 0.0
                Behavior on lift { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                scale: 1.0 + 0.04 * lift

                GlassFill {
                    id: pillGlass
                    anchors.fill: parent
                    radius: parent.radius
                    tintColor: sidebar.activeColor
                    tintAmount: 0.22
                    press: 0.3 + 0.7 * pill.lift
                }

                StretchSpring {
                    id: morph
                    target: pill.targetY
                    animated: sidebar.popup.settledTab >= 0 && sidebar.popup.introSidebar > 0
                }
            }

            ColumnLayout {
                id: tabsCol
                width: tabsFlickable.width
                spacing: sidebar.gap

                Repeater {
                    id: tabsRepeater
                    model: popup.tabsDefinition.length
                    delegate: ColumnLayout {
                        id: entry
                        required property int index
                        readonly property var tab: popup.tabsModel[index]
                        readonly property bool startsGroup: !!tab.group || !!tab.separatorBefore
                        readonly property alias row: row

                        Layout.fillWidth: true
                        spacing: 0
                        opacity: popup.getTabOpacity(index)
                        transform: Translate { x: (I18n.rtl ? popup.s(24) : popup.s(-24)) * (1.0 - popup.getTabProgress(index)) }

                        Item {
                            visible: entry.startsGroup
                            Layout.fillWidth: true
                            Layout.preferredHeight: !!entry.tab.group && !popup.compact ? popup.s(28) : popup.s(10)

                            Text {
                                visible: !!entry.tab.group && !popup.compact
                                anchors.fill: parent
                                anchors.leftMargin: popup.s(14)
                                anchors.rightMargin: popup.s(14)
                                anchors.bottomMargin: popup.s(5)
                                verticalAlignment: Text.AlignBottom
                                horizontalAlignment: I18n.textAlignment
                                text: entry.tab.group ? I18n.t("guide.groups." + entry.tab.group) : ""
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: popup.s(11)
                                font.weight: Font.DemiBold
                                color: ThemeBackend.subtext0
                                elide: Text.ElideRight
                            }
                        }

                        Rectangle {
                            id: row
                            readonly property real middle: entry.y + y + height / 2
                            readonly property bool covered: pill.visible && pill.y <= middle && pill.y + pill.height >= middle
                            readonly property color ink: covered ? sidebar.activeInk : (mouse.containsMouse ? ThemeBackend.text : ThemeBackend.subtext1)

                            Layout.fillWidth: true
                            Layout.preferredHeight: sidebar.rowHeight
                            radius: pill.radius
                            color: mouse.containsMouse && !covered && !hoverGlass.active ? Qt.alpha(ThemeBackend.text, 0.06) : "transparent"
                            Behavior on color { ColorAnimation { duration: 90 } }

                            GlassFill {
                                id: hoverGlass
                                anchors.fill: parent
                                radius: parent.radius
                                allowed: mouse.containsMouse && !row.covered
                                tintColor: ThemeBackend.surface1
                                tintAmount: 0.25
                                press: mouse.pressed ? 0.8 : 0.2
                            }

                            RowLayout {
                                layoutDirection: I18n.layoutDirection
                                anchors.fill: parent
                                anchors.leftMargin: popup.compact ? (row.width - sidebar.iconBox) / 2 : popup.s(12)
                                anchors.rightMargin: popup.compact ? (row.width - sidebar.iconBox) / 2 : popup.s(12)
                                spacing: popup.s(12)

                                Text {
                                    Layout.preferredWidth: sidebar.iconBox
                                    Layout.alignment: Qt.AlignVCenter
                                    horizontalAlignment: Text.AlignHCenter
                                    text: entry.tab.icon
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: popup.s(17)
                                    color: row.ink
                                }

                                Text {
                                    visible: !popup.compact
                                    text: popup.tabTitle(entry.tab)
                                    font.family: ThemeBackend.fontFamily
                                    font.weight: Font.Medium
                                    font.pixelSize: popup.s(13)
                                    color: row.ink
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignVCenter
                                    horizontalAlignment: I18n.textAlignment
                                    elide: Text.ElideRight
                                }
                            }

                            MouseArea {
                                id: mouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    popup.closeSearch();
                                    popup.forceActiveFocus();
                                    if (popup.currentTab !== entry.index) popup.navigate(entry.index, 0);
                                }
                            }
                        }
                    }
                }
            }
        }

        ClickButton {
            visible: Updater.state === "available"
                || Updater.state === "downloading"
                || Updater.state === "ready"
                || Updater.state === "needs_system"
                || Updater.state === "error"
            Layout.fillWidth: true
            implicitHeight: popup.s(38)
            cornerRadius: ThemeBackend.borderRadius
            buttonText: {
                if (popup.compact) return "";
                if (Updater.state === "downloading") {
                    return I18n.t("updater.sidebar.downloading", { pct: Math.round(Updater.progress * 100) }) || ("Downloading update… " + Math.round(Updater.progress * 100) + "%");
                }
                if (Updater.state === "ready") return I18n.t("updater.sidebar.ready") || "Restart to update";
                if (Updater.state === "needs_system") return I18n.t("updater.sidebar.needs_system") || "Update needs your password";
                if (Updater.state === "error") return I18n.t("updater.sidebar.failed") || "Update failed";
                return I18n.t("guide.update_available") || "Update available";
            }
            buttonIcon: Updater.state === "error" ? "󰀨" : (Updater.state === "needs_system" ? "󰌋" : "󰚰")
            iconFontSize: popup.s(16)
            textFontSize: popup.s(13)
            accentColor: Updater.state === "error" ? ThemeBackend.red : (Updater.state === "needs_system" ? ThemeBackend.peach : (Updater.state === "downloading" ? ThemeBackend.mauve : ThemeBackend.green))
            textColor: ThemeBackend.crust
            onClicked: popup.gotoTab("home")
        }
    }
}
