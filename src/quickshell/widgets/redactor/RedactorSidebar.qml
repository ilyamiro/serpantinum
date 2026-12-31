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
    readonly property real controlHeight: Scaler.s(42)
    readonly property real gap: Scaler.s(8)
    readonly property real cornerRadius: ThemeBackend.borderRadius
    property int currentIndex: 0
    property bool settled: false

    Connections {
        target: sidebar.redactor
        function onZoomChanged() {
            if (sidebar.redactor.zoom === 1) sidebar.settled = true;
        }
    }

    function showSection(index) {
        let section = sectionRepeater.itemAt(index);
        if (!section) return;
        sidebar.currentIndex = index;
        listScroll.to = Math.max(0, Math.min(section.y, list.contentHeight - list.height));
        listScroll.restart();
    }

    function syncCurrentIndex() {
        let index = 0;
        for (let i = 0; i < sectionRepeater.count; i++) {
            let section = sectionRepeater.itemAt(i);
            if (section && section.y <= list.contentY + list.height / 3) index = i;
        }
        sidebar.currentIndex = index;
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
        anchors.margins: Scaler.s(12)
        spacing: Scaler.s(12)

        RowLayout {
            Layout.fillWidth: true
            spacing: Scaler.s(6)

            Repeater {
                model: WidgetRegistry.sections

                ClickButton {
                    id: chip
                    required property var modelData
                    required property int index
                    readonly property bool current: sidebar.currentIndex === index

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: sidebar.controlHeight
                    horizontalPadding: 0
                    cornerRadius: sidebar.cornerRadius
                    buttonIcon: chip.modelData.icon
                    iconFontSize: Scaler.s(17)
                    accentColor: chip.current ? ThemeBackend.mauve : ThemeBackend.surface0
                    textColor: chip.current ? ThemeBackend.crust : ThemeBackend.text
                    onClicked: sidebar.showSection(chip.index)

                    Shortcut {
                        sequence: String(chip.index + 1)
                        enabled: chip.index < 9 && !sidebar.redactor.imagePickerOpen && !sidebar.redactorWindow.textInputFocused
                        onActivated: sidebar.showSection(chip.index)
                    }
                }
            }
        }

        Flickable {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.rightMargin: -Scaler.s(12)
            contentWidth: width
            contentHeight: sectionColumn.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            onMovementStarted: listScroll.stop()
            onContentYChanged: if (moving) sidebar.syncCurrentIndex()

            HoverHandler {
                id: listHover
            }

            ScrollBar.vertical: StyledScrollBar {
                hoveredActive: listHover.hovered
                leftPadding: Scaler.s(4)
                rightPadding: Scaler.s(4)
            }

            NumberAnimation {
                id: listScroll
                target: list
                property: "contentY"
                duration: 220
                easing.type: Easing.OutCubic
            }

            Column {
                id: sectionColumn
                width: list.width - Scaler.s(12)
                spacing: Scaler.s(16)

                Repeater {
                    id: sectionRepeater
                    model: WidgetRegistry.sections

                    Column {
                        id: section
                        required property var modelData
                        readonly property var items: {
                            let entries = section.modelData.items.map(item => {
                                let size = WidgetRegistry.defaultSize(item.id, "", sidebar.redactorWindow.targetScreen);
                                return { item: item, wide: size.w / size.h >= 2 };
                            });
                            let narrow = entries.filter(e => !e.wide);
                            if (narrow.length % 2 === 1) narrow[narrow.length - 1].wide = true;
                            return entries.filter(e => !narrow.includes(e)).concat(narrow);
                        }

                        width: sectionColumn.width
                        spacing: sidebar.gap

                        Text {
                            text: section.modelData.name
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: Scaler.s(13)
                            font.bold: true
                            color: ThemeBackend.subtext0
                        }

                        Flow {
                            id: cards
                            width: section.width
                            spacing: sidebar.gap

                            Repeater {
                                model: section.items

                                RedactorWidgetCard {
                                    required property var modelData
                                    readonly property real cardY: section.y + cards.y + y

                                    entry: modelData.item
                                    hostScreen: sidebar.redactorWindow.targetScreen
                                    sampleImage: sidebar.redactor.wallpaperStill
                                    inView: sidebar.settled && cardY < list.contentY + list.height && cardY + height > list.contentY
                                    width: modelData.wide ? cards.width : Math.floor((cards.width - cards.spacing) / 2)
                                    height: Scaler.s(modelData.wide ? 136 : 164)
                                    onPicked: sidebar.redactor.addWidget(entry.id)
                                }
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Scaler.s(6)

            IconButton {
                size: sidebar.controlHeight
                cornerRadius: sidebar.cornerRadius
                buttonIcon: "󰕰"
                iconFontSize: Scaler.s(16)
                accentColor: sidebar.redactor.gridEnabled ? ThemeBackend.mauve : ThemeBackend.surface0
                textColor: sidebar.redactor.gridEnabled ? ThemeBackend.crust : ThemeBackend.text
                onClicked: {
                    sidebar.redactor.gridEnabled = !sidebar.redactor.gridEnabled;
                    if (sidebar.redactor.gridEnabled) sidebar.redactor.snapAllWidgetsToGrid();
                }
            }

            IconButton {
                size: sidebar.controlHeight
                cornerRadius: sidebar.cornerRadius
                buttonIcon: "󰑐"
                iconFontSize: Scaler.s(16)
                accentColor: ThemeBackend.surface0
                textColor: ThemeBackend.text
                visible: sidebar.redactor.activeWidgetsModel.count > 0
                onClicked: sidebar.redactor.removeAllWidgets()
            }

            ClickButton {
                Layout.fillWidth: true
                implicitHeight: sidebar.controlHeight
                cornerRadius: sidebar.cornerRadius
                buttonText: I18n.t("widgets.redactor.done")
                textFontSize: Scaler.s(12)
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.crust
                onClicked: sidebar.redactorWindow.exitRedactor()
            }
        }
    }
}
