import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "../../"
import "../../reusables"
import "../../reusables/canvas"
import "../../widgets"
import "../../widgets/redactor"

Scope {
    id: root

    property bool isActive: false
    property string targetMonitorName: ""
    readonly property int storeRevision: LockLayoutStore.revision

    function open(mon) {
        root.targetMonitorName = (mon && typeof mon === "string") ? mon.trim() : "";
        root.isActive = true;
        if (windowLoader.item) windowLoader.item.enter();
    }

    function close() {
        if (windowLoader.item) windowLoader.item.leave();
        else root.finish();
    }

    function finish() {
        LockLayoutStore.flush();
        root.isActive = false;
        root.targetMonitorName = "";
    }

    function toggle(mon) {
        if (root.isActive) {
            root.close();
        } else {
            root.open(mon);
        }
    }

    Connections {
        target: LockLayoutStore
        function onRedactorOpenRequested(monitor) {
            root.open(monitor);
        }
    }

    IpcHandler {
        target: "lock-redactor"

        function open(mon: string): void {
            root.open(mon);
        }

        function toggle(): void {
            root.toggle("");
        }

        function close(): void {
            root.close();
        }
    }

    Loader {
        id: windowLoader
        active: root.isActive
        onLoaded: item.enter()

        sourceComponent: Component {
            PanelWindow {
                id: win
                color: "transparent"

                readonly property string monitorName: root.targetMonitorName !== "" ? root.targetMonitorName : (Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "")
                readonly property var targetScreen: Compositor.screenByName(win.monitorName) || (Quickshell.screens.length > 0 ? Quickshell.screens[0] : null)
                readonly property string safeMonitorName: (win.monitorName || "default").replace(/[^a-zA-Z0-9_-]/g, "_")
                readonly property var lockSettings: Config.getSetting("lockscreen", {})
                readonly property string customBackgroundPath: lockSettings.customBackground ? String(lockSettings.customBackground) : ""
                readonly property bool customBackgroundActive: lockSettings.backgroundMode === "custom" && customBackgroundPath !== ""
                readonly property string desktopWallpaperPath: {
                    Wallpaper.screenWallpaperPaths;
                    return Wallpaper.getWallpaperPath(win.monitorName);
                }
                readonly property string backgroundPath: customBackgroundActive ? customBackgroundPath : desktopWallpaperPath
                readonly property bool backgroundIsVideo: {
                    let lp = win.backgroundPath.toLowerCase();
                    return lp.endsWith(".mp4") || lp.endsWith(".mkv") || lp.endsWith(".mov") || lp.endsWith(".webm");
                }
                readonly property string videoPath: win.backgroundIsVideo ? win.backgroundPath : ""
                readonly property string wallpaperStill: win.customBackgroundActive
                    ? (win.backgroundIsVideo ? "" : win.customBackgroundPath)
                    : Caching.getCacheDir("wallpaper") + "/current_wallpaper_" + win.monitorName + ".png"
                readonly property string wallpaperSource: Caching.fileUrl(win.wallpaperStill)

                screen: win.targetScreen

                WlrLayershell.namespace: "qs-lock-redactor-" + win.safeMonitorName
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

                exclusionMode: ExclusionMode.Ignore
                focusable: true

                anchors.top: true
                anchors.left: true
                anchors.right: true
                anchors.bottom: true

                readonly property real screenW: win.targetScreen ? win.targetScreen.width : 1920
                readonly property real screenH: win.targetScreen ? win.targetScreen.height : 1080

                property bool closing: false
                readonly property bool textInputFocused: {
                    let item = win.activeFocusItem;
                    return !!(item && item.cursorVisible !== undefined && item.readOnly !== true);
                }
                property int page: 0
                property real pageProgress: win.page
                property bool gridScreen: false
                property bool gridPanel: true

                Component.onCompleted: {
                    LockLayoutStore.setReference(win.screenW, win.screenH);
                    LockLayoutStore.beginHistory();
                }

                Component.onDestruction: LockLayoutStore.endHistory()

                readonly property Item activeScene: win.page === 0 ? screenScene : panelStage.scene
                readonly property bool gridOn: win.page === 0 ? win.gridScreen : win.gridPanel
                readonly property var selProxy: win.activeScene.selectedProxy
                readonly property bool panelMode: win.page === 1 && win.selProxy === null && panelStage.panelSelected
                readonly property bool canNudge: win.selProxy !== null && !imagePickerHost.isOpen
                readonly property Item chromeTarget: win.selProxy ? win.selProxy : (win.panelMode ? panelStage.selectionItem : null)
                property Item shownTarget: null
                property Item shownProxy: null

                onChromeTargetChanged: {
                    if (!win.chromeTarget) return;
                    win.shownTarget = win.chromeTarget;
                    win.shownProxy = win.selProxy;
                }

                Behavior on pageProgress { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                function enter() {
                    if (!clockFrame.ready || (ui.zoom === 1 && !win.closing)) return;
                    win.closing = false;
                    closeAnim.stop();
                    openAnim.start();
                }

                function leave() {
                    if (win.closing) return;
                    win.closing = true;
                    LockLayoutStore.flush();
                    openAnim.stop();
                    if (ui.openProgress === 0) root.finish();
                    else closeAnim.start();
                }

                SequentialAnimation {
                    id: openAnim
                    NumberAnimation { target: ui; property: "openProgress"; to: 1; duration: 120; easing.type: Easing.OutQuad }
                    NumberAnimation { target: ui; property: "zoom"; to: 1; duration: 380; easing.type: Easing.OutCubic }
                }

                SequentialAnimation {
                    id: closeAnim
                    NumberAnimation { target: ui; property: "zoom"; to: 0; duration: 280; easing.type: Easing.InOutCubic }
                    NumberAnimation { target: ui; property: "openProgress"; to: 0; duration: 100; easing.type: Easing.InQuad }
                    ScriptAction { script: root.finish() }
                }

                function deselect() {
                    win.activeScene.selectedId = "";
                    panelStage.panelSelected = false;
                }

                function go(delta) {
                    if (win.closing) return;
                    win.page = Math.max(0, Math.min(1, win.page + delta));
                }

                function toggleGrid() {
                    if (win.page === 0) {
                        win.gridScreen = !win.gridScreen;
                        if (win.gridScreen) screenScene.snapAllToGrid();
                    } else {
                        win.gridPanel = !win.gridPanel;
                        if (win.gridPanel) panelStage.scene.snapAllToGrid();
                    }
                }

                function addItem(type, imagePath) {
                    let scene = win.activeScene;
                    if (!LockElementRegistry.allowedIn(type, scene.scope)) return;
                    let def = LockElementRegistry.defaultSize(type);
                    let w = def.w > 0 ? Math.min(def.w, scene.width) : 0;
                    let h = def.h > 0 ? Math.min(def.h, scene.height) : 0;
                    let x = w > 0 ? Math.max(0, (scene.width - w) / 2) : scene.width / 2;
                    let y = h > 0 ? Math.max(0, (scene.height - h) / 2) : scene.height / 2;
                    if (w > 0 && win.gridOn) {
                        x = Math.round(x / scene.gridStep) * scene.gridStep;
                        y = Math.round(y / scene.gridStep) * scene.gridStep;
                    }
                    let entry = LockLayoutStore.makeEntry(type, LockElementRegistry.defaultVariant(type), x, y, w, h);
                    entry.iimage = imagePath || "";
                    if (LockElementRegistry.isPlugin(type)) entry.iwidget = win.desktopWidget(type);
                    scene.selectedId = LockLayoutStore.addItem(scene.scope, entry);
                }

                function desktopWidget(type) {
                    let placed = Object.values(WidgetSync.placed).reduce((all, list) => all.concat(list), []);
                    let shown = LockLayoutStore.modelToJson(LockLayoutStore.screenItems).concat(LockLayoutStore.modelToJson(LockLayoutStore.panelItems));
                    let match = placed.find(w => w.type === LockElementRegistry.widgetKey(type) && !shown.some(e => e.iwidget === w.id));
                    return match ? match.id : "";
                }

                function openImagePicker(itemType, itemId, currentPath, rounded) {
                    imagePickerHost.open(itemType, itemId, currentPath, rounded);
                }

                function addWidget(typeKey) {
                    let t = WidgetRegistry.types[typeKey];
                    if (!t) return;
                    let fullType = "widget:" + typeKey;
                    if (WidgetRegistry.pickerFor(typeKey) || t.requiresFilePicker) win.openImagePicker(fullType, "", "", false);
                    else win.addItem(fullType, "");
                }

                Shortcut {
                    sequence: "Escape"
                    enabled: !imagePickerHost.isOpen
                    onActivated: root.close()
                }

                Shortcut {
                    sequence: "Left"
                    enabled: !imagePickerHost.isOpen
                    onActivated: {
                        if (win.canNudge) win.activeScene.nudgeSelected(-1, 0, false);
                        else win.go(-1);
                    }
                }

                Shortcut {
                    sequence: "Right"
                    enabled: !imagePickerHost.isOpen
                    onActivated: {
                        if (win.canNudge) win.activeScene.nudgeSelected(1, 0, false);
                        else win.go(1);
                    }
                }

                Shortcut {
                    sequence: "Up"
                    enabled: !imagePickerHost.isOpen
                    onActivated: {
                        if (win.canNudge) win.activeScene.nudgeSelected(0, -1, false);
                        else win.go(-1);
                    }
                }

                Shortcut {
                    sequence: "Down"
                    enabled: !imagePickerHost.isOpen
                    onActivated: {
                        if (win.canNudge) win.activeScene.nudgeSelected(0, 1, false);
                        else win.go(1);
                    }
                }

                Shortcut {
                    sequence: "Shift+Left"
                    enabled: win.canNudge
                    onActivated: win.activeScene.nudgeSelected(-1, 0, true)
                }

                Shortcut {
                    sequence: "Shift+Right"
                    enabled: win.canNudge
                    onActivated: win.activeScene.nudgeSelected(1, 0, true)
                }

                Shortcut {
                    sequence: "Shift+Up"
                    enabled: win.canNudge
                    onActivated: win.activeScene.nudgeSelected(0, -1, true)
                }

                Shortcut {
                    sequence: "Shift+Down"
                    enabled: win.canNudge
                    onActivated: win.activeScene.nudgeSelected(0, 1, true)
                }

                Shortcut {
                    sequence: "Ctrl+Z"
                    onActivated: LockLayoutStore.undo()
                }

                Shortcut {
                    sequences: ["Ctrl+Shift+Z", "Ctrl+Y"]
                    onActivated: LockLayoutStore.redo()
                }

                Shortcut {
                    sequence: "Delete"
                    onActivated: win.activeScene.removeSelected()
                }

                Item {
                    id: ui
                    anchors.fill: parent

                    enabled: !win.closing

                    property real openProgress: 0
                    property real zoom: 0
                    readonly property real sidebarSpace: sidebar.width + Scaler.s(24)
                    readonly property real frameGap: Scaler.s(24)
                    readonly property real fitK: Math.max(0.05, Math.min((ui.width - ui.sidebarSpace - Scaler.s(64)) / win.screenW, (ui.height - Scaler.s(64)) / win.screenH))
                    readonly property real k: 1 - (1 - ui.fitK) * ui.zoom
                    readonly property real frameX: (ui.width - ui.sidebarSpace - win.screenW * ui.fitK) / 2 * ui.zoom
                    readonly property real frameY: (ui.height - win.screenH * ui.fitK) / 2 * ui.zoom

                    readonly property var chromeBounds: {
                        let target = win.shownTarget;
                        if (!target) return { x: 0, y: 0, w: 0, h: 0 };
                        win.page;
                        win.pageProgress;
                        ui.width;
                        ui.height;
                        ui.k;
                        clockFrame.x;
                        clockFrame.y;
                        clockFrame.scale;
                        panelFrame.x;
                        panelFrame.y;
                        panelFrame.scale;
                        LockLayoutStore.panelX;
                        LockLayoutStore.panelY;
                        LockLayoutStore.panelW;
                        LockLayoutStore.panelH;
                        target.x;
                        target.y;
                        target.width;
                        target.height;
                        let tl = ui.mapFromItem(target, 0, 0);
                        let br = ui.mapFromItem(target, target.width, target.height);
                        return { x: tl.x, y: tl.y, w: br.x - tl.x, h: br.y - tl.y };
                    }

                    function s(val) {
                        return Scaler.s(val);
                    }

                    Item {
                        id: canvas
                        anchors.fill: parent
                        opacity: Math.max(0.001, ui.openProgress)
                        layer.enabled: ui.openProgress < 1

                        Image {
                            id: backdropImage
                            visible: ui.zoom > 0
                            anchors.fill: parent
                            source: win.wallpaperSource
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize: Qt.size(ui.width / 2, ui.height / 2)
                        }

                        Rectangle {
                            anchors.fill: parent
                            visible: ui.zoom > 0
                            color: Qt.rgba(ThemeBackend.crust.r, ThemeBackend.crust.g, ThemeBackend.crust.b, backdropImage.status === Image.Ready ? 0.78 : 1)
                        }

                        MouseArea {
                            anchors.fill: parent
                            onClicked: win.deselect()
                        }

                        Item {
                            id: framesMask
                            anchors.fill: parent
                            visible: false
                            layer.enabled: true

                            Repeater {
                                model: [clockFrame, panelFrame]

                                Rectangle {
                                    required property Item modelData
                                    x: modelData.x
                                    y: modelData.y
                                    width: modelData.width
                                    height: modelData.height
                                    scale: modelData.scale
                                    radius: ThemeBackend.borderRadius * ui.zoom
                                }
                            }
                        }

                        Item {
                            anchors.fill: parent
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                autoPaddingEnabled: false
                                maskEnabled: true
                                maskSource: framesMask
                                maskThresholdMin: 0.5
                                maskSpreadAtMin: 1.0
                            }

                            LockStageFrame {
                                id: clockFrame
                                readonly property real distance: Math.abs(0 - win.pageProgress)
                                screenW: win.screenW
                                screenH: win.screenH
                                k: ui.k
                                current: win.page === 0
                                wallpaper: win.wallpaperSource
                                videoPath: win.videoPath
                                x: ui.frameX
                                y: ui.frameY + (0 - win.pageProgress) * (height + ui.frameGap)
                                opacity: Math.max(0.3, 1 - distance * 0.7)
                                scale: 1 - 0.05 * Math.min(1, distance)
                                onReadyChanged: if (ready && !win.closing) win.enter()
                                onActivated: win.page = 0

                                LockScene {
                                    id: screenScene
                                    width: win.screenW
                                    height: win.screenH
                                    scope: "screen"
                                    k: ui.k
                                    active: win.page === 0
                                    gridEnabled: win.gridScreen
                                    onImagePickRequested: (itemType, itemId, currentPath, rounded) => win.openImagePicker(itemType, itemId, currentPath, rounded)
                                }
                            }

                            LockStageFrame {
                                id: panelFrame
                                readonly property real distance: Math.abs(1 - win.pageProgress)
                                screenW: win.screenW
                                screenH: win.screenH
                                k: ui.k
                                current: win.page === 1
                                wallpaper: win.wallpaperSource
                                videoPath: win.videoPath
                                x: ui.frameX
                                y: ui.frameY + (1 - win.pageProgress) * (height + ui.frameGap)
                                opacity: Math.max(0.3, 1 - distance * 0.7)
                                scale: 1 - 0.05 * Math.min(1, distance)
                                onActivated: win.page = 1

                                LockPanelStage {
                                    id: panelStage
                                    width: win.screenW
                                    height: win.screenH
                                    k: ui.k
                                    active: win.page === 1
                                    gridEnabled: win.gridPanel
                                    Component.onCompleted: scene.imagePickRequested.connect((itemType, itemId, currentPath, rounded) => win.openImagePicker(itemType, itemId, currentPath, rounded))
                                }
                            }
                        }
                    }

                    WallpaperBlur {
                        id: chromeBackdrop
                        standalone: true
                        surfaceEnabled: ThemeBackend.liquidGlass && chrome.visible
                        opacity: 0
                        x: chrome.x
                        y: chrome.y
                        width: chrome.width
                        height: chrome.height
                        radius: 0
                    }

                    EditorChrome {
                        id: chrome
                        glassBackdropItem: chromeBackdrop
                        z: 100
                        active: win.chromeTarget !== null && ui.zoom === 1 && !win.closing
                        dragging: win.activeScene.dragging
                        relativeToTarget: false
                        targetX: ui.chromeBounds.x
                        targetY: ui.chromeBounds.y
                        targetWidth: ui.chromeBounds.w
                        targetHeight: ui.chromeBounds.h
                        boundsWidth: ui.width - ui.sidebarSpace
                        boundsHeight: ui.height
                        selectionGap: 0
                        margin: Scaler.s(14)
                        allowSidePlacement: false

                        readonly property bool hasProxy: win.shownProxy !== null
                        readonly property string pType: chrome.hasProxy ? win.shownProxy.pType : ""
                        readonly property string pVariant: chrome.hasProxy ? win.shownProxy.pVariant : ""

                        itemWidth: chrome.hasProxy ? win.shownProxy.gW : LockLayoutStore.panelW
                        itemHeight: chrome.hasProxy ? win.shownProxy.gH : LockLayoutStore.panelH
                        defaultWidth: chrome.hasProxy ? win.shownProxy.getDefaultSize().w : LockLayoutStore.defaultPanelW
                        itemOpacity: chrome.hasProxy ? win.shownProxy.pOpacity : LockLayoutStore.panelOpacity
                        showScale: chrome.hasProxy
                        showRotate: chrome.hasProxy
                        showReset: chrome.hasProxy
                        showDelete: chrome.hasProxy && win.shownProxy.deletable
                        showDuplicate: chrome.hasProxy && win.shownProxy.deletable
                        showBottomRow: win.shownTarget !== null

                        topSettings: chrome.hasProxy ? LockElementRegistry.additionalSettings(chrome.pType, "top", chrome.pVariant) : []
                        bottomSettings: chrome.hasProxy ? LockElementRegistry.additionalSettings(chrome.pType, "bottom", chrome.pVariant) : []
                        variants: chrome.hasProxy ? LockElementRegistry.variantList(chrome.pType) : []
                        currentVariant: chrome.pVariant
                        targetItem: chrome.hasProxy ? win.shownProxy.faceItem : null
                        targetData: chrome.hasProxy ? win.shownProxy.pProps : null
                        typeData: (chrome.hasProxy && LockElementRegistry.isWidget(chrome.pType)) ? WidgetRegistry.types[LockElementRegistry.widgetKey(chrome.pType)] : null
                        hostOwner: win.activeScene
                        settingsRevision: LockLayoutStore.revision

                        onRotateClicked: if (win.selProxy) win.selProxy.rotateItem()
                        onResetClicked: if (win.selProxy) win.selProxy.resetItemSize()
                        onDeleteClicked: win.activeScene.removeSelected()
                        onDuplicateClicked: win.activeScene.duplicateSelected()
                        onVariantSelected: (variantId) => { if (win.selProxy) win.selProxy.applyVariant(variantId); }
                        onOpacityMoved: (op) => {
                            if (win.selProxy) win.selProxy.setOpacity(op);
                            else LockLayoutStore.setPanelOpacity(op);
                        }
                        onOpacityFinished: { if (win.selProxy) win.selProxy.finalizeSync(); }
                        onSettingPropertyEdited: (propName, val) => {
                            if (win.selProxy) win.activeScene.setWidgetProperty(propName, val, win.selProxy.pId);
                        }
                        onSettingActionTriggered: (actionName) => {
                            if (win.selProxy) win.activeScene.handleAdditionalAction(actionName, win.selProxy);
                        }
                    }

                    RedactorSidebar {
                        id: sidebar
                        x: ui.width - ui.sidebarSpace * ui.zoom
                        y: Scaler.s(24)
                        width: Math.min(Scaler.s(326), ui.width * 0.36)
                        height: ui.height - Scaler.s(48)
                        visible: ui.zoom > 0
                        sections: [{
                            id: "lockscreen",
                            name: I18n.t("lock.redactor.category.lockscreen", "Lock screen"),
                            icon: String.fromCodePoint(0xF033E),
                            items: LockElementRegistry.lockTypeList()
                        }].concat(WidgetRegistry.sections)
                        scope: win.activeScene.scope
                        hostScreen: win.targetScreen
                        wallpaper: win.wallpaperStill
                        zoom: ui.zoom
                        gridEnabled: win.gridOn
                        keysEnabled: !imagePickerHost.isOpen && !win.textInputFocused
                        clearIcon: "󰑐"
                        clearHoverColor: ThemeBackend.text
                        headerContent: Component {
                            Switch {
                                id: pageSwitch
                                implicitHeight: Scaler.s(26)
                                cornerRadius: Math.min(ThemeBackend.borderRadius, implicitHeight / 2)
                                smallRadius: cornerRadius
                                fontPixelSize: Scaler.s(11)
                                horizontalPadding: Scaler.s(8)
                                options: [I18n.t("lock.redactor.page.screen", "Screen"), I18n.t("lock.redactor.page.panel", "Panel")]
                                accentColor: ThemeBackend.mauve
                                baseColor: ThemeBackend.surface0
                                onToggled: (index) => win.page = index

                                Binding {
                                    target: pageSwitch
                                    property: "currentIndex"
                                    value: win.page
                                }
                            }
                        }
                        onClearClicked: {
                            win.activeScene.selectedId = "";
                            LockLayoutStore.resetScope(win.activeScene.scope);
                        }
                        onGridClicked: win.toggleGrid()
                        onDoneClicked: root.close()
                        onPicked: (entry) => {
                            if (entry.scopes) win.addItem(entry.id, "");
                            else win.addWidget(entry.id);
                        }
                    }

                    RedactorImagePickerHost {
                        id: imagePickerHost
                        rootObj: ui
                        onImagePicked: (targetType, targetId, filePath, fileName) => {
                            if (targetId !== "") {
                                LockLayoutStore.setItemProperty(targetId, "iimage", filePath);
                            } else if (filePath !== "" && targetType !== "") {
                                win.addItem(targetType, filePath);
                            }
                        }
                    }
                }
            }
        }
    }
}
