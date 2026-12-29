import QtQuick
import Quickshell
import Quickshell.Io
import "reusables"
import "widgets"
import "plugins"
import "notifications/weather"
import "notifications/battery"

ShellRoot {
    id: shellRoot

    readonly property bool performanceMode: !!(Config.getSetting("general.performance", false))
    readonly property bool quickactionsEnabled: Config.getSetting("general.quickactions", true) !== false
    readonly property bool dockEnabled: Config.getSetting("dock.enabled", true) !== false
    readonly property bool bluetoothPairingAgentEnabled: Config.getSetting("network.bluetooth.pairingAgent", true) !== false
    readonly property bool focusTimerLoaded: FocusTimer.stateLoaded

    onBluetoothPairingAgentEnabledChanged: {
        if (!bluetoothPairingAgentEnabled) btAgentRestartTimer.stop();
    }

    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup() }
        function onReloadFailed(errorString) { Quickshell.inhibitReloadPopup() }
    }

    LazyLoader {
        id: screenshotLoader
        ScreenshotOverlay {}
    }

    function ensureScreenshotOverlay() {
        if (!screenshotLoader.item) screenshotLoader.active = true;
        return screenshotLoader.item;
    }

    IpcHandler {
        target: "screenshotOverlay"

        function toggle(img: string, editMode: string, audioPrefs: string, cGeom: string, cGeomVideo: string, cMode: string, cBackend: string, targetMon: string): void {
            let overlay = ensureScreenshotOverlay();
            if (overlay) overlay.toggleOverlay(img, editMode, audioPrefs, cGeom, cGeomVideo, cMode, cBackend, targetMon);
        }

        function activate(img: string, editMode: string, audioPrefs: string, cGeom: string, cGeomVideo: string, cMode: string, cBackend: string, targetMon: string): void {
            let overlay = ensureScreenshotOverlay();
            if (overlay) overlay.activate(img, editMode, audioPrefs, cGeom, cGeomVideo, cMode, cBackend, targetMon);
        }

        function deactivate(): void {
            if (screenshotLoader.item) screenshotLoader.item.deactivate();
        }

        function colorPicker(img: string, targetMon: string): void {
            let overlay = ensureScreenshotOverlay();
            if (overlay) overlay.toggleColorPicker(img, targetMon);
        }
    }

    Main {}
    Bar {}
    Lock {}
    WidgetRedactor {}
    LockRedactor {}

    IdleLazyLoader {
        wanted: LauncherController.isVisible
        Launcher {}
    }
    IdleLazyLoader {
        wanted: ClipboardController.isVisible
        Clipboard {}
    }
    IdleLazyLoader {
        wanted: DashboardController.isVisible
        Dashboard {}
    }

    LazyLoader {
        active: PolkitService.isActive
        Polkit {}
    }
    WellbeingLimitOverlay {}
    LazyLoader {
        active: WhatsNew.isOpen
        WhatsNewPopup {}
    }
    LazyLoader {
        active: CommunityPresets.popupOpen
        PresetInstallPopup {}
    }
    LazyLoader {
        active: PluginInstaller.popupOpen
        PluginInstallPopup {}
    }
    PluginWindows {}
    PluginIpc {}
    PopoutManager {}

    Loader {
        active: dockEnabled
        sourceComponent: Dock {}
    }

    Idle {
        id: idleService
        Component.onCompleted: ShellRouter.registerIdle(idleService)
        Component.onDestruction: ShellRouter.unregisterIdle(idleService)
    }

    Process {
        id: btAgentProc
        running: shellRoot.bluetoothPairingAgentEnabled && !btAgentRestartTimer.running
        command: ["serpantinum-core", "bluetooth", "agent"]
        onExited: {
            if (shellRoot.bluetoothPairingAgentEnabled) btAgentRestartTimer.restart();
        }
    }

    Timer {
        id: btAgentRestartTimer
        interval: 10000
        repeat: false
    }
    Variants {
        model: performanceMode ? [] : Quickshell.screens
        delegate: WidgetLoader {
            required property var modelData
            screen: modelData
            monitorName: modelData.name
        }
    }
    Loader {
        active: !performanceMode
        sourceComponent: WallpaperEngine {}
    }
    Loader {
        active: !performanceMode && quickactionsEnabled
        sourceComponent: Floating {}
    }

    Component.onCompleted: {
        Qt.application.organization = "serpantinum";
        Qt.application.domain = "serpantinum.org";
        Qt.application.name = "serpantinum";
        StartupPerf.mark("shellCompleted");
        FirstLaunch.checkFirstLaunch();
        PluginManager.start();
        CommunityPresets.registerUrlHandler();
        // Telemetry, update checks and weather alerts do not need to block
        // the first paint. Defer them off the startup frame.
        Qt.callLater(function() {
            StartupPerf.mark("deferredStart");
            SysNotif.checkBattery();
            WeatherAlerts.isQuietNow();
            GovAlerts.refresh();
            DailyPing.start();
            Updater.start();
            StartupPerf.mark("deferredDone");
        });
    }

    Component.onDestruction: {
        PluginManager.stop();
        Config.flushOnExit();
    }
}
