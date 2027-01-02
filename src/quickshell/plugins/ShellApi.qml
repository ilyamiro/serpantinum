import QtQuick
import Quickshell
import "../"
import "../reusables"
import "../WindowRegistry.js" as WindowRegistry

QtObject {
    id: root

    property string version: ""
    property bool _onLockScreen: false

    readonly property var focusedScreen: Compositor.focusedScreen()
    readonly property bool locked: ShellRouter.sessionLocked && !root._onLockScreen
    readonly property string compositor: Compositor.name
    readonly property string barPosition: SurfaceRegistry.barPosition
    readonly property string language: I18n.currentLang
    readonly property string locale: I18n.qtLocaleName
    readonly property bool rtl: I18n.rtl
    readonly property int layoutDirection: I18n.layoutDirection
    readonly property int textAlignment: I18n.textAlignment
    readonly property bool is12Hour: DateTime.is12Hour
    readonly property var openWindows: {
        let master = ShellRouter.masterWindow;
        let open = _windows.filter(id => id === "guide" ? ShellRouter.settingsOpen : master !== null && master.targetActive === id);
        if (LauncherController.isVisible) open.push("launcher");
        if (ClipboardController.isVisible) open.push("clipboard");
        if (DashboardController.isVisible) open.push("calendar");
        if (FloatingController.instances.some(panel => panel && panel.isOpen)) open.push("floating");
        return open.map(id => _names[id] || id);
    }

    readonly property var _windows: ["system", "network", "volume", "music", "wallpaper", "guide", "launcher", "clipboard", "calendar", "floating"]
    readonly property var _names: ({ "guide": "settings", "floating": "quickactions" })
    readonly property SubscriptionGate _gate: SubscriptionGate {
        target: Compositor
        wanted: Quickshell.screens.length > 1
    }

    function _known(id) {
        return _windows.indexOf(WindowRegistry.resolveId(id)) >= 0;
    }

    function isOpen(id) {
        let known = WindowRegistry.resolveId(id);
        return openWindows.indexOf(_names[known] || known) >= 0;
    }

    function open(id, page, screen) {
        if (!_known(id)) return false;
        ShellRouter.open(id, page, screen);
        return true;
    }

    function close(id) {
        if (id === undefined) {
            ShellRouter.closeAll();
            return true;
        }
        if (!_known(id)) return false;
        ShellRouter.close(id);
        return true;
    }

    function toggle(id, page, screen) {
        if (!_known(id)) return false;
        ShellRouter.toggle(id, page, screen);
        return true;
    }

    function isFullscreen(screen) {
        return !(ShellRouter.sessionLocked && root._onLockScreen) && Compositor.isFullscreenOn(screen || focusedScreen);
    }
}
