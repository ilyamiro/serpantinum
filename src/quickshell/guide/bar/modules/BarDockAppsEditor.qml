import QtQuick
import QtQuick.Layouts
import "../../../"
import "../../../reusables"

Rectangle {
    id: editor
    required property var tab
    readonly property var rootObj: tab.rootObj

    property var apps: tab.dockApps.slice()
    property int dragIndex: -1
    property int dropIndex: -1

    readonly property bool showButtonBox: tab.distinctPills && !tab.dockIconsOnly
    readonly property real maxBtnSize: rootObj.s(40)
    readonly property real itemSpacing: rootObj.s(10)
    readonly property real edgePadding: rootObj.s(10)
    readonly property real btnSize: {
        let n = Math.max(1, apps.length);
        let avail = width - edgePadding * 2 - (n - 1) * itemSpacing;
        return Math.max(rootObj.s(20), Math.min(maxBtnSize, Math.floor(avail / n)));
    }
    readonly property real stripWidth: apps.length * btnSize + Math.max(0, apps.length - 1) * itemSpacing

    function slotX(i) {
        return Math.round((width - stripWidth) / 2) + i * (btnSize + itemSpacing);
    }

    function calculateDropIndex(mx) {
        if (apps.length <= 1) return 0;
        let step = btnSize + itemSpacing;
        let idx = Math.floor((mx - slotX(0) + itemSpacing / 2) / step);
        return Math.max(0, Math.min(apps.length - 1, idx));
    }

    Connections {
        target: editor.tab
        function onDockAppsChanged() {
            if (editor.dragIndex < 0) editor.apps = editor.tab.dockApps.slice();
        }
    }

    Layout.fillWidth: true
    implicitHeight: maxBtnSize + rootObj.s(28)
    radius: ThemeBackend.borderRadius
    color: Qt.alpha(ThemeBackend.base, 0.45)

    Text {
        anchors.centerIn: parent
        visible: editor.apps.length === 0
        text: I18n.t("guide.bar.dock.apps.empty", "No applications configured for the bar dock")
        font.family: ThemeBackend.fontFamily
        font.pixelSize: rootObj.s(12)
        color: ThemeBackend.subtext0
    }

    Repeater {
        model: editor.apps
        delegate: Item {
            id: tile
            required property var modelData
            required property int index

            readonly property bool isBeingDragged: dragMa.drag.active
            readonly property bool isDropTarget: editor.dropIndex === index && editor.dragIndex !== index
            readonly property int cornerRadius: Math.round(width * 0.28)

            width: editor.btnSize
            height: editor.btnSize
            y: Math.round((editor.height - height) / 2)
            x: editor.slotX(index)
            z: (isBeingDragged || editor.dragIndex === index) ? 99999 : 0

            Rectangle {
                anchors.fill: parent
                visible: tile.isBeingDragged
                radius: tile.cornerRadius
                color: Qt.alpha(ThemeBackend.mauve, 0.18)
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: -rootObj.s(3)
                radius: tile.cornerRadius + rootObj.s(3)
                color: Qt.alpha(ThemeBackend.mauve, 0.35)
                visible: opacity > 0
                opacity: tile.isDropTarget ? 1.0 : 0.0
                Behavior on opacity { NumberAnimation { duration: 150 } }
            }

            Item {
                id: floatWrapper
                anchors.fill: !tile.isBeingDragged ? parent : undefined
                width: tile.width
                height: tile.height
                z: tile.isBeingDragged ? 999999 : 1

                states: [
                    State {
                        when: tile.isBeingDragged
                        ParentChange { target: floatWrapper; parent: dragOverlay }
                        PropertyChanges {
                            target: floatWrapper
                            width: tile.width
                            height: tile.height
                            scale: 1.15
                            opacity: 0.92
                            z: 999999
                        }
                    }
                ]

                Rectangle {
                    id: btnShape
                    anchors.fill: parent
                    radius: tile.cornerRadius
                    clip: true
                    color: (!editor.showButtonBox || btnGlass.active)
                        ? "transparent"
                        : (dragMa.pressed ? Qt.darker(ThemeBackend.surface0, 1.12) : (dragMa.containsMouse ? Qt.lighter(ThemeBackend.surface0, 1.12) : ThemeBackend.surface0))

                    Behavior on color { ColorAnimation { duration: 150 } }

                    GlassFill {
                        id: btnGlass
                        allowed: editor.showButtonBox
                        anchors.fill: parent
                        radius: parent.radius
                        tintColor: ThemeBackend.surface0
                        tintAmount: 0.3
                        press: dragMa.pressed ? 1.0 : (dragMa.containsMouse ? 0.3 : 0.0)
                        Behavior on press { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                    }

                    Image {
                        id: appIcon
                        anchors.fill: parent
                        anchors.margins: !editor.showButtonBox ? Math.max(1, Math.round(tile.width * 0.06)) : Math.max(2, Math.round(tile.width * 0.14))
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                        smooth: true
                        mipmap: true
                        sourceSize: {
                            let sz = Math.max(1, Math.ceil(editor.maxBtnSize * 1.5 * (Screen.devicePixelRatio || 1)));
                            return Qt.size(sz, sz);
                        }
                        property bool failedLoad: false

                        visible: source !== "" && status === Image.Ready && !failedLoad && !AppMatcher.iconMissing(source)
                        source: AppMatcher.iconSource(tile.modelData.icon || "")

                        onSourceChanged: failedLoad = false
                        onStatusChanged: {
                            if (status === Image.Error) failedLoad = true;
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !appIcon.visible && appIcon.status !== Image.Loading
                        text: tile.modelData.name ? tile.modelData.name.charAt(0).toUpperCase() : "?"
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: Math.max(10, Math.round(tile.width * 0.42))
                        font.weight: Font.Bold
                        color: ThemeBackend.text
                    }
                }

                MouseArea {
                    id: dragMa
                    anchors.fill: parent
                    anchors.margins: -Math.round(editor.itemSpacing / 2)
                    hoverEnabled: true
                    cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    drag.target: floatWrapper
                    drag.axis: Drag.XAndYAxis
                    drag.threshold: 5

                    onPressed: {
                        editor.dragIndex = tile.index;
                        editor.dropIndex = tile.index;
                        if (typeof Sounds !== "undefined") Sounds.playSfx("guide/barconfig/out.wav");
                    }

                    onPositionChanged: function(mouse) {
                        if (!drag.active) return;
                        let pt = mapToItem(editor, mouse.x, mouse.y);
                        editor.dropIndex = editor.calculateDropIndex(pt.x);
                    }

                    onReleased: {
                        let from = editor.dragIndex;
                        let to = editor.dropIndex;
                        let wasDragging = drag.active;
                        let outside = false;
                        if (wasDragging) {
                            let pt = dragMa.mapToItem(editor, dragMa.mouseX, dragMa.mouseY);
                            let margin = rootObj.s(16);
                            outside = pt.x < -margin || pt.x > editor.width + margin || pt.y < -margin || pt.y > editor.height + margin;
                        }
                        editor.dragIndex = -1;
                        editor.dropIndex = -1;
                        floatWrapper.x = 0;
                        floatWrapper.y = 0;
                        if (typeof Sounds !== "undefined") Sounds.playSfx("guide/barconfig/in.wav");
                        if (!wasDragging) return;
                        let ed = editor;
                        let tab = ed.tab;
                        if (outside) {
                            tab.removeBarDockAppAt(from);
                        } else if (from >= 0 && to >= 0 && from !== to) {
                            let list = ed.apps.slice();
                            let moved = list.splice(from, 1)[0];
                            list.splice(to, 0, moved);
                            tab.moveBarDockApp(from, to);
                            ed.apps = list;
                        }
                    }

                    onCanceled: {
                        editor.dragIndex = -1;
                        editor.dropIndex = -1;
                        floatWrapper.x = 0;
                        floatWrapper.y = 0;
                    }
                }
            }
        }
    }

    Item {
        id: dragOverlay
        anchors.fill: parent
        z: 100000
    }
}
