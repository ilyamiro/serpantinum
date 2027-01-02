import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../"
import ".."
import "../../reusables"

Item {
    id: sidebar

    property string title: ""
    property int count: 0
    property Component headerContent: null
    property var sections: WidgetRegistry.sections
    property string scope: ""
    property var hostScreen: null
    property string wallpaper: ""
    property real zoom: 0
    property bool gridEnabled: false
    property bool keysEnabled: true
    property bool clearVisible: true
    property string clearIcon: "󰗩"
    property color clearHoverColor: ThemeBackend.red

    signal clearClicked()
    signal gridClicked()
    signal doneClicked()
    signal picked(var entry)

    readonly property Item glassBackdropItem: surface.backdrop
    readonly property real cornerRadius: ThemeBackend.borderRadius
    readonly property real gap: Scaler.s(8)
    readonly property real padding: Scaler.s(12)
    readonly property real scrollGutter: Scaler.s(12)
    property int currentIndex: Math.max(0, sidebar.sections.findIndex(section => section.id === WidgetPickerState.lastSectionId))
    property bool settled: false

    onZoomChanged: if (sidebar.zoom === 1) sidebar.settled = true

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
        enabled: sidebar.keysEnabled
        onActivated: sidebar.cycleSection(1)
    }

    Shortcut {
        sequence: "Backtab"
        enabled: sidebar.keysEnabled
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
        spacing: Scaler.s(10)

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: sidebar.headerContent ? 0 : Scaler.s(3)
            spacing: Scaler.s(6)

            Text {
                visible: sidebar.title !== ""
                text: sidebar.title
                font.family: ThemeBackend.fontFamily
                font.pixelSize: Scaler.s(14)
                font.bold: true
                color: ThemeBackend.text
            }

            Rectangle {
                visible: sidebar.count > 0
                implicitWidth: Math.max(implicitHeight, countText.implicitWidth + Scaler.s(10))
                implicitHeight: Scaler.s(18)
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
                    text: sidebar.count
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: Scaler.s(10)
                    font.bold: true
                    color: ThemeBackend.subtext0
                }
            }

            Loader {
                Layout.fillWidth: true
                sourceComponent: sidebar.headerContent
            }

            IconButton {
                size: Scaler.s(26)
                cornerRadius: Math.min(sidebar.cornerRadius, size / 2)
                buttonIcon: sidebar.clearIcon
                iconFontSize: Scaler.s(13)
                accentColor: ThemeBackend.surface0
                textColor: isHoveredOrHighlighted ? sidebar.clearHoverColor : ThemeBackend.subtext0
                visible: sidebar.clearVisible
                onClicked: sidebar.clearClicked()
            }

            IconButton {
                size: Scaler.s(26)
                cornerRadius: Math.min(sidebar.cornerRadius, size / 2)
                buttonIcon: "󰕰"
                iconFontSize: Scaler.s(13)
                accentColor: sidebar.gridEnabled ? ThemeBackend.mauve : ThemeBackend.surface0
                textColor: sidebar.gridEnabled ? ThemeBackend.crust : (isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.subtext0)
                onClicked: sidebar.gridClicked()
            }

            ClickButton {
                implicitHeight: Scaler.s(26)
                horizontalPadding: Scaler.s(12)
                cornerRadius: Math.min(sidebar.cornerRadius, implicitHeight / 2)
                buttonText: I18n.t("widgets.redactor.done")
                textFontSize: Scaler.s(11)
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.crust
                onClicked: sidebar.doneClicked()
            }
        }

        Rectangle {
            id: tabBar

            readonly property real inset: Scaler.s(2)
            readonly property real innerWidth: width - inset * 2
            readonly property int count: sidebar.sections.length
            readonly property real idleWidth: count > 1 ? Math.min(Scaler.s(40), (innerWidth - Scaler.s(124)) / (count - 1)) : 0
            readonly property real openWidth: innerWidth - idleWidth * (count - 1)
            readonly property real itemRadius: Math.min(Math.max(0, sidebar.cornerRadius - inset), (height - inset * 2) / 2)

            Layout.fillWidth: true
            Layout.preferredHeight: Scaler.s(30)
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
                        spacing: Scaler.s(6)

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: tab.modelData.icon
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: Scaler.s(14)
                            color: tab.ink
                            Behavior on color { ColorAnimation { duration: 150 } }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: tab.current
                            width: Math.min(implicitWidth, tabBar.openWidth - Scaler.s(36))
                            text: tab.modelData.name
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Scaler.s(11)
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
                        enabled: tab.index < 9 && sidebar.keysEnabled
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
                        let shown = page.modelData.items.filter(item => !item.scopes || item.scopes.includes(sidebar.scope));
                        let entries = shown.map(item => {
                            let size = item.size || WidgetRegistry.defaultSize(item.id, "", sidebar.hostScreen);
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
                        leftPadding: Scaler.s(4)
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
                                hostScreen: sidebar.hostScreen
                                wallpaper: sidebar.wallpaper
                                inView: sidebar.settled && page.visible && y < page.contentY + page.height && y + height > page.contentY
                                loadAllowed: page.x === 0
                                width: modelData.wide ? cards.width : Math.floor((cards.width - cards.spacing) / 2)
                                onPicked: sidebar.picked(entry)
                            }
                        }
                    }
                }
            }
        }
    }
}
