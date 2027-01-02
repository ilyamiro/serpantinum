import QtQuick
import Quickshell
import Quickshell.Wayland
import "../"
import "../WindowRegistry.js" as Registry

FloatingWindow {
    id: win

    readonly property var toplevel: ToplevelManager.toplevels.values.find(t => t.title === win.title) || null
    readonly property var surface: Registry.getSurface("guide")
    readonly property real targetWidth: Math.min(Scaler.s(surface.w), screen ? (SurfaceRegistry.barPosition === "left" || SurfaceRegistry.barPosition === "right" ? screen.width - SurfaceRegistry.barThickness : screen.width) : Infinity)
    readonly property real targetHeight: Math.min(Scaler.s(surface.h), screen ? (SurfaceRegistry.barPosition === "top" || SurfaceRegistry.barPosition === "bottom" ? screen.height - SurfaceRegistry.barThickness : screen.height) : Infinity)

    title: "Serpantinum: " + I18n.t("widgets.guide.name", "Settings")
    color: "transparent"
    visible: false
    implicitWidth: targetWidth
    implicitHeight: targetHeight
    minimumSize: toplevel ? Qt.size(Math.min(targetWidth, Scaler.s(900)), Math.min(targetHeight, Scaler.s(500))) : Qt.size(targetWidth, targetHeight)
    maximumSize: toplevel ? Qt.size(16777215, 16777215) : Qt.size(targetWidth, targetHeight)

    function present() {
        if (guide.exitCallback) return;
        if (visible && toplevel) toplevel.activate();
        visible = true;
        guide.activate(ShellRouter.settingsWindowTab);
    }

    function finishExit() {
        visible = false;
        if (ShellRouter.settingsWindowOpen) Qt.callLater(present);
    }

    onClosed: {
        visible = false;
        ShellRouter.settingsWindowOpen = false;
    }
    onVisibleChanged: if (!visible) guide.exitCallback = null

    Component.onCompleted: if (ShellRouter.settingsWindowOpen) present()

    Connections {
        target: ShellRouter
        function onSettingsWindowRequested() { win.present(); }
        function onSettingsWindowOpenChanged() {
            if (!ShellRouter.settingsWindowOpen && win.visible && !guide.exitCallback) guide.startExit(win.finishExit);
        }
    }

    Item {
        id: host
        anchors.fill: parent

        readonly property Item glassCoordSpace: host
        readonly property point glassCoordOffset: Qt.point(((win.screen ? win.screen.width : win.width) - win.width) / 2, ((win.screen ? win.screen.height : win.height) - win.height) / 2)

        DragHandler {
            target: null
            onActiveChanged: if (active) win.startSystemMove()
        }

        GuidePopup {
            id: guide
            anchors.fill: parent
            windowed: true
            visible: win.visible
        }
    }
}
