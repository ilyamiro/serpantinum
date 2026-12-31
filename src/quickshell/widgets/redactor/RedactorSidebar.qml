import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../"
import ".."
import "../../reusables"

Item {
    id: sidebar

    required property var redactor
    required property var redactorWindow

    readonly property Item glassBackdropItem: surface.backdrop
    readonly property real cornerRadius: ThemeBackend.borderRadius
    readonly property real gap: Scaler.s(6)
    readonly property real padding: Scaler.s(10)
    readonly property real scrollGutter: Scaler.s(10)
    readonly property var sections: WidgetRegistry.sections
    readonly property int widgetCount: sidebar.redactor.activeWidgetsModel.count
    property int currentIndex: Math.max(0, sidebar.sections.findIndex(section => section.id === WidgetPickerState.lastSectionId))
    property bool settled: false

    Connections {
        target: sidebar.redactor
        function onZoomChanged() {
            if (sidebar.redactor.zoom === 1) sidebar.settled = true;
        }
    }

    function showSection(index) {
        let section = sidebar.sections[index];
        if (!section) return;
        sidebar.currentIndex = index;
        WidgetPickerState.lastSectionId = section.id;
    }

    function cycleSection(step) {
        let count = sidebar.sections.length;
        if (count > 0) sidebar.showSection((sidebar.currentIndex + step + count) % count);
    }

    onSectionsChanged: if (sidebar.currentIndex >= sidebar.sections.length) sidebar.currentIndex = 0

    Shortcut {
        sequence: "Tab"
        enabled: !sidebar.redactor.imagePickerOpen && !sidebar.redactorWindow.textInputFocused
        onActivated: sidebar.cycleSection(1)
    }

    Shortcut {
        sequence: "Backtab"
        enabled: !sidebar.redactor.imagePickerOpen && !sidebar.redactorWindow.textInputFocused
        onActivated: sidebar.cycleSection(-1)
    }

    AttachedSurface {
        id: surface
        kind: "widgetsidebar"
        offset: Qt.point(sidebar.x, sidebar.y)
        rects: [{ x: 0, y: 0, w: sidebar.width, h: sidebar.height, r: [sidebar.cornerRadius, sidebar.cornerRadius, sidebar.cornerRadius, sidebar.cornerRadius] }]
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        hoverEnabled: true
        onWheel: (wheel) => wheel.accepted = true
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: sidebar.padding
        spacing: Scaler.s(7)

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Scaler.s(2)
            spacing: Scaler.s(4)

            Text {
                text: I18n.t("guide.tabs.display_widgets", "Widgets")
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Scaler.s(12)
                font.bold: true
                color: ThemeBackend.text
            }

            Rectangle {
                visible: sidebar.widgetCount > 0
                implicitWidth: Math.max(implicitHeight, countText.implicitWidth + Scaler.s(7))
                implicitHeight: Scaler.s(14)
                radius: Math.min(sidebar.cornerRadius, height / 2)
                color: countGlass.active ? "transparent" : ThemeBackend.surface0

                GlassFill {
                    id: countGlass
                    anchors.fill: parent
                    radius: parent.radius
                    tintColor: ThemeBackend.surface0
                    tintAmount: 0.25
                }

                Text {
                    id: countText
                    anchors.centerIn: parent
                    text: sidebar.widgetCount
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Scaler.s(9)
                    font.bold: true
                    color: ThemeBackend.subtext0
                }
            }

            Item {
                Layout.fillWidth: true
            }

            IconButton {
                size: Scaler.s(20)
                cornerRadius: Math.min(sidebar.cornerRadius, size / 2)
                buttonIcon: "󰗩"
                iconFontSize: Scaler.s(11)
                accentColor: ThemeBackend.surface0
                textColor: isHoveredOrHighlighted ? ThemeBackend.red : ThemeBackend.subtext0
                visible: sidebar.widgetCount > 0
                onClicked: sidebar.redactor.removeAllWidgets()
            }

            IconButton {
                size: Scaler.s(20)
                cornerRadius: Math.min(sidebar.cornerRadius, size / 2)
                buttonIcon: "󰕰"
                iconFontSize: Scaler.s(11)
                accentColor: sidebar.redactor.gridEnabled ? ThemeBackend.mauve : ThemeBackend.surface0
                textColor: sidebar.redactor.gridEnabled ? ThemeBackend.crust : (isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.subtext0)
                onClicked: {
                    sidebar.redactor.gridEnabled = !sidebar.redactor.gridEnabled;
                    if (sidebar.redactor.gridEnabled) sidebar.redactor.snapAllWidgetsToGrid();
                }
            }

            ClickButton {
                implicitHeight: Scaler.s(20)
                horizontalPadding: Scaler.s(8)
                cornerRadius: Math.min(sidebar.cornerRadius, implicitHeight / 2)
                buttonText: I18n.t("widgets.redactor.done")
                textFontSize: Scaler.s(10)
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.crust
                onClicked: sidebar.redactorWindow.exitRedactor()
            }
        }

        Rectangle {
            id: tabBar

            readonly property real inset: Scaler.s(2)
            readonly property real innerWidth: width - inset * 2
            readonly property int count: sidebar.sections.length
            readonly property real idleWidth: count > 1 ? Math.min(Scaler.s(34), (innerWidth - Scaler.s(110)) / (count - 1)) : 0
            readonly property real openWidth: innerWidth - idleWidth * (count - 1)
            readonly property real itemRadius: Math.min(Math.max(0, sidebar.cornerRadius - inset), (height - inset * 2) / 2)

            Layout.fillWidth: true
            Layout.preferredHeight: Scaler.s(23)
            radius: Math.min(sidebar.cornerRadius, height / 2)
            color: trackGlass.active ? "transparent" : ThemeBackend.surface0

            GlassFill {
                id: trackGlass
                anchors.fill: parent
                radius: parent.radius
                tintColor: ThemeBackend.surface0
                tintAmount: 0.25
            }

            Rectangle {
                x: tabBar.inset + sidebar.currentIndex * tabBar.idleWidth
                y: tabBar.inset
                width: tabBar.openWidth
                height: tabBar.height - tabBar.inset * 2
                radius: tabBar.itemRadius
                color: pillGlass.active ? "transparent" : ThemeBackend.mauve
                Behavior on x { enabled: sidebar.settled; NumberAnimation { duration: 320; easing.type: Easing.OutQuint } }

                GlassFill {
                    id: pillGlass
                    anchors.fill: parent
                    radius: parent.radius
                    tintColor: ThemeBackend.mauve
                    tintAmount: 0.22
                }
            }

            Repeater {
                model: sidebar.sections

                Item {
                    id: tab
                    required property var modelData
                    required property int index
                    readonly property bool current: sidebar.currentIndex === index
                    readonly property color ink: current
                        ? (ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.crust)
                        : (tabMa.containsMouse ? ThemeBackend.text : ThemeBackend.subtext0)

                    x: tabBar.inset + index * tabBar.idleWidth + (index > sidebar.currentIndex ? tabBar.openWidth - tabBar.idleWidth : 0)
                    y: tabBar.inset
                    width: current ? tabBar.openWidth : tabBar.idleWidth
                    height: tabBar.height - tabBar.inset * 2
                    clip: true
                    Behavior on x { enabled: sidebar.settled; NumberAnimation { duration: 320; easing.type: Easing.OutQuint } }
                    Behavior on width { enabled: sidebar.settled; NumberAnimation { duration: 320; easing.type: Easing.OutQuint } }

                    Row {
                        anchors.centerIn: parent
                        spacing: Scaler.s(5)

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: tab.modelData.icon
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: Scaler.s(12)
                            color: tab.ink
                            Behavior on color { ColorAnimation { duration: 150 } }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: tab.current
                            width: Math.min(implicitWidth, tabBar.openWidth - Scaler.s(30))
                            text: tab.modelData.name
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Scaler.s(10)
                            font.bold: true
                            color: tab.ink
                        }
                    }

                    MouseArea {
                        id: tabMa
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (tab.current) return;
                            Sounds.playSfx("reusables/clickbutton/click.wav");
                            sidebar.showSection(tab.index);
                        }
                    }

                    Shortcut {
                        sequence: String(tab.index + 1)
                        enabled: tab.index < 9 && !sidebar.redactor.imagePickerOpen && !sidebar.redactorWindow.textInputFocused
                        onActivated: sidebar.showSection(tab.index)
                    }
                }
            }
        }

        Item {
            id: pages
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.rightMargin: -sidebar.padding
            clip: true

            Repeater {
                model: sidebar.sections

                Flickable {
                    id: page
                    required property var modelData
                    required property int index
                    readonly property bool current: sidebar.currentIndex === index
                    readonly property var items: {
                        let entries = page.modelData.items.map(item => {
                            let size = WidgetRegistry.defaultSize(item.id, "", sidebar.redactorWindow.targetScreen);
                            return { item: item, wide: size.w / size.h >= 2.6 };
                        });
                        let narrow = entries.filter(e => !e.wide);
                        if (narrow.length % 2 === 1) narrow[narrow.length - 1].wide = true;
                        return entries.filter(e => !narrow.includes(e)).concat(narrow);
                    }

                    x: current ? 0 : Scaler.s(index < sidebar.currentIndex ? -28 : 28)
                    width: pages.width
                    height: pages.height
                    opacity: current ? 1 : 0
                    visible: opacity > 0
                    enabled: current
                    contentWidth: width
                    contentHeight: cards.height
                    boundsBehavior: Flickable.StopAtBounds
                    Behavior on x { enabled: sidebar.settled; NumberAnimation { duration: 320; easing.type: Easing.OutQuint } }
                    Behavior on opacity { enabled: sidebar.settled; NumberAnimation { duration: page.current ? 220 : 90; easing.type: Easing.OutQuad } }

                    HoverHandler {
                        id: pageHover
                    }

                    ScrollBar.vertical: StyledScrollBar {
                        visible: page.contentHeight > page.height
                        hoveredActive: pageHover.hovered
                        barWidth: Scaler.s(3)
                        leftPadding: Scaler.s(3)
                        rightPadding: Scaler.s(4)
                    }

                    Flow {
                        id: cards
                        width: page.width - sidebar.scrollGutter
                        spacing: sidebar.gap

                        Repeater {
                            model: page.items

                            RedactorWidgetCard {
                                required property var modelData

                                entry: modelData.item
                                hostScreen: sidebar.redactorWindow.targetScreen
                                wallpaper: sidebar.redactor.wallpaperStill
                                inView: sidebar.settled && page.visible && y < page.contentY + page.height && y + height > page.contentY
                                loadAllowed: page.x === 0
                                width: modelData.wide ? cards.width : Math.floor((cards.width - cards.spacing) / 2)
                                onPicked: sidebar.redactor.addWidget(entry.id)
                            }
                        }
                    }
                }
            }
        }
    }
}
