import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import "../reusables"
import "../singletons/widgetcontrols"
import "../"

PopoutMenuWindow {
    id: desktopMenuWindow

    screen: DesktopMenuController.screen
    WlrLayershell.namespace: "desktopmenu"
    WlrLayershell.layer: WlrLayer.Bottom
    focusable: desktopMenuWindow.isVisible

    menuOpen: DesktopMenuController.isVisible
    anchorX: DesktopMenuController.targetX
    anchorY: DesktopMenuController.targetY
    menuX: clampedX
    menuY: clampedY
    menuWidth: {
        let widest = 0;
        for (const child of contentCol.children) widest = Math.max(widest, child.implicitWidth);
        return Math.max(s(170), Math.min(s(280), widest + menuPadding * 2));
    }
    menuHeight: contentCol.implicitHeight + menuPadding * 2
    closeDuration: 75

    readonly property bool isVisible: DesktopMenuController.isVisible
    readonly property bool isWidgetMode: DesktopMenuController.mode === "widget"
    readonly property real targetX: DesktopMenuController.targetX
    readonly property real targetY: DesktopMenuController.targetY
    readonly property bool isNightLightActive: Gamma.anyEnabled

    onMenuOpenChanged: {
        if (menuOpen) {
            rootContainerItem.forceActiveFocus();
        }
    }

    onClosed: {
        animProgress = 0;
        DesktopMenuController.hide();
    }

    Component.onCompleted: {
        if (menuOpen) {
            Qt.callLater(function() { rootContainerItem.forceActiveFocus(); });
        }
    }

    Connections {
        target: DesktopMenuController
        function onMenuTriggered() {
            rootContainerItem.forceActiveFocus();
            desktopMenuWindow.restartOpenAnim();
        }
    }

    Connections {
        target: desktopMenuWindow.rootContainerItem
        function onActiveFocusChanged() {
            if (!desktopMenuWindow.rootContainerItem.activeFocus && desktopMenuWindow.visible && desktopMenuWindow.isVisible && desktopMenuWindow.animProgress > 0.5) {
                DesktopMenuController.hide();
            }
        }
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: desktopMenuWindow.isVisible
        onActivated: DesktopMenuController.hide()
    }

    readonly property real cornerRadius: (ThemeBackend.borderRadius !== undefined && ThemeBackend.borderRadius !== null)
        ? ThemeBackend.borderRadius
        : s(12)

    readonly property real menuPadding: s(4)
    readonly property real menuRadius: Math.max(0, Math.min(cornerRadius, s(18.5)))
    readonly property real rowRadius: Math.max(s(4), menuRadius - menuPadding)

    property real menuOffset: s(3)

    readonly property var dockInfo: SurfaceRegistry.dockAvoidance(desktopMenuWindow.screen)
    readonly property real dockLeft: (dockInfo.enabled && !dockInfo.autohide && dockInfo.position === "left") ? dockInfo.thickness : 0
    readonly property real dockRight: (dockInfo.enabled && !dockInfo.autohide && dockInfo.position === "right") ? dockInfo.thickness : 0
    readonly property real dockTop: (dockInfo.enabled && !dockInfo.autohide && dockInfo.position === "top") ? dockInfo.thickness : 0
    readonly property real dockBottom: (dockInfo.enabled && !dockInfo.autohide && dockInfo.position === "bottom") ? dockInfo.thickness : 0

    readonly property real clampedX: {
        let w = menuWidth;
        let margin = s(8);
        let maxRight = desktopMenuWindow.width - margin - dockRight;
        let minLeft = margin + dockLeft;
        let off = (targetX + w > maxRight) ? -menuOffset : menuOffset;
        if (targetX + w > maxRight) {
            return Math.max(minLeft, targetX - w + off);
        }
        return Math.max(minLeft, Math.min(maxRight - w, targetX + off));
    }

    readonly property real clampedY: {
        let h = menuHeight;
        let margin = s(8);
        let maxBottom = desktopMenuWindow.height - margin - dockBottom;
        let minTop = margin + dockTop;
        let off = (targetY + h > maxBottom) ? -menuOffset : menuOffset;
        if (targetY + h > maxBottom) {
            return Math.max(minTop, targetY - h + off);
        }
        return Math.max(minTop, Math.min(maxBottom - h, targetY + off));
    }

    Timer {
        id: reloadTimer
        interval: 50
        repeat: false
        onTriggered: ShellRouter.reload()
    }

    function toggleNightLight() {
        if (typeof Sounds.playSfx === "function") {
            Sounds.playSfx("system/quick_click.wav");
        }
        Gamma.toggleAll();
    }

    function shuffleWallpaper() {
        let scr = desktopMenuWindow.screen || DesktopMenuController.screen;
        let scrName = (scr && scr.name) ? scr.name : "all";

        let scrW = desktopMenuWindow.width > 0 ? desktopMenuWindow.width : ((scr && scr.geometry && scr.geometry.width) ? scr.geometry.width : 1920);
        let scrH = desktopMenuWindow.height > 0 ? desktopMenuWindow.height : ((scr && scr.geometry && scr.geometry.height) ? scr.geometry.height : 1080);
        let posX = Math.max(desktopMenuWindow.clampedX, Math.min(desktopMenuWindow.clampedX + desktopMenuWindow.menuWidth, desktopMenuWindow.targetX));
        let posY = Math.max(desktopMenuWindow.clampedY, Math.min(desktopMenuWindow.clampedY + desktopMenuWindow.menuHeight, desktopMenuWindow.targetY));
        let normX = scrW > 0 ? Math.max(0.0, Math.min(1.0, posX / scrW)) : 0.5;
        let normY = scrH > 0 ? Math.max(0.0, Math.min(1.0, posY / scrH)) : 0.5;

        DesktopMenuController.menuOriginX = normX;
        DesktopMenuController.menuOriginY = normY;
        DesktopMenuController.isMenuShuffle = true;

        Wallpaper.shuffle(scrName, "circle:" + normX + ":" + normY);
    }

    function lockScreen() {
        DesktopMenuController.hide();
        let dir = Caching.serpantinumDir ? Caching.serpantinumDir : "";
        let scriptPath = dir ? (dir + "/scripts/lock.sh") : "lock.sh";
        Quickshell.execDetached(["bash", scriptPath]);
    }

    function openRedactor(selectedWidgetId) {
        DesktopMenuController.hide();
        let targetId = selectedWidgetId !== undefined ? String(selectedWidgetId) : "";
        let mon = (desktopMenuWindow.screen && desktopMenuWindow.screen.name) ? desktopMenuWindow.screen.name : ((DesktopMenuController.screen && DesktopMenuController.screen.name) ? DesktopMenuController.screen.name : "");
        WidgetSync.openRedactor(mon, targetId);
    }

    function openGuide(tab) {
        DesktopMenuController.hide();
        let targetTab = tab !== undefined ? String(tab).trim() : "";
        ShellRouter.toggle("settings", targetTab, desktopMenuWindow.screen);
    }

    function removeWidget() {
        let wId = DesktopMenuController.targetWidgetId;
        if (wId) {
            let mon = (desktopMenuWindow.screen && desktopMenuWindow.screen.name) ? desktopMenuWindow.screen.name : ((DesktopMenuController.screen && DesktopMenuController.screen.name) ? DesktopMenuController.screen.name : "");
            WidgetSync.removeWidget(mon, wId);
        }
        DesktopMenuController.hide();
    }

    function runAddition(addition) {
        DesktopMenuController.hide();
        PluginManager.runAddition(addition, {
            "monitor": desktopMenuWindow.screen ? desktopMenuWindow.screen.name : "",
            "x": Math.round(desktopMenuWindow.targetX),
            "y": Math.round(desktopMenuWindow.targetY)
        });
    }

    readonly property var widgetEntries: [
        { icon: "󰏫", text: I18n.t("guide.dock.apps.enter_edit", "Edit"), run: () => openRedactor(DesktopMenuController.targetWidgetId) },
        { icon: "󰆴", text: I18n.t("guide.plugins.remove", "Remove"), tone: "danger", run: () => removeWidget() },
        { separator: true },
        { icon: "󰕰", text: I18n.t("guide.display.widgets.open", "Open redactor"), run: () => openRedactor("") },
        { separator: true },
        { icon: "󰒓", text: I18n.t("widgets.guide.name", "Settings"), run: () => openGuide("display_widgets") }
    ]

    readonly property var desktopEntries: [
        { icon: "󰒝", text: I18n.t("guide.bar.menu.items.shuffle", "Shuffle wallpaper"), run: () => { shuffleWallpaper(); DesktopMenuController.hide(); } },
        { icon: "󰖔", text: I18n.t("guide.bar.menu.items.night_light", "Night light"), tone: "nightLight", run: () => toggleNightLight() },
        { icon: "󰑐", text: I18n.t("guide.plugins.reload", "Reload"), run: () => { DesktopMenuController.hide(); reloadTimer.restart(); } },
        { icon: "", text: I18n.t("widgets.user.lock", "Lock"), run: () => lockScreen() },
        { separator: true },
        { icon: "󰸉", text: I18n.t("guide.theme.wallpaper.select_wallpaper", "Select wallpaper"), run: () => { DesktopMenuController.hide(); ShellRouter.toggle("wallpaper", "", desktopMenuWindow.screen); } },
        { icon: "󰕰", text: I18n.t("guide.display.widgets.open", "Widget redactor"), run: () => openRedactor("") },
        { icon: "󰏘", text: I18n.t("guide.tabs.theme", "Theme"), run: () => openGuide("theme") },
        ...PluginManager.additionsFor("desktop.menu").slice(0, 6).map(addition => ({ icon: addition.icon, text: addition.name, run: () => runAddition(addition) })),
        { separator: true },
        { icon: "󰒓", text: I18n.t("widgets.guide.name", "Settings"), run: () => openGuide("") }
    ]

    AttachedSurface {
        rects: [
            { x: 0, y: 0, w: desktopMenuWindow.menuWidth, h: desktopMenuWindow.menuHeight, r: [desktopMenuWindow.menuRadius, desktopMenuWindow.menuRadius, desktopMenuWindow.menuRadius, desktopMenuWindow.menuRadius] }
        ]
    }

    Column {
        id: contentCol
        x: desktopMenuWindow.menuPadding
        y: desktopMenuWindow.menuPadding
        width: parent.width - desktopMenuWindow.menuPadding * 2

        Repeater {
            model: desktopMenuWindow.isWidgetMode ? desktopMenuWindow.widgetEntries : desktopMenuWindow.desktopEntries

            Item {
                id: entry

                required property var modelData
                readonly property bool isSeparator: modelData.separator === true
                readonly property color entryColor: {
                    if (modelData.tone === "danger") return ThemeBackend.red;
                    if (modelData.tone === "nightLight" && desktopMenuWindow.isNightLightActive) return ThemeBackend.peach;
                    return ThemeBackend.text;
                }

                width: parent ? parent.width : 0
                height: isSeparator ? desktopMenuWindow.s(9) : desktopMenuWindow.s(28)
                implicitWidth: isSeparator ? 0 : Math.ceil(entryRow.implicitWidth) + desktopMenuWindow.s(20)

                Rectangle {
                    visible: entry.isSeparator
                    anchors.centerIn: parent
                    width: parent.width - desktopMenuWindow.s(16)
                    height: 1
                    color: ThemeBackend.surface1
                }

                Rectangle {
                    anchors.fill: parent
                    radius: desktopMenuWindow.rowRadius
                    color: entryGlass.active ? "transparent" : ThemeBackend.surface0
                    opacity: entryMouse.containsMouse ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: 120 } }

                    GlassFill {
                        id: entryGlass
                        anchors.fill: parent
                        radius: parent.radius
                        allowed: parent.opacity > 0.005
                        tintColor: ThemeBackend.surface0
                        tintAmount: 0.3
                        press: entryMouse.pressed ? 0.8 : 0.2
                    }
                }

                RowLayout {
                    id: entryRow
                    visible: !entry.isSeparator
                    anchors.fill: parent
                    anchors.leftMargin: desktopMenuWindow.s(10)
                    anchors.rightMargin: desktopMenuWindow.s(10)
                    layoutDirection: I18n.layoutDirection
                    spacing: desktopMenuWindow.s(10)

                    Text {
                        Layout.preferredWidth: desktopMenuWindow.s(16)
                        text: entry.modelData.icon || ""
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: desktopMenuWindow.s(14)
                        color: entry.entryColor
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Text {
                        Layout.fillWidth: true
                        text: entry.modelData.text || ""
                        textFormat: Text.PlainText
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: desktopMenuWindow.s(12)
                        color: entry.entryColor
                        horizontalAlignment: I18n.textAlignment
                        elide: Text.ElideRight
                    }
                }

                MouseArea {
                    id: entryMouse
                    anchors.fill: parent
                    enabled: !entry.isSeparator
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Sounds.playSfx("reusables/clickbutton/click.wav");
                        entry.modelData.run();
                    }
                }
            }
        }
    }
}
