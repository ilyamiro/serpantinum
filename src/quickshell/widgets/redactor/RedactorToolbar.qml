import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import "../../"
import ".."
import "../../reusables"

Item {
    id: root

    required property var redactor
    required property var redactorWindow

    property int currentIndex: -1
    readonly property var sections: WidgetRegistry.sections
    readonly property real targetOpacity: (root.panelOpen || redactor.selectedId === "" || !redactor.toolbarObscured) ? 1.0 : 0.0
    property real animatedOpacity: targetOpacity
    Behavior on animatedOpacity { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }

    anchors.bottom: parent.bottom
    anchors.bottomMargin: s(24)
    anchors.horizontalCenter: parent.horizontalCenter
    opacity: animatedOpacity * redactor.openProgress
    visible: animatedOpacity > 0
    enabled: animatedOpacity > 0 && !redactorWindow.isClosing

    readonly property bool panelOpen: (root.currentIndex >= 0 && root.currentIndex < root.sections.length)
    property Item glassBackdropItem: pickerSurface.backdrop

    readonly property real controlHeight: s(42)
    readonly property real dockPadding: s(10)
    readonly property real groupSpacing: s(12)
    readonly property real tileWidth: s(64)
    readonly property real tileSpacing: s(8)
    readonly property real panelPadding: s(16)

    readonly property real filletRadius: ThemeBackend.borderRadius
    readonly property real drawerMaxWidth: Math.max(root.tileWidth + root.panelPadding * 2, root.width - root.filletRadius * 4)
    readonly property int columns: Math.max(1, Math.floor((root.drawerMaxWidth - root.panelPadding * 2 + root.tileSpacing) / (root.tileWidth + root.tileSpacing)))
    readonly property real drawerTargetWidth: root.shownColumns * root.tileWidth + (root.shownColumns - 1) * root.tileSpacing + root.panelPadding * 2
    property real drawerWidth: drawerTargetWidth
    Behavior on drawerWidth { enabled: drawer.visible; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    readonly property real drawerTarget: root.panelOpen ? drawerContent.implicitHeight : 0
    property real drawerHeight: drawerTarget
    Behavior on drawerHeight { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

    function s(val) { return Scaler.s(val); }

    readonly property var panelContent: {
        let sec = root.sections[root.currentIndex];
        return { items: sec ? sec.items : [] };
    }

    property var shown: ({ items: [] })

    readonly property int shownColumns: Math.max(1, Math.min(root.columns, root.shown.items.length))

    Binding {
        target: root
        property: "shown"
        value: root.panelContent
        when: root.panelOpen
        restoreMode: Binding.RestoreNone
    }

    function activate(entry) {
        root.close();
        root.redactor.addWidget(entry.id);
    }

    function revealChip(chip) {
        if (!chip || !chipFlick.interactive) return;
        let target = chipFlick.contentX;
        if (chip.x < target) target = chip.x;
        else if (chip.x + chip.width > target + chipFlick.width) target = chip.x + chip.width - chipFlick.width;
        root.scrollChipsTo(target);
    }

    function scrollChipsTo(x) {
        chipScroll.stop();
        chipScroll.to = Math.max(0, Math.min(chipFlick.contentWidth - chipFlick.width, x));
        chipScroll.start();
    }

    function cycleSection(step) {
        let n = root.sections.length;
        if (n === 0) return;
        let from = root.currentIndex < 0 ? (step > 0 ? -1 : 0) : root.currentIndex;
        root.toggleSection(((from + step) % n + n) % n);
    }

    function toggleSection(index) {
        if (root.currentIndex === index) {
            root.currentIndex = -1;
            return;
        }
        root.revealChip(chipRepeater.itemAt(index));
        root.currentIndex = index;
    }

    function close() {
        root.currentIndex = -1;
    }

    function dismiss() {
        if (!root.panelOpen) return false;
        root.close();
        return true;
    }

    implicitHeight: root.controlHeight + root.dockPadding * 2
    implicitWidth: Math.min(redactor.width - s(48), dockRow.implicitWidth + root.dockPadding * 2)
    width: implicitWidth
    height: implicitHeight

    onVisibleChanged: if (!visible) root.close()
    onSectionsChanged: if (root.currentIndex >= root.sections.length) root.currentIndex = -1

    onCurrentIndexChanged: {
        let sec = root.sections[root.currentIndex];
        if (sec) WidgetPickerState.lastSectionId = sec.id;
    }

    Component.onCompleted: {
        if (root.redactor.host.targetSelectedWidgetId !== "") return;
        let idx = root.sections.findIndex(sec => sec.id === WidgetPickerState.lastSectionId);
        if (idx >= 0) root.currentIndex = idx;
    }

    Shortcut {
        sequences: ["Tab", "Right"]
        enabled: root.visible && root.panelOpen
        onActivated: root.cycleSection(1)
    }

    Shortcut {
        sequences: ["Backtab", "Left"]
        enabled: root.visible && root.panelOpen
        onActivated: root.cycleSection(-1)
    }

    Repeater {
        model: Math.min(9, root.sections.length)

        Item {
            required property int index

            Shortcut {
                sequence: String(index + 1)
                enabled: root.visible && !root.redactorWindow.textInputFocused
                onActivated: root.toggleSection(index)
            }
        }
    }

    Item {
        parent: root.Window.window ? root.Window.window.contentItem : null
        width: parent ? parent.width : 0
        height: parent ? parent.height : 0
        visible: root.panelOpen
        enabled: root.panelOpen

        PointHandler {
            acceptedButtons: Qt.AllButtons
            grabPermissions: PointerHandler.TakeOverForbidden
            target: null
            onActiveChanged: {
                if (!active || !point) return;
                let pt = point.scenePosition || point.position;
                if (!pt) return;
                let inDock = root.contains(root.mapFromItem(null, pt.x, pt.y));
                let inDrawer = drawer.contains(drawer.mapFromItem(null, pt.x, pt.y));
                if (!inDock && !inDrawer) root.close();
            }
        }
    }

    AttachedSurface {
        id: pickerSurface
        kind: "widgetpicker"
        offset: {
            root.x;
            root.y;
            root.width;
            root.height;
            return root.mapToItem(null, 0, 0);
        }
        rects: [
            { x: 0, y: 0, w: root.width, h: root.height, r: [root.filletRadius, root.filletRadius, root.filletRadius, root.filletRadius] },
            { x: drawer.x, y: drawer.y, w: drawer.width, h: drawer.height, r: [root.filletRadius, root.filletRadius, 0, 0] }
        ]
        filletRadius: drawer.visible ? drawer.fillet : 0
    }

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        radius: ThemeBackend.borderRadius

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onWheel: (wheel) => wheel.accepted = true
        }
    }

    Item {
        id: drawer
        readonly property real fillet: Math.min(root.filletRadius, height)

        x: Math.round((root.width - width) / 2)
        width: root.drawerWidth
        height: root.drawerHeight
        anchors.bottom: parent.top
        visible: height > 0.5
        enabled: root.panelOpen

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onWheel: (wheel) => wheel.accepted = true
        }

        Item {
            anchors.fill: parent
            clip: true

            Item {
                id: drawerContent
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                implicitHeight: tileGrid.implicitHeight + root.panelPadding * 2 - root.dockPadding
                height: implicitHeight
                opacity: root.panelOpen ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutQuad } }

                GridLayout {
                    id: tileGrid
                    anchors.top: parent.top
                    anchors.topMargin: root.panelPadding
                    anchors.horizontalCenter: parent.horizontalCenter
                    columns: root.shownColumns
                    rowSpacing: s(10)
                    columnSpacing: root.tileSpacing

                    Repeater {
                        model: (root.panelOpen || drawer.visible) ? root.shown.items : []

                        Item {
                            id: tile
                            required property var modelData
                            required property int index
                            Layout.row: Math.floor(index / root.shownColumns)
                            Layout.column: index % root.shownColumns
                            Layout.alignment: Qt.AlignTop
                            implicitWidth: root.tileWidth
                            implicitHeight: tileCol.implicitHeight

                            ColumnLayout {
                                id: tileCol
                                anchors.left: parent.left
                                anchors.right: parent.right
                                spacing: s(6)

                                IconButton {
                                    Layout.alignment: Qt.AlignHCenter
                                    size: s(48)
                                    cornerRadius: ThemeBackend.borderRadius
                                    buttonIcon: tile.modelData.icon || ""
                                    iconFontSize: s(22)
                                    accentColor: ThemeBackend.surface0
                                    textColor: ThemeBackend.text
                                    onClicked: root.activate(tile.modelData)
                                }

                                Text {
                                    Layout.fillWidth: true
                                    horizontalAlignment: Text.AlignHCenter
                                    text: tile.modelData.name || ""
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(11)
                                    font.bold: true
                                    color: ThemeBackend.subtext0
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    RowLayout {
        id: dockRow
        anchors.fill: parent
        anchors.margins: root.dockPadding
        spacing: root.groupSpacing

        Item {
            Layout.fillWidth: true
            Layout.preferredWidth: chipRow.implicitWidth
            Layout.minimumWidth: s(48)
            Layout.preferredHeight: root.controlHeight
            Layout.alignment: Qt.AlignVCenter

            Flickable {
                id: chipFlick
                anchors.fill: parent
                contentWidth: chipRow.implicitWidth
                contentHeight: height
                clip: contentWidth > width
                interactive: contentWidth > width
                flickableDirection: Flickable.HorizontalFlick
                boundsBehavior: Flickable.StopAtBounds

                NumberAnimation {
                    id: chipScroll
                    target: chipFlick
                    property: "contentX"
                    duration: 220
                    easing.type: Easing.OutCubic
                }

                WheelHandler {
                    enabled: chipFlick.interactive
                    onWheel: (event) => {
                        chipScroll.stop();
                        let delta = event.angleDelta.x !== 0 ? event.angleDelta.x : event.angleDelta.y;
                        chipFlick.contentX = Math.max(0, Math.min(chipFlick.contentWidth - chipFlick.width, chipFlick.contentX - delta));
                    }
                }

                Row {
                    id: chipRow
                    height: chipFlick.height
                    spacing: s(2)

                    Repeater {
                        id: chipRepeater
                        model: root.sections

                        ClickButton {
                            id: chip
                            required property var modelData
                            required property int index
                            readonly property bool current: root.currentIndex === index

                            implicitHeight: root.controlHeight
                            horizontalPadding: s(12)
                            cornerRadius: ThemeBackend.borderRadius
                            buttonIcon: chip.modelData.icon || ""
                            iconFontSize: s(15)
                            buttonText: chip.modelData.name || ""
                            textFontSize: s(12)
                            accentColor: chip.current ? ThemeBackend.mauve : ThemeBackend.surface0
                            textColor: chip.current ? ThemeBackend.crust : (chip.isHoveredOrHighlighted ? ThemeBackend.text : ThemeBackend.subtext0)
                            bgOpacity: chip.current || chip.isHoveredOrHighlighted ? 1.0 : 0.0
                            onClicked: root.toggleSection(chip.index)
                        }
                    }
                }
            }

            Loader {
                active: chipFlick.interactive
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: Component {
                    IconButton {
                        size: s(24)
                        cornerRadius: ThemeBackend.borderRadius
                        buttonIcon: String.fromCodePoint(0xF0141)
                        iconFontSize: s(14)
                        accentColor: ThemeBackend.surface1
                        textColor: ThemeBackend.text
                        visible: chipFlick.contentX > 1
                        onClicked: root.scrollChipsTo(chipFlick.contentX - chipFlick.width * 0.6)
                    }
                }
            }

            Loader {
                active: chipFlick.interactive
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: Component {
                    IconButton {
                        size: s(24)
                        cornerRadius: ThemeBackend.borderRadius
                        buttonIcon: String.fromCodePoint(0xF0142)
                        iconFontSize: s(14)
                        accentColor: ThemeBackend.surface1
                        textColor: ThemeBackend.text
                        visible: chipFlick.contentX < chipFlick.contentWidth - chipFlick.width - 1
                        onClicked: root.scrollChipsTo(chipFlick.contentX + chipFlick.width * 0.6)
                    }
                }
            }
        }

        RowLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: s(6)

            IconButton {
                size: root.controlHeight
                cornerRadius: ThemeBackend.borderRadius
                buttonIcon: "󰕰"
                iconFontSize: s(16)
                accentColor: root.redactor.gridEnabled ? ThemeBackend.mauve : ThemeBackend.surface0
                textColor: root.redactor.gridEnabled ? ThemeBackend.crust : ThemeBackend.text
                Layout.alignment: Qt.AlignVCenter

                onClicked: {
                    root.redactor.gridEnabled = !root.redactor.gridEnabled;
                    if (root.redactor.gridEnabled) root.redactor.snapAllWidgetsToGrid();
                }
            }

            IconButton {
                size: root.controlHeight
                cornerRadius: ThemeBackend.borderRadius
                buttonIcon: "󰑐"
                iconFontSize: s(16)
                accentColor: ThemeBackend.surface0
                textColor: ThemeBackend.text
                Layout.alignment: Qt.AlignVCenter
                visible: root.redactor.activeWidgetsModel.count > 0
                onClicked: root.redactor.removeAllWidgets()
            }

            ClickButton {
                Layout.alignment: Qt.AlignVCenter
                maxWidth: s(100)
                implicitHeight: root.controlHeight
                horizontalPadding: s(14)
                cornerRadius: ThemeBackend.borderRadius
                buttonText: I18n.t("widgets.redactor.done")
                textFontSize: s(12)
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.crust
                onClicked: root.redactorWindow.exitRedactor()
            }
        }
    }
}
