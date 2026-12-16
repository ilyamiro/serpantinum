import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Services.Pipewire
import "../reusables"
import "../"

ShellOverlayWindow {
    id: root

    WlrLayershell.namespace: "qs-screenshot-overlay"
    overlayOpen: root.isActive
    exclusiveKeyboardFocus: true
    focusable: root.isActive
    visible: root.isActive

    property string targetMonitorName: ""

    property var generalSettings: Config.getSetting("general", { "screenshotCaptureOnRelease": false })
    readonly property bool captureOnRelease: generalSettings && generalSettings.screenshotCaptureOnRelease === true

    Connections {
        target: Config
        function onSettingsLoaded() {
            root.generalSettings = Config.getSetting("general", { "screenshotCaptureOnRelease": false });
        }
    }

    property var _resolvedScreen: null
    screen: _resolvedScreen

    function _updateTargetScreen() {
        root._resolvedScreen = Compositor.resolveTargetScreen(root.targetMonitorName);
    }

    function handleEscape() {
        if (root.isColorPickerMode && !root.standaloneColorPicker) {
            root.isColorPickerMode = false;
            return true;
        }
        return false;
    }

    onEscapeDismissed: root.deactivate()

    property bool isActive: false
    property bool isLoading: false
    property bool animateChanges: false
    property string freezeImg: ""
    property bool isInitialized: false
    property bool isRefreezing: false
    property string videoBackend: "gpu-screen-recorder"

    property color dimColor: Qt.alpha(ThemeBackend.crust, 0.72)

    property bool isEditMode: false
    property string cachedMode: "false"
    property bool isVideoMode: false
    property bool isColorPickerMode: false
    property bool pendingColorPicker: false
    property bool standaloneColorPicker: false
    property int colorFormatIndex: 0

    function toggleOverlay(img, editMode, audioPrefs, cGeom, cGeomVideo, cMode, cBackend, targetMon) {
        if (root.isActive) {
            if (img && img !== "") Quickshell.execDetached(["rm", "-f", img]);
            root.deactivate();
        } else {
            root.activate(img, editMode, audioPrefs, cGeom, cGeomVideo, cMode, cBackend, targetMon);
        }
    }

    function toggleColorPicker(img, targetMon) {
        if (root.isActive && root.isColorPickerMode) {
            if (img && img !== "") Quickshell.execDetached(["rm", "-f", img]);
            root.deactivate();
            return;
        }
        if (root.isActive) {
            if (img && img !== "") {
                if (root.freezeImg !== "" && root.freezeImg !== img) {
                    Quickshell.execDetached(["rm", "-f", root.freezeImg]);
                }
                root.freezeImg = img;
            }
            root.isVideoMode = false;
            root.standaloneColorPicker = true;
            root.enterColorPicker();
            return;
        }
        root.targetMonitorName = (targetMon !== undefined && targetMon !== null) ? String(targetMon) : "";
        root._updateTargetScreen();
        root.isLoading = true;
        root.animateChanges = false;
        root.isRefreezing = false;
        root.pendingColorPicker = false;
        root.isEditMode = false;
        root.isVideoMode = false;
        root.hasSelection = false;
        root.isSelecting = false;
        root.isMaximized = false;
        root.showQrPopup = false;
        root.isScanningQr = false;
        root.freezeImg = img || "";
        root.standaloneColorPicker = true;
        root.isColorPickerMode = true;
        root.isActive = true;
        root.isLoading = false;
        Qt.callLater(() => {
            root.animateChanges = true;
        });
    }

    onIsActiveChanged: {
        if (root.isActive) {
            Qt.callLater(root.acquireFocus);
        } else {
            if (root.freezeImg !== "") Quickshell.execDetached(["rm", "-f", root.freezeImg]);
        }
    }

    Process {
        id: refreezeProcess
        property string targetFile: ""
        command: (root.screen && root.screen.name) ? ["grim", "-o", root.screen.name, "-l", "0", targetFile] : ["grim", "-l", "0", targetFile]
        onExited: (exitCode) => {
            if (exitCode === 0) {
                if (root.freezeImg !== "" && root.freezeImg !== targetFile) {
                    Quickshell.execDetached(["rm", "-f", root.freezeImg]);
                }
                root.freezeImg = targetFile;
            }
            root.isRefreezing = false;
            if (root.pendingColorPicker) {
                root.pendingColorPicker = false;
                if (root.freezeImg !== "" && !root.isVideoMode) {
                    root.isColorPickerMode = true;
                }
            }
            Qt.callLater(() => {
                root.animateChanges = true;
            });
        }
    }

    Timer {
        id: refreezeTimer
        interval: 100
        repeat: false
        onTriggered: {
            let nextFreeze = Caching.getRunDir("screenshot") + "/freeze_" + Date.now() + ".png";
            refreezeProcess.targetFile = nextFreeze;
            refreezeProcess.running = true;
        }
    }

    function triggerRefreeze() {
        root.isRefreezing = true;
        refreezeTimer.start();
    }

    property real imgStartX: 0
    property real imgStartY: 0
    property real imgEndX: 0
    property real imgEndY: 0
    property bool imgHasSelection: false

    property real vidStartX: 0
    property real vidStartY: 0
    property real vidEndX: 0
    property real vidEndY: 0
    property bool vidHasSelection: false

    function activate(img, editMode, audioPrefs, cGeom, cGeomVideo, cMode, cBackend, targetMon) {
        root.targetMonitorName = (targetMon !== undefined && targetMon !== null) ? String(targetMon) : "";
        root._updateTargetScreen();

        root.isLoading = true;
        root.animateChanges = false;
        root.isRefreezing = false;
        root.isColorPickerMode = false;
        root.pendingColorPicker = false;
        root.standaloneColorPicker = false;
        root.isEditMode = (editMode === "true");

        let aParts = (audioPrefs || "").split(",");
        let dVol = aParts[0] !== undefined && aParts[0] !== "" ? aParts[0] : "1.0";
        let dMute = aParts[1] || "false";
        let mVol = aParts[2] !== undefined && aParts[2] !== "" ? aParts[2] : "1.0";
        let mMute = aParts[3] || "false";
        let mDev = aParts.length > 4 ? aParts.slice(4).join(",") : "";

        root.deskVol = parseFloat(dVol);
        root.deskMute = (dMute === "true");
        root.micVol = parseFloat(mVol);
        root.micMute = (mMute === "true");
        root.micDevice = mDev || "";

        root.cachedMode = cMode || "false";
        root.isVideoMode = (root.cachedMode === "true");
        root.videoBackend = (cBackend === "wf-recorder") ? "wf-recorder" : "gpu-screen-recorder";

        if (root.isVideoMode) {
            if (img && img !== "") Quickshell.execDetached(["rm", "-f", img]);
            root.freezeImg = "";
        } else {
            root.freezeImg = img || "";
        }

        let screenW = root.screen ? root.screen.width : root.width;
        let screenH = root.screen ? root.screen.height : root.height;

        let cGeomStr = cGeom || "";
        let imgParts = cGeomStr.trim() !== "" ? cGeomStr.trim().split(",") : [];
        root.imgHasSelection = imgParts.length === 4 && parseFloat(imgParts[2]) > 10;
        if (root.imgHasSelection) {
            root.imgStartX = parseFloat(imgParts[0]);
            root.imgStartY = parseFloat(imgParts[1]);
            root.imgEndX = root.imgStartX + parseFloat(imgParts[2]);
            root.imgEndY = root.imgStartY + parseFloat(imgParts[3]);
        } else {
            root.imgStartX = 0; root.imgStartY = 0; root.imgEndX = 0; root.imgEndY = 0;
        }

        let cVidStr = cGeomVideo || "";
        let vidParts = cVidStr.trim() !== "" ? cVidStr.trim().split(",") : [];
        root.vidHasSelection = vidParts.length === 4 && parseFloat(vidParts[2]) > 10;
        if (root.vidHasSelection) {
            root.vidStartX = parseFloat(vidParts[0]);
            root.vidStartY = parseFloat(vidParts[1]);
            root.vidEndX = root.vidStartX + parseFloat(vidParts[2]);
            root.vidEndY = root.vidStartY + parseFloat(vidParts[3]);
        } else {
            root.vidStartX = 0; root.vidStartY = 0; root.vidEndX = 0; root.vidEndY = 0;
        }

        if (root.isVideoMode) {
            if (root.videoBackend === "gpu-screen-recorder") {
                root.startX = 0; root.startY = 0; root.endX = screenW; root.endY = screenH;
                root.hasSelection = true;
            } else {
                root.startX = root.vidStartX; root.startY = root.vidStartY; root.endX = root.vidEndX; root.endY = root.vidEndY;
                root.hasSelection = root.vidHasSelection;
            }
        } else {
            root.startX = root.imgStartX; root.startY = root.imgStartY; root.endX = root.imgEndX; root.endY = root.imgEndY;
            root.hasSelection = root.imgHasSelection;
        }

        root.preStartX = root.imgStartX;
        root.preStartY = root.imgStartY;
        root.preEndX = root.imgEndX;
        root.preEndY = root.imgEndY;

        monitorInfoProc.running = true;
        root.isActive = true;
        root.isLoading = false;

        Qt.callLater(() => {
            root.animateChanges = true;
        });
    }

    function deactivate() {
        root.flushAudioPrefs();
        refreezeTimer.stop();
        refreezeProcess.running = false;
        root.isRefreezing = false;
        root.pendingColorPicker = false;
        root.standaloneColorPicker = false;
        root.isColorPickerMode = false;
        colorPickerOverlay.reset();
        root.animateChanges = false;
        if (root.freezeImg !== "") Quickshell.execDetached(["rm", "-f", root.freezeImg]);
        root.freezeImg = "";
        root.isActive = false;
        root.showQrPopup = false;
        root.isScanningQr = false;
        root.hasSelection = false;
        root.isSelecting = false;
        root.isMaximized = false;
        micDropdown.showMenu = false;
        backendDropdown.showMenu = false;
        videoOptsDropdown.showMenu = false;
        deskAudio.sliderOpen = false;
        micAudio.sliderOpen = false;
    }

    onIsVideoModeChanged: {
        if (!root.isInitialized || root.isLoading) return;
        root.isColorPickerMode = false;
        root.pendingColorPicker = false;
        videoModeFile.setText((root.isVideoMode ? "true" : "false") + "\n");

        root.isMaximized = false;
        let screenW = root.screen ? root.screen.width : root.width;
        let screenH = root.screen ? root.screen.height : root.height;

        if (root.isVideoMode) {
            root.preStartX = root.startX;
            root.preStartY = root.startY;
            root.preEndX = root.endX;
            root.preEndY = root.endY;

            if (root.freezeImg !== "") {
                Quickshell.execDetached(["rm", "-f", root.freezeImg]);
                root.freezeImg = "";
            }

            if (root.videoBackend === "gpu-screen-recorder") {
                root.startX = 0;
                root.startY = 0;
                root.endX = screenW;
                root.endY = screenH;
                root.hasSelection = true;
            } else {
                if (root.vidHasSelection) {
                    root.startX = root.vidStartX;
                    root.startY = root.vidStartY;
                    root.endX = root.vidEndX;
                    root.endY = root.vidEndY;
                    root.hasSelection = true;
                } else {
                    root.startX = 0;
                    root.startY = 0;
                    root.endX = screenW;
                    root.endY = screenH;
                    root.hasSelection = true;
                }
            }
        } else {
            root.animateChanges = false;
            root.isRefreezing = true;

            if (root.videoBackend === "wf-recorder" && root.hasSelection) {
                root.vidStartX = root.selX;
                root.vidStartY = root.selY;
                root.vidEndX = root.selX + root.selW;
                root.vidEndY = root.selY + root.selH;
                root.vidHasSelection = true;
            }

            root.startX = root.preStartX;
            root.startY = root.preStartY;
            root.endX = root.preEndX;
            root.endY = root.preEndY;

            if (Math.abs(root.endX - root.startX) < 10 || Math.abs(root.endY - root.startY) < 10) {
                root.hasSelection = false;
            } else {
                root.hasSelection = true;
            }

            root.triggerRefreeze();
        }
    }

    onVideoBackendChanged: {
        if (!root.isInitialized || root.isLoading) return;
        videoBackendFile.setText(root.videoBackend + "\n");
        if (root.isVideoMode) {
            let screenW = root.screen ? root.screen.width : root.width;
            let screenH = root.screen ? root.screen.height : root.height;

            if (root.videoBackend === "gpu-screen-recorder") {
                if (root.hasSelection) {
                    root.vidStartX = root.selX; root.vidStartY = root.selY;
                    root.vidEndX = root.selX + root.selW; root.vidEndY = root.selY + root.selH;
                    root.vidHasSelection = true;
                }

                root.startX = 0; root.startY = 0; root.endX = screenW; root.endY = screenH;
                root.hasSelection = true;
            } else {
                root.startX = root.vidStartX; root.startY = root.vidStartY;
                root.endX = root.vidEndX; root.endY = root.vidEndY;
                root.hasSelection = root.vidHasSelection;
            }
        }
    }

    property real deskVol: 1.0
    property bool deskMute: false
    property real micVol: 1.0
    property bool micMute: false
    property string micDevice: ""
    property bool audioPrefsLoaded: false

    property int vidFps: 60
    property string vidQuality: "very_high"
    property int vidBitrate: 10000
    property string vidCodec: "auto"
    property string vidEncoder: "gpu"
    property int vidRes: 0
    property string vidMode: "qp"
    property real monitorHz: 0
    property int monitorH: 0

    readonly property bool vidIsGsr: root.videoBackend === "gpu-screen-recorder"
    readonly property bool vidCpu: root.vidIsGsr && root.vidEncoder === "cpu"
    readonly property var vidQualityChoices: ["medium", "high", "very_high", "ultra"]
    readonly property var vidCodecChoices: ["auto", "h264", "hevc", "av1"]
    readonly property var vidModeChoices: root.vidIsGsr ? ["qp", "vbr", "cbr"] : ["qp", "cbr"]
    readonly property var vidResChoices: root.monitorH > 0 ? [0, 1440, 1080, 720].filter(r => r === 0 || r < root.monitorH) : [0, 1440, 1080, 720]
    readonly property var vidFpsChoices: {
        let hz = Math.round(root.monitorHz);
        if (hz <= 0) return [24, 30, 60];
        let list = [24, 30, 60, 75, 90, 100, 120, 144, 165, 180, 240, 360].filter(f => f <= hz);
        if (list.indexOf(hz) < 0) list.push(hz);
        return list;
    }

    onVidFpsChoicesChanged: {
        if (root.vidFpsChoices.indexOf(root.vidFps) >= 0) return;
        let best = root.vidFpsChoices[0];
        for (const f of root.vidFpsChoices) if (f <= root.vidFps) best = f;
        root.vidFps = best;
    }

    Process {
        id: monitorInfoProc
        command: ["bash", Caching.serpantinumDir + "/scripts/monitors_detect.sh", "--verbose"]
        stdout: StdioCollector {
            onStreamFinished: {
                let want = root.targetMonitorName !== "" ? root.targetMonitorName : (root.screen ? root.screen.name : "");
                for (const line of this.text.trim().split("\n")) {
                    let p = line.trim().split("|");
                    if (p.length < 3 || p[0] !== want) continue;
                    let hz = parseFloat(p[2]);
                    let h = parseInt((p[1].split("x")[1] || "0"));
                    root.monitorHz = isNaN(hz) ? 0 : hz;
                    root.monitorH = isNaN(h) ? 0 : h;
                    return;
                }
            }
        }
    }

    FileView {
        id: videoPrefsFile
        path: Caching.getStateDir("screenshot") + "/video_prefs"

        onLoaded: {
            try {
                let d = JSON.parse((typeof text === "function" ? text() : "").trim());
                if (root.vidQualityChoices.indexOf(d.quality) >= 0) root.vidQuality = d.quality;
                if (root.vidCodecChoices.indexOf(d.codec) >= 0) root.vidCodec = d.codec;
                if (d.encoder === "gpu" || d.encoder === "cpu") root.vidEncoder = d.encoder;
                if (["qp", "vbr", "cbr"].indexOf(d.mode) >= 0) root.vidMode = d.mode;
                if ([0, 720, 1080, 1440].indexOf(d.res) >= 0) root.vidRes = d.res;
                if (d.bitrate >= 1000 && d.bitrate <= 50000) root.vidBitrate = d.bitrate;
                if (d.fps >= 1 && d.fps <= 1000) root.vidFps = d.fps;
            } catch (e) {}
        }
    }

    function saveVideoPrefs() {
        let data = JSON.stringify({ fps: root.vidFps, quality: root.vidQuality, bitrate: root.vidBitrate, codec: root.vidCodec, encoder: root.vidEncoder, res: root.vidRes, mode: root.vidMode });
        Quickshell.execDetached(["bash", "-c", `echo '${data}' > ${Caching.getStateDir("screenshot")}/video_prefs`]);
    }

    readonly property bool liveAudioLevels: root.videoBackend === "gpu-screen-recorder"
    readonly property PwNode deskLiveNode: Audio.defaultSink
    readonly property PwNode micLiveNode: {
        for (const n of Audio.inputs) {
            if (n.name === root.micDevice) return n;
        }
        return Audio.defaultSource;
    }
    readonly property real deskLiveVol: root.deskLiveNode && root.deskLiveNode.audio ? root.deskLiveNode.audio.volume : 0
    readonly property real micLiveVol: root.micLiveNode && root.micLiveNode.audio ? root.micLiveNode.audio.volume : 0

    FileView {
        id: audioPrefsFile
        path: Caching.getStateDir("screenshot") + "/audio_prefs"

        onLoaded: {
            let content = (typeof text === "function" ? text() : "").trim();
            if (content !== "") {
                let parts = content.split(",");
                root.deskVol = parts[0] !== undefined && parts[0] !== "" ? parseFloat(parts[0]) : 1.0;
                root.deskMute = parts[1] === "true";
                root.micVol = parts[2] !== undefined && parts[2] !== "" ? parseFloat(parts[2]) : 1.0;
                root.micMute = parts[3] === "true";
                root.micDevice = parts.length > 4 ? parts.slice(4).join(",") : "";
                root._lastAudioPrefs = `${root.deskVol},${root.deskMute},${root.micVol},${root.micMute},${root.micDevice}`;
            }
            root.finishAudioInit();
        }

        onLoadFailed: (error) => {
            root.finishAudioInit();
        }
    }

    function finishAudioInit() {
        root.audioPrefsLoaded = true;
        if (root.micDevice === "" && Audio.inputs.length > 0) {
            root.micDevice = Audio.inputs[0].name;
            root.saveAudioPrefs();
        }
    }

    property bool _audioPrefsDirty: false
    property string _lastAudioPrefs: ""

    Timer {
        id: audioPrefsSaveTimer
        interval: 250
        repeat: false
        onTriggered: root.flushAudioPrefs()
    }

    function saveAudioPrefs() {
        root._audioPrefsDirty = true;
        audioPrefsSaveTimer.restart();
    }

    function flushAudioPrefs() {
        audioPrefsSaveTimer.stop();
        if (!root._audioPrefsDirty) return;
        root._audioPrefsDirty = false;
        let data = `${root.deskVol},${root.deskMute},${root.micVol},${root.micMute},${root.micDevice}`;
        if (data === root._lastAudioPrefs) return;
        root._lastAudioPrefs = data;
        audioPrefsWriter.setText(data + "\n");
    }

    Component.onDestruction: root.flushAudioPrefs()

    FileView {
        id: audioPrefsWriter
        path: Caching.getStateDir("screenshot") + "/audio_prefs"
        preload: false
    }

    FileView {
        id: videoModeFile
        path: Caching.getCacheDir("screenshot") + "/video_mode"
        preload: false
    }

    FileView {
        id: videoBackendFile
        path: Caching.getCacheDir("screenshot") + "/video_backend"
        preload: false
    }

    FileView {
        id: geometryFile
        path: Caching.getCacheDir("screenshot") + "/geometry"
        preload: false
    }

    FileView {
        id: geometryVideoFile
        path: Caching.getCacheDir("screenshot") + "/geometry_video"
        preload: false
    }

    FileView {
        id: colorFormatFile
        path: Caching.getCacheDir("screenshot") + "/color_format"
        printErrors: false
        onLoaded: {
            let val = (typeof text === "function" ? text() : "").trim();
            let parsed = parseInt(val);
            if (!isNaN(parsed) && parsed >= 0 && parsed <= 2) {
                root.colorFormatIndex = parsed;
            }
        }
    }

    Connections {
        target: Audio
        function onInputsChanged() {
            if (!root.audioPrefsLoaded) return;
            if (root.micDevice === "" && Audio.inputs.length > 0) {
                root.micDevice = Audio.inputs[0].name;
                root.saveAudioPrefs();
            }
        }
    }

    Component.onCompleted: {
        root._updateTargetScreen();
        root.isInitialized = true;
    }

    property real startX: 0
    property real startY: 0
    property real endX: 0
    property real endY: 0

    Behavior on startX { enabled: root.animateChanges && !root.isSelecting && !root.isRefreezing; NumberAnimation { duration: 400; easing.type: Easing.OutExpo } }
    Behavior on startY { enabled: root.animateChanges && !root.isSelecting && !root.isRefreezing; NumberAnimation { duration: 400; easing.type: Easing.OutExpo } }
    Behavior on endX { enabled: root.animateChanges && !root.isSelecting && !root.isRefreezing; NumberAnimation { duration: 400; easing.type: Easing.OutExpo } }
    Behavior on endY { enabled: root.animateChanges && !root.isSelecting && !root.isRefreezing; NumberAnimation { duration: 400; easing.type: Easing.OutExpo } }

    property bool hasSelection: false
    property bool isSelecting: false
    property bool isMaximized: false
    property real preStartX: 0
    property real preStartY: 0
    property real preEndX: 0
    property real preEndY: 0

    property real selX: Math.min(startX, endX)
    property real selY: Math.min(startY, endY)
    property real selW: Math.abs(endX - startX)
    property real selH: Math.abs(endY - startY)

    property string geometryString: `${Math.round(selX + (screen ? screen.x : 0))},${Math.round(selY + (screen ? screen.y : 0))} ${Math.round(selW)}x${Math.round(selH)}`
    property int interactionMode: 0
    property real anchorX: 0; property real anchorY: 0
    property real initX: 0; property real initY: 0
    property real initW: 0; property real initH: 0

    property bool isScanningQr: false
    property bool showQrPopup: false
    property bool isQrSuccess: false
    ListModel { id: qrModel }

    function saveCache() {
        if (root.hasSelection && (!root.isVideoMode || root.videoBackend === "wf-recorder")) {
            let data = Math.round(root.selX) + "," + Math.round(root.selY) + "," + Math.round(root.selW) + "," + Math.round(root.selH);
            if (root.isVideoMode) {
                root.vidStartX = root.selX;
                root.vidStartY = root.selY;
                root.vidEndX = root.selX + root.selW;
                root.vidEndY = root.selY + root.selH;
                root.vidHasSelection = true;
                geometryVideoFile.setText(data + "\n");
            } else {
                root.imgStartX = root.selX;
                root.imgStartY = root.selY;
                root.imgEndX = root.selX + root.selW;
                root.imgEndY = root.selY + root.selH;
                root.imgHasSelection = true;
                geometryFile.setText(data + "\n");
            }
        }
    }

    function toggleMaximize() {
        if (root.isVideoMode) return;
        let screenW = root.screen ? root.screen.width : root.width;
        let screenH = root.screen ? root.screen.height : root.height;
        if (!isMaximized) {
            preStartX = root.startX; preStartY = root.startY;
            preEndX = root.endX; preEndY = root.endY;
            root.startX = 0; root.startY = 0;
            root.endX = screenW; root.endY = screenH;
            isMaximized = true;
        } else {
            root.startX = preStartX; root.startY = preStartY;
            root.endX = preEndX; root.endY = preEndY;
            isMaximized = false;
        }
        root.saveCache();
    }

    Shortcut {
        sequence: "Return"
        onActivated: {
            if (root.isColorPickerMode) {
                colorPickerOverlay.pickCurrent(false);
            } else if (root.hasSelection) {
                root.executeCapture(root.isEditMode && !root.isVideoMode, root.isVideoMode);
            }
        }
    }
    Shortcut {
        sequence: "Space"
        onActivated: {
            if (root.isColorPickerMode) {
                colorPickerOverlay.pickCurrent(false);
            }
        }
    }
    Shortcut {
        sequence: "Tab"
        onActivated: {
            if (root.isColorPickerMode) {
                colorPickerOverlay.cycleFormat(1);
            } else {
                root.isVideoMode = !root.isVideoMode;
            }
        }
    }
    Shortcut {
        sequences: ["Backtab", "Shift+Tab"]
        onActivated: {
            if (root.isColorPickerMode) {
                colorPickerOverlay.cycleFormat(-1);
            } else {
                root.isVideoMode = !root.isVideoMode;
            }
        }
    }
    Shortcut {
        sequence: "Left"
        onActivated: {
            if (root.isColorPickerMode) {
                colorPickerOverlay.cycleFormat(-1);
            } else {
                root.isVideoMode = false;
            }
        }
    }
    Shortcut {
        sequence: "Right"
        onActivated: {
            if (root.isColorPickerMode) {
                colorPickerOverlay.cycleFormat(1);
            } else {
                root.isVideoMode = true;
            }
        }
    }
    Shortcut {
        sequence: "F11"
        onActivated: {
            if (!root.isColorPickerMode) root.toggleMaximize();
        }
    }
    Shortcut {
        sequence: "C"
        onActivated: {
            if (!root.isVideoMode && !root.isColorPickerMode && !root.isScanningQr && !root.showQrPopup) {
                root.enterColorPicker();
            }
        }
    }

    component AnimWrap: Item {
        property bool isShown: false
        property real contentWidth: 0
        property real rightPadding: s(6)
        property real targetWidth: contentWidth + rightPadding

        width: isShown ? targetWidth : 0
        height: parent.height
        opacity: isShown ? 1.0 : 0.0
        clip: true

        Behavior on width { enabled: root.animateChanges && !root.isRefreezing; NumberAnimation { duration: 600; easing.type: Easing.OutExpo } }
        Behavior on opacity { enabled: root.animateChanges && !root.isRefreezing; NumberAnimation { duration: 500; easing.type: Easing.OutExpo } }
        visible: width > 0

        default property alias content: internalWrapper.children
        Item { 
            id: internalWrapper
            width: contentWidth 
            height: parent.height 
        }
    }

    Image {
        id: freezeBackground
        z: 0
        anchors.fill: parent
        source: root.freezeImg !== "" ? ("file://" + root.freezeImg) : ""
        asynchronous: false
        cache: false
        fillMode: Image.PreserveAspectCrop

        opacity: (!root.isVideoMode && !root.isRefreezing && root.freezeImg !== "") ? 1.0 : 0.0
        Behavior on opacity {
            enabled: root.animateChanges && !root.isSelecting && !root.isRefreezing
            NumberAnimation { duration: 400; easing.type: Easing.OutCubic }
        }
        visible: opacity > 0
    }

    Item {
        id: overlayContent
        anchors.fill: parent
        opacity: root.isRefreezing ? 0.0 : 1.0
        Behavior on opacity {
            enabled: root.animateChanges && !root.isSelecting && !root.isRefreezing
            NumberAnimation { duration: 400; easing.type: Easing.OutCubic }
        }
        visible: opacity > 0

        Item {
            anchors.fill: parent
            z: 1

            Rectangle {
                anchors.fill: parent
                color: root.dimColor
                opacity: (!root.isColorPickerMode && !root.isSelecting && !root.hasSelection) ? 1.0 : 0.0
                Behavior on opacity { enabled: root.animateChanges && !root.isRefreezing; NumberAnimation { duration: 150 } }
                Text {
                    anchors.centerIn: parent
                    text: root.isVideoMode ? I18n.t("screenshot.video_mode") : I18n.t("screenshot.select_region")
                    font.family: ThemeBackend.fontFamily; font.weight: Font.DemiBold; font.pixelSize: s(24); color: ThemeBackend.text
                }
            }
            Item {
                anchors.fill: parent
                opacity: (!root.isColorPickerMode && (root.isSelecting || root.hasSelection)) ? 1.0 : 0.0
                Behavior on opacity { enabled: root.animateChanges && !root.isRefreezing; NumberAnimation { duration: 150 } }
                Rectangle { x: 0; y: 0; width: parent.width; height: root.selY; color: root.dimColor } 
                Rectangle { x: 0; y: root.selY + root.selH; width: parent.width; height: parent.height - (root.selY + root.selH); color: root.dimColor }
                Rectangle { x: 0; y: root.selY; width: root.selX; height: root.selH; color: root.dimColor } 
                Rectangle { x: root.selX + root.selW; y: root.selY; width: parent.width - (root.selX + root.selW); height: root.selH; color: root.dimColor } 
            }
        }

        MultiEffect {
            id: structuralGlow
            source: selectionFrame
            anchors.fill: selectionFrame
            opacity: selectionFrame.opacity
            shadowEnabled: true
            shadowColor: "#000000"
            shadowOpacity: root.isSelecting ? 0.75 : 0.55
            shadowBlur: root.isSelecting ? s(2.0) : s(1.4)
            shadowVerticalOffset: s(4)
            z: 5
            Behavior on shadowOpacity { enabled: root.animateChanges && !root.isRefreezing; NumberAnimation { duration: 250 } }
            Behavior on shadowBlur { enabled: root.animateChanges && !root.isRefreezing; NumberAnimation { duration: 250 } }
            visible: opacity > 0
        }

        Rectangle {
            id: selectionFrame
            opacity: (!root.isRefreezing && !root.isColorPickerMode && (root.isSelecting || root.hasSelection)) ? 1.0 : 0.0
            Behavior on opacity { enabled: root.animateChanges && !root.isRefreezing; NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            x: root.selX; y: root.selY; width: root.selW; height: root.selH
            color: "transparent"
            border.color: (root.showQrPopup && root.isQrSuccess) ? ThemeBackend.green : (root.isVideoMode ? ThemeBackend.red : ThemeBackend.mauve)
            border.width: s(2)
            z: 6
            visible: opacity > 0
        }

        Repeater {
            model: qrModel
            delegate: Rectangle {
                opacity: (root.showQrPopup && model.qSuccess && model.qW > 0) ? 1.0 : 0.0
                property real pad: (root.showQrPopup && model.qSuccess) ? s(5) : 0
                x: model.qW > 0 ? (model.qX - pad) : model.qX
                y: model.qH > 0 ? (model.qY - pad) : model.qY
                width: model.qW > 0 ? (model.qW + (pad * 2)) : 0
                height: model.qH > 0 ? (model.qH + (pad * 2)) : 0
                color: Qt.alpha(ThemeBackend.green, 0.25)
                border.color: ThemeBackend.green
                border.width: s(3)
                radius: ThemeBackend.borderRadius
                z: 34
                Behavior on opacity { enabled: root.animateChanges && !root.isRefreezing; NumberAnimation { duration: 400; easing.type: Easing.OutQuart } }
                Behavior on pad { enabled: root.animateChanges && !root.isRefreezing; NumberAnimation { duration: 400; easing.type: Easing.OutQuart } }
                visible: opacity > 0
            }
        }

        MouseArea {
            anchors.fill: parent
            enabled: !root.isColorPickerMode
            hoverEnabled: !root.isColorPickerMode
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            z: 20

            function getInteractionMode(mx, my, mods) {
                if (!root.hasSelection) return 1;
                if (mods & Qt.ShiftModifier) return 2;
                let margin = s(24);
                let onLeftLine = Math.abs(mx - root.selX) <= margin;
                let onRightLine = Math.abs(mx - (root.selX + root.selW)) <= margin;
                let onTopLine = Math.abs(my - root.selY) <= margin;
                let onBottomLine = Math.abs(my - (root.selY + root.selH)) <= margin;
                let widthCheck = mx >= (root.selX - margin) && mx <= (root.selX + root.selW + margin);
                let heightCheck = my >= (root.selY - margin) && my <= (root.selY + root.selH + margin);

                if (onTopLine && onLeftLine) return 3;
                if (onTopLine && onRightLine) return 5;
                if (onBottomLine && onLeftLine) return 8;
                if (onBottomLine && onRightLine) return 10;
                if (onTopLine && widthCheck) return 4;
                if (onBottomLine && widthCheck) return 9;
                if (onLeftLine && heightCheck) return 6;
                if (onRightLine && heightCheck) return 7;
                return 1;
            }

            onPositionChanged: (mouse) => {
                if (root.isVideoMode && root.videoBackend === "gpu-screen-recorder") { cursorShape = Qt.ArrowCursor; return; }
                let mode = root.isSelecting ? root.interactionMode : getInteractionMode(mouse.x, mouse.y, mouse.modifiers);
                switch(mode) {
                    case 2: cursorShape = Qt.ClosedHandCursor; break;
                    case 3: case 10: cursorShape = Qt.SizeFDiagCursor; break;
                    case 5: case 8: cursorShape = Qt.SizeBDiagCursor; break;
                    case 4: case 9: cursorShape = Qt.SizeVerCursor; break;
                    case 6: case 7: cursorShape = Qt.SizeHorCursor; break;
                    default: cursorShape = Qt.CrossCursor; break;
                }

                if (!root.isSelecting) return;
                let dx = mouse.x - root.anchorX; let dy = mouse.y - root.anchorY;
                let clamp = (val, min, max) => Math.max(min, Math.min(max, val));

                if (root.interactionMode === 1) {
                    root.endX = clamp(mouse.x, 0, root.width); root.endY = clamp(mouse.y, 0, root.height);
                } else if (root.interactionMode === 2) {
                    let targetX = clamp(root.initX + dx, 0, root.width - root.initW); let targetY = clamp(root.initY + dy, 0, root.height - root.initH);
                    root.startX = targetX; root.startY = targetY; root.endX = targetX + root.initW; root.endY = targetY + root.initH;
                } else {
                    let nx = root.initX, ny = root.initY, nw = root.initW, nh = root.initH;
                    if ([3, 6, 8].includes(root.interactionMode)) { nx = clamp(root.initX + dx, 0, root.initX + root.initW - 10); nw = root.initW + (root.initX - nx); }
                    if ([5, 7, 10].includes(root.interactionMode)) { nw = clamp(root.initW + dx, 10, root.width - root.initX); }
                    if ([3, 4, 5].includes(root.interactionMode)) { ny = clamp(root.initY + dy, 0, root.initY + root.initH - 10); nh = root.initH + (root.initY - ny); }
                    if ([8, 9, 10].includes(root.interactionMode)) { nh = clamp(root.initH + dy, 10, root.height - root.initY); }
                    root.startX = nx; root.startY = ny; root.endX = nx + nw; root.endY = ny + nh;
                }
            }

            onPressed: (mouse) => {
                micDropdown.showMenu = false;
                backendDropdown.showMenu = false;
                videoOptsDropdown.showMenu = false;
                deskAudio.sliderOpen = false;
                micAudio.sliderOpen = false;

                if (mouse.button === Qt.RightButton) { root.deactivate(); return; }
                if (root.isVideoMode && root.videoBackend === "gpu-screen-recorder") return;

                root.isScanningQr = false;
                root.showQrPopup = false;
                qrWaitTimer.stop();

                root.interactionMode = getInteractionMode(mouse.x, mouse.y, mouse.modifiers);
                root.isSelecting = true;
                if (root.interactionMode !== 1) root.isMaximized = false;
                root.anchorX = mouse.x; root.anchorY = mouse.y;
                root.initX = root.selX; root.initY = root.selY; root.initW = root.selW; root.initH = root.selH;

                if (root.interactionMode === 1) {
                    let clamp = (val, min, max) => Math.max(min, Math.min(max, val));
                    let clampedX = clamp(mouse.x, 0, root.width); let clampedY = clamp(mouse.y, 0, root.height);
                    root.startX = clampedX; root.startY = clampedY; root.endX = clampedX; root.endY = clampedY;
                    root.hasSelection = false; root.isMaximized = false;
                }
            }

            onReleased: {
                if (root.isSelecting) {
                    root.isSelecting = false;
                    if (root.selW > 10 && root.selH > 10) {
                        root.hasSelection = true;
                        root.saveCache();
                        // Fresh mouse selection -> capture right away on release
                        // instead of waiting for the toolbar shutter button.
                        // interactionMode === 1 means drawing a new rectangle (not
                        // moving/resizing an existing one), and video mode stays
                        // manual because the audio source is still to be picked.
                        if (root.captureOnRelease && root.interactionMode === 1 && !root.isVideoMode) {
                            root.executeCapture(false, false);
                            return;
                        }
                    } else if (root.interactionMode === 1) {
                        let clamp = (val, min, max) => Math.max(min, Math.min(max, val));
                        let left = clamp(root.startX - 20, 0, Math.max(0, root.width - 40));
                        let top = clamp(root.startY - 20, 0, Math.max(0, root.height - 40));
                        root.startX = left;
                        root.startY = top;
                        root.endX = left + 40;
                        root.endY = top + 40;
                        root.hasSelection = true;
                        root.saveCache();
                    } else {
                        root.hasSelection = false;
                    }
                }
            }
        }

        Item {
            id: toolbar
            z: 30

            property real totalHeight: s(120)
            property bool fitsOutsideBottom: (root.selY + root.selH + totalHeight + s(15)) <= root.height

            property bool shouldShow: root.hasSelection && !root.isSelecting && !root.isScanningQr && !root.showQrPopup && !root.isColorPickerMode
            opacity: (!root.isRefreezing && shouldShow && !root.isSelecting) ? 1.0 : 0.0
            Behavior on opacity {
                enabled: root.animateChanges && !root.isSelecting && !root.isRefreezing
                NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
            }
            visible: opacity > 0

            width: toolbarRow.width + s(20)
            height: totalHeight

            x: Math.max(s(10), Math.min(parent.width - width - s(10), root.selX + (root.selW / 2) - (width / 2)))
            y: fitsOutsideBottom ? (root.selY + root.selH + s(15)) : 
               ((root.selY - height - s(15)) >= 0 ? (root.selY - height - s(15)) : (root.height - height - s(15)))

            Rectangle {
                anchors.fill: parent
                color: ThemeBackend.liquidGlass ? Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity) : ThemeBackend.base
                radius: ThemeBackend.borderRadius

                WallpaperBlur {
                    z: -1
                    anchors.fill: parent
                    surfaceEnabled: ThemeBackend.liquidGlass
                    topLeftRadius: parent.radius
                    topRightRadius: parent.radius
                    bottomLeftRadius: parent.radius
                    bottomRightRadius: parent.radius
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                }
            }

            Rectangle {
                id: backendDropdown
                property bool showMenu: false
                property var backends: [
                    { id: "gpu-screen-recorder", name: "GPU Recorder", desc: "gpu-screen-recorder", icon: "󰢮" },
                    { id: "wf-recorder", name: "WF-Recorder", desc: "wf-recorder (region)", icon: "󰕧" }
                ]

                width: s(190)
                height: showMenu ? (backends.length * s(42) + s(12)) : 0
                x: Math.max(s(8), Math.min(toolbar.width - width - s(8), toolbarRow.x + backendWrap.x + (backendWrap.width / 2) - (width / 2)))

                anchors.bottom: toolbar.fitsOutsideBottom ? undefined : parent.top
                anchors.bottomMargin: toolbar.fitsOutsideBottom ? 0 : s(4)
                anchors.top: toolbar.fitsOutsideBottom ? parent.bottom : undefined
                anchors.topMargin: toolbar.fitsOutsideBottom ? s(4) : 0

                color: ThemeBackend.liquidGlass ? Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity) : ThemeBackend.base
                radius: ThemeBackend.borderRadius
                z: 50
                opacity: showMenu ? 1.0 : 0.0
                clip: true

                Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                visible: opacity > 0

                WallpaperBlur {
                    z: -1
                    anchors.fill: parent
                    surfaceEnabled: ThemeBackend.liquidGlass
                    topLeftRadius: parent.radius
                    topRightRadius: parent.radius
                    bottomLeftRadius: parent.radius
                    bottomRightRadius: parent.radius
                }

                ListView {
                    anchors.fill: parent
                    anchors.margins: s(6)
                    model: backendDropdown.backends
                    clip: true
                    spacing: s(2)
                    delegate: Rectangle {
                        width: ListView.view.width
                        height: s(40)
                        radius: ThemeBackend.borderRadius
                        color: (backendItemGlass.active || !maBackendItem.containsMouse) ? "transparent" : ThemeBackend.surface0

                        GlassFill {
                            id: backendItemGlass
                            anchors.fill: parent
                            radius: parent.radius
                            allowed: maBackendItem.containsMouse
                            tintColor: ThemeBackend.text
                            tintAmount: 0.14
                            tintStrength: 1.0
                            press: 0.25
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: s(10)
                            anchors.rightMargin: s(10)
                            spacing: s(8)

                            Text {
                                text: modelData.icon
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: s(15)
                                color: root.videoBackend === modelData.id ? ThemeBackend.mauve : ThemeBackend.subtext0
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    text: modelData.name
                                    color: root.videoBackend === modelData.id ? ThemeBackend.mauve : ThemeBackend.text
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(12)
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: modelData.desc
                                    color: ThemeBackend.subtext0
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(10)
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }
                        }

                        MouseArea {
                            id: maBackendItem
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.videoBackend = modelData.id;
                                backendDropdown.showMenu = false;
                            }
                        }
                    }
                }
            }

            component VideoOptRow: Item {
                id: optRow
                property string label: ""
                property var options: []
                property int index: 0
                property bool rowEnabled: true
                signal picked(int i)
                Layout.fillWidth: true
                implicitHeight: s(32)
                opacity: rowEnabled ? 1.0 : 0.4
                onIndexChanged: optSwitch.currentIndex = index

                RowLayout {
                    anchors.fill: parent
                    spacing: s(8)
                    Text {
                        Layout.preferredWidth: s(70)
                        text: optRow.label
                        color: ThemeBackend.subtext0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(11)
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Switch {
                        id: optSwitch
                        Layout.fillWidth: true
                        Layout.preferredHeight: s(28)
                        enabled: optRow.rowEnabled
                        options: optRow.options
                        currentIndex: optRow.index
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface0
                        textColor: ThemeBackend.text
                        activeTextColor: ThemeBackend.crust
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: s(11)
                        onToggled: function(i) { if (optRow.rowEnabled) optRow.picked(i) }
                    }
                }
            }

            Rectangle {
                id: videoOptsDropdown
                property bool showMenu: false

                width: s(430)
                height: showMenu ? (optsColumn.implicitHeight + s(20)) : 0
                x: Math.max(s(8), Math.min(toolbar.width - width - s(8), toolbarRow.x + videoOptsWrap.x + (videoOptsWrap.width / 2) - (width / 2)))

                anchors.bottom: toolbar.fitsOutsideBottom ? undefined : parent.top
                anchors.bottomMargin: toolbar.fitsOutsideBottom ? 0 : s(4)
                anchors.top: toolbar.fitsOutsideBottom ? parent.bottom : undefined
                anchors.topMargin: toolbar.fitsOutsideBottom ? s(4) : 0

                color: ThemeBackend.liquidGlass ? Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity) : ThemeBackend.base
                radius: ThemeBackend.borderRadius
                z: 50
                opacity: showMenu ? 1.0 : 0.0
                clip: true

                Behavior on height { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                visible: opacity > 0

                WallpaperBlur {
                    z: -1
                    anchors.fill: parent
                    surfaceEnabled: ThemeBackend.liquidGlass
                    topLeftRadius: parent.radius
                    topRightRadius: parent.radius
                    bottomLeftRadius: parent.radius
                    bottomRightRadius: parent.radius
                }

                MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton | Qt.RightButton }

                ColumnLayout {
                    id: optsColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: s(10)
                    spacing: s(6)

                    VideoOptRow {
                        visible: root.vidIsGsr
                        label: "Encoder"
                        options: ["GPU", "CPU"]
                        index: root.vidEncoder === "cpu" ? 1 : 0
                        onPicked: (i) => { root.vidEncoder = i === 1 ? "cpu" : "gpu"; root.saveVideoPrefs() }
                    }
                    VideoOptRow {
                        visible: root.vidIsGsr
                        rowEnabled: !root.vidCpu
                        label: "Codec"
                        options: ["Auto", "H.264", "HEVC", "AV1"]
                        index: root.vidCpu ? 1 : root.vidCodecChoices.indexOf(root.vidCodec)
                        onPicked: (i) => { root.vidCodec = root.vidCodecChoices[i]; root.saveVideoPrefs() }
                    }
                    VideoOptRow {
                        label: "Resolution"
                        options: root.vidResChoices.map(r => r === 0 ? "Original" : (r + "p"))
                        index: Math.max(0, root.vidResChoices.indexOf(root.vidRes))
                        onPicked: (i) => { root.vidRes = root.vidResChoices[i]; root.saveVideoPrefs() }
                    }
                    VideoOptRow {
                        label: "Rate mode"
                        options: root.vidModeChoices.map(m => m.toUpperCase())
                        index: Math.max(0, root.vidModeChoices.indexOf(root.vidMode))
                        onPicked: (i) => { root.vidMode = root.vidModeChoices[i]; root.saveVideoPrefs() }
                    }
                    VideoOptRow {
                        visible: root.vidMode !== "cbr"
                        label: "Quality"
                        options: ["Med", "High", "V.High", "Ultra"]
                        index: root.vidQualityChoices.indexOf(root.vidQuality)
                        onPicked: (i) => { root.vidQuality = root.vidQualityChoices[i]; root.saveVideoPrefs() }
                    }
                    RowLayout {
                        visible: root.vidMode === "cbr"
                        Layout.fillWidth: true
                        Layout.preferredHeight: s(32)
                        spacing: s(8)
                        Text {
                            Layout.preferredWidth: s(70)
                            text: "Bitrate"
                            color: ThemeBackend.subtext0
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(11)
                            font.weight: Font.DemiBold
                        }
                        Draggable {
                            id: bitrateSlider
                            Layout.fillWidth: true
                            Layout.preferredHeight: s(18)
                            from: 1000
                            to: 50000
                            stepSize: 500
                            value: root.vidBitrate
                            backgroundColor: ThemeBackend.surface1
                            accentColor: ThemeBackend.mauve
                            gradColor1: ThemeBackend.mauve
                            gradColor2: Qt.lighter(ThemeBackend.mauve, 1.05)
                            gradColor3: Qt.lighter(ThemeBackend.mauve, 1.10)
                            cornerRadius: s(6)
                            handleSize: s(22)
                            handleColor: Qt.lighter(ThemeBackend.mauve, 1.15)
                            handleHoverColor: Qt.lighter(ThemeBackend.mauve, 1.3)
                            handleDragColor: Qt.lighter(ThemeBackend.mauve, 1.45)
                            handleBorderColor: Qt.rgba(0, 0, 0, 0.2)
                            onMoved: val => { root.vidBitrate = Math.round(val); root.saveVideoPrefs() }
                        }
                        Text {
                            Layout.preferredWidth: s(78)
                            horizontalAlignment: Text.AlignRight
                            text: (Math.round(bitrateSlider.effectiveValue) / 1000).toFixed(1) + " Mbps"
                            color: ThemeBackend.text
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: s(11)
                        }
                    }
                    VideoOptRow {
                        label: "FPS"
                        options: root.vidFpsChoices.map(f => String(f))
                        index: Math.max(0, root.vidFpsChoices.indexOf(root.vidFps))
                        onPicked: (i) => { root.vidFps = root.vidFpsChoices[i]; root.saveVideoPrefs() }
                    }
                }
            }

            Rectangle {
                id: micDropdown
                property bool showMenu: false
                property real itemHeight: s(40)
                property real requiredHeight: Audio.inputs.length === 0 ? s(44) : Math.min(s(220), Audio.inputs.length * itemHeight + s(12))

                width: s(280)
                height: showMenu ? requiredHeight : 0
                x: Math.max(s(8), Math.min(toolbar.width - width - s(8), toolbarRow.x + micAudioWrap.x + (micAudioWrap.width / 2) - (width / 2)))

                anchors.bottom: toolbar.fitsOutsideBottom ? undefined : parent.top
                anchors.bottomMargin: toolbar.fitsOutsideBottom ? 0 : s(4)
                anchors.top: toolbar.fitsOutsideBottom ? parent.bottom : undefined
                anchors.topMargin: toolbar.fitsOutsideBottom ? s(4) : 0

                color: ThemeBackend.liquidGlass ? Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity) : ThemeBackend.base
                radius: ThemeBackend.borderRadius
                z: 50
                opacity: showMenu ? 1.0 : 0.0
                clip: true

                Behavior on height { NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }
                Behavior on opacity { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                visible: opacity > 0

                WallpaperBlur {
                    z: -1
                    anchors.fill: parent
                    surfaceEnabled: ThemeBackend.liquidGlass
                    topLeftRadius: parent.radius
                    topRightRadius: parent.radius
                    bottomLeftRadius: parent.radius
                    bottomRightRadius: parent.radius
                }

                Text {
                    visible: Audio.inputs.length === 0
                    anchors.centerIn: parent
                    text: I18n.t("screenshot.no_microphones")
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: s(12)
                }

                ListView {
                    visible: Audio.inputs.length > 0
                    anchors.fill: parent; anchors.margins: s(6)
                    model: Audio.inputs
                    clip: true
                    spacing: s(2)
                    delegate: Rectangle {
                        width: ListView.view.width
                        height: micDropdown.itemHeight
                        radius: ThemeBackend.borderRadius
                        color: (micItemGlass.active || !maList.containsMouse) ? "transparent" : ThemeBackend.surface0

                        GlassFill {
                            id: micItemGlass
                            anchors.fill: parent
                            radius: parent.radius
                            allowed: maList.containsMouse
                            tintColor: ThemeBackend.text
                            tintAmount: 0.14
                            tintStrength: 1.0
                            press: 0.25
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: s(10)
                            anchors.rightMargin: s(10)
                            spacing: s(8)

                            Text {
                                text: "󰍬"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: s(15)
                                color: root.micDevice === modelData.name ? ThemeBackend.mauve : ThemeBackend.subtext0
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0

                                Text {
                                    text: (typeof Audio !== "undefined" && Audio.getNodeName) ? Audio.getNodeName(modelData) : (modelData.description || modelData.name)
                                    color: root.micDevice === modelData.name ? ThemeBackend.mauve : ThemeBackend.text
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(12)
                                    font.weight: Font.DemiBold
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    visible: text !== ""
                                    text: (typeof Audio !== "undefined" && Audio.getNodeSubDesc) ? Audio.getNodeSubDesc(modelData) : ""
                                    color: ThemeBackend.subtext0
                                    font.family: ThemeBackend.fontFamily
                                    font.pixelSize: s(10)
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }
                        }

                        MouseArea { 
                            id: maList
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.micDevice = modelData.name;
                                root.saveAudioPrefs();
                                micDropdown.showMenu = false;
                            } 
                        }
                    }
                }
            }

            component AudioControl: Item {
                id: audioCtrl
                property string iconOn: ""
                property string iconOff: ""
                property real volumeValue: 1.0
                property bool mutedValue: false
                property bool hasDropdown: false
                property bool sliderOpen: false
                property bool readOnly: false
                property real liveVolume: 0
                readonly property real displayVolume: audioCtrl.readOnly ? audioCtrl.liveVolume : audioCtrl.volumeValue

                signal volumeUpdate(real newVol)
                signal muteUpdate(bool newMute)
                signal dropdownClicked()
                signal toggleSlider()

                implicitHeight: s(36)
                implicitWidth: ctrlRow.width

                Row {
                    id: ctrlRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: s(4)

                    IconButton {
                        size: s(36)
                        cornerRadius: ThemeBackend.borderRadius
                        buttonIcon: audioCtrl.mutedValue ? audioCtrl.iconOff : audioCtrl.iconOn
                        iconFontSize: s(18)
                        accentColor: audioCtrl.sliderOpen ? ThemeBackend.surface1 : ThemeBackend.surface0
                        textColor: audioCtrl.mutedValue ? ThemeBackend.red : (audioCtrl.sliderOpen ? ThemeBackend.mauve : ThemeBackend.text)
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: audioCtrl.toggleSlider()
                        onRightClicked: audioCtrl.muteUpdate(!audioCtrl.mutedValue)
                    }

                    Item {
                        id: sliderBox
                        width: audioCtrl.sliderOpen ? s(134) : 0
                        height: s(36)
                        clip: true
                        opacity: audioCtrl.sliderOpen ? 1.0 : 0.0
                        visible: width > 0

                        Behavior on width {
                            enabled: root.animateChanges && !root.isRefreezing
                            NumberAnimation { duration: 600; easing.type: Easing.OutExpo }
                        }
                        Behavior on opacity {
                            enabled: root.animateChanges && !root.isRefreezing
                            NumberAnimation { duration: 500; easing.type: Easing.OutExpo }
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.RightButton
                            onClicked: audioCtrl.muteUpdate(!audioCtrl.mutedValue)
                        }

                        Draggable {
                            id: volSlider
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: s(4)
                            anchors.rightMargin: s(4)
                            height: s(18)
                            from: 0.0
                            to: 100.0
                            value: Math.round(audioCtrl.displayVolume * 100)
                            enabled: !audioCtrl.readOnly
                            stepSize: 1.0
                            backgroundColor: ThemeBackend.surface1
                            accentColor: audioCtrl.mutedValue ? ThemeBackend.surface2 : ThemeBackend.mauve
                            gradColor1: audioCtrl.mutedValue ? ThemeBackend.surface2 : ThemeBackend.mauve
                            gradColor2: audioCtrl.mutedValue ? ThemeBackend.surface2 : Qt.lighter(ThemeBackend.mauve, 1.05)
                            gradColor3: audioCtrl.mutedValue ? ThemeBackend.surface2 : Qt.lighter(ThemeBackend.mauve, 1.10)
                            cornerRadius: s(6)
                            handleSize: s(22)
                            handleColor: audioCtrl.mutedValue ? ThemeBackend.overlay0 : Qt.lighter(ThemeBackend.mauve, 1.15)
                            handleHoverColor: audioCtrl.mutedValue ? ThemeBackend.subtext0 : Qt.lighter(ThemeBackend.mauve, 1.3)
                            handleDragColor: audioCtrl.mutedValue ? ThemeBackend.text : Qt.lighter(ThemeBackend.mauve, 1.45)
                            handleBorderColor: Qt.rgba(0, 0, 0, 0.2)

                            Connections {
                                target: audioCtrl
                                function onDisplayVolumeChanged() {
                                    volSlider.value = Math.round(audioCtrl.displayVolume * 100);
                                }
                            }

                            onMoved: val => {
                                audioCtrl.volumeUpdate(val / 100.0);
                            }
                        }
                    }

                    IconButton {
                        visible: audioCtrl.hasDropdown
                        size: s(36)
                        cornerRadius: ThemeBackend.borderRadius
                        buttonIcon: toolbar.fitsOutsideBottom ? (micDropdown.showMenu ? "󰅃" : "󰅀") : (micDropdown.showMenu ? "󰅀" : "󰅃")
                        iconFontSize: s(16)
                        accentColor: micDropdown.showMenu ? ThemeBackend.surface1 : ThemeBackend.surface0
                        textColor: micDropdown.showMenu ? ThemeBackend.mauve : ThemeBackend.text
                        onClicked: audioCtrl.dropdownClicked()
                    }
                }
            }

            Row {
                id: toolbarRow
                anchors.top: parent.top
                anchors.topMargin: s(10)
                anchors.horizontalCenter: parent.horizontalCenter
                height: root.s(36)
                spacing: 0

                Item {
                    width: s(110) + s(6); height: parent.height

                    Switch {
                        id: modeSwitch
                        width: s(110)
                        height: s(36)
                        options: ["󰄄", ""]
                        currentIndex: root.isVideoMode ? 1 : 0
                        accentColor: ThemeBackend.mauve
                        baseColor: ThemeBackend.surface0
                        textColor: ThemeBackend.text
                        activeTextColor: ThemeBackend.crust
                        cornerRadius: ThemeBackend.borderRadius
                        fontPixelSize: s(16)

                        Connections {
                            target: root
                            function onIsVideoModeChanged() {
                                modeSwitch.currentIndex = root.isVideoMode ? 1 : 0;
                            }
                        }

                        onValueChanged: function(index, value) {
                            root.isVideoMode = (index === 1);
                        }
                        onToggled: function(index) {
                            root.isVideoMode = (index === 1);
                        }
                    }
                }

                AnimWrap {
                    id: backendWrap
                    isShown: root.isVideoMode; contentWidth: s(136)
                    Rectangle {
                        id: backendBtn
                        width: s(136)
                        height: s(36)
                        radius: ThemeBackend.borderRadius
                        color: backendBtnGlass.active ? "transparent" : (backendDropdown.showMenu ? ThemeBackend.surface1 : (backendMa.containsMouse ? ThemeBackend.surface1 : ThemeBackend.surface0))

                        GlassFill {
                            id: backendBtnGlass
                            anchors.fill: parent
                            radius: parent.radius
                            tintColor: ThemeBackend.surface1
                            tintAmount: 0.3
                            shadow: 1
                            press: backendDropdown.showMenu ? 0.6 : (backendMa.containsMouse ? 0.25 : 0)
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: s(10)
                            anchors.rightMargin: s(10)
                            spacing: s(6)

                            Text {
                                text: root.videoBackend === "wf-recorder" ? "󰕧" : "󰢮"
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: s(15)
                                color: ThemeBackend.mauve
                                verticalAlignment: Text.AlignVCenter
                            }

                            Text {
                                Layout.fillWidth: true
                                text: root.videoBackend === "wf-recorder" ? "WF-Recorder" : "GPU Recorder"
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: s(11)
                                font.weight: Font.DemiBold
                                color: ThemeBackend.text
                                elide: Text.ElideRight
                                verticalAlignment: Text.AlignVCenter
                            }

                            Text {
                                text: toolbar.fitsOutsideBottom ? (backendDropdown.showMenu ? "󰅃" : "󰅀") : (backendDropdown.showMenu ? "󰅀" : "󰅃")
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: s(13)
                                color: backendDropdown.showMenu ? ThemeBackend.mauve : ThemeBackend.subtext0
                                verticalAlignment: Text.AlignVCenter
                            }
                        }

                        MouseArea {
                            id: backendMa
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                micDropdown.showMenu = false;
                                videoOptsDropdown.showMenu = false;
                                backendDropdown.showMenu = !backendDropdown.showMenu;
                            }
                        }
                    }
                }

                AnimWrap {
                    id: deskAudioWrap
                    isShown: root.isVideoMode
                    contentWidth: deskAudio.sliderOpen ? s(174) : s(36)
                    AudioControl { 
                        id: deskAudio
                        anchors.fill: parent
                        iconOn: "󰓃"; iconOff: "󰓄"
                        volumeValue: root.deskVol; mutedValue: root.deskMute
                        readOnly: root.liveAudioLevels; liveVolume: root.deskLiveVol
                        onVolumeUpdate: (v) => { root.deskVol = v; root.saveAudioPrefs() }
                        onMuteUpdate: (m) => { root.deskMute = m; root.saveAudioPrefs() }
                        onToggleSlider: {
                            deskAudio.sliderOpen = !deskAudio.sliderOpen;
                        }
                    }
                }

                AnimWrap {
                    id: micAudioWrap
                    isShown: root.isVideoMode
                    contentWidth: micAudio.sliderOpen ? s(214) : s(76)
                    AudioControl { 
                        id: micAudio
                        anchors.fill: parent
                        iconOn: "󰍬"; iconOff: "󰍭"; hasDropdown: true
                        volumeValue: root.micVol; mutedValue: root.micMute
                        readOnly: root.liveAudioLevels; liveVolume: root.micLiveVol
                        onVolumeUpdate: (v) => { root.micVol = v; root.saveAudioPrefs() }
                        onMuteUpdate: (m) => { root.micMute = m; root.saveAudioPrefs() }
                        onToggleSlider: {
                            micAudio.sliderOpen = !micAudio.sliderOpen;
                        }
                        onDropdownClicked: { 
                            backendDropdown.showMenu = false;
                            videoOptsDropdown.showMenu = false;
                            micDropdown.showMenu = !micDropdown.showMenu;
                        }
                    }
                }

                AnimWrap {
                    id: videoOptsWrap
                    isShown: root.isVideoMode; contentWidth: s(36)
                    IconButton {
                        size: s(36); cornerRadius: ThemeBackend.borderRadius
                        buttonIcon: "󰒓"; iconFontSize: s(18)
                        accentColor: videoOptsDropdown.showMenu ? ThemeBackend.surface1 : ThemeBackend.surface0
                        textColor: videoOptsDropdown.showMenu ? ThemeBackend.mauve : ThemeBackend.text
                        onClicked: {
                            backendDropdown.showMenu = false;
                            micDropdown.showMenu = false;
                            videoOptsDropdown.showMenu = !videoOptsDropdown.showMenu;
                        }
                    }
                }

                AnimWrap {
                    isShown: !root.isVideoMode; contentWidth: s(36)
                    IconButton { size: s(36); cornerRadius: ThemeBackend.borderRadius; buttonIcon: "󰏫"; iconFontSize: s(18); accentColor: ThemeBackend.surface0; textColor: ThemeBackend.text; onClicked: root.executeCapture(true, false) }
                }

                AnimWrap {
                    isShown: !root.isVideoMode; contentWidth: s(36)
                    IconButton { size: s(36); cornerRadius: ThemeBackend.borderRadius; buttonIcon: "⿻"; iconFontSize: s(18); accentColor: ThemeBackend.surface0; textColor: ThemeBackend.text; onClicked: root.performQrScan() }
                }

                AnimWrap {
                    isShown: !root.isVideoMode; contentWidth: s(36)
                    IconButton { size: s(36); cornerRadius: ThemeBackend.borderRadius; buttonIcon: "󱄽"; iconFontSize: s(18); accentColor: ThemeBackend.surface0; textColor: ThemeBackend.text; onClicked: root.performOcr() }
                }

                AnimWrap {
                    isShown: !root.isVideoMode; contentWidth: s(36)
                    IconButton { size: s(36); cornerRadius: ThemeBackend.borderRadius; buttonIcon: "󰈋"; iconFontSize: s(18); accentColor: ThemeBackend.surface0; textColor: ThemeBackend.text; onClicked: root.enterColorPicker() }
                }

                AnimWrap {
                    isShown: !root.isVideoMode; contentWidth: s(36)
                    IconButton { size: s(36); cornerRadius: ThemeBackend.borderRadius; buttonIcon: root.isMaximized ? "" : ""; iconFontSize: s(18); accentColor: ThemeBackend.surface0; textColor: ThemeBackend.text; onClicked: root.toggleMaximize() }
                }

                Item {
                    width: s(36); height: parent.height
                    CloseButton { 
                        anchors.verticalCenter: parent.verticalCenter
                        size: s(36); cornerRadius: ThemeBackend.borderRadius; iconFontSize: s(18); accentColor: ThemeBackend.red; textColor: ThemeBackend.crust; onClicked: root.deactivate() 
                    }
                }
            }

            Item {
                id: captureSection
                anchors.bottom: parent.bottom
                anchors.bottomMargin: s(12)
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width
                height: s(56)
                z: 10

                Rectangle {
                    id: leftLineBase
                    height: s(4)
                    radius: s(2)
                    color: Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.1)
                    anchors.left: parent.left
                    anchors.leftMargin: s(24)
                    anchors.right: actionBtnContainer.left
                    anchors.rightMargin: s(16)
                    anchors.verticalCenter: parent.verticalCenter
                    clip: true

                    Rectangle {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: actionArea.containsMouse ? parent.width : 0
                        radius: s(2)
                        Behavior on width { enabled: root.animateChanges && !root.isRefreezing; NumberAnimation { duration: 500; easing.type: Easing.InOutExpo } }

                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: root.isVideoMode ? ThemeBackend.red : ThemeBackend.mauve }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }
                }

                Item {
                    id: actionBtnContainer
                    width: s(56)
                    height: width
                    anchors.centerIn: parent
                    z: 20

                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: "transparent"
                    }

                    Rectangle {
                        width: actionArea.pressed ? s(32) : (actionArea.containsMouse ? s(40) : s(36))
                        height: width
                        radius: width / 2
                        anchors.centerIn: parent
                        color: root.isVideoMode ? ThemeBackend.red : ThemeBackend.mauve
                        Behavior on color { enabled: root.animateChanges && !root.isRefreezing; ColorAnimation { duration: 250 } }
                        Behavior on width { enabled: root.animateChanges && !root.isRefreezing; NumberAnimation { duration: 400; easing.type: Easing.OutBack } }
                    }

                    MouseArea {
                        id: actionArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.executeCapture(false, root.isVideoMode)
                    }
                }

                Rectangle {
                    id: rightLineBase
                    height: s(4)
                    radius: s(2)
                    color: Qt.rgba(ThemeBackend.text.r, ThemeBackend.text.g, ThemeBackend.text.b, 0.1)
                    anchors.right: parent.right
                    anchors.rightMargin: s(24)
                    anchors.left: actionBtnContainer.right
                    anchors.leftMargin: s(16)
                    anchors.verticalCenter: parent.verticalCenter
                    clip: true

                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: actionArea.containsMouse ? parent.width : 0
                        radius: s(2)
                        Behavior on width { enabled: root.animateChanges && !root.isRefreezing; NumberAnimation { duration: 500; easing.type: Easing.InOutExpo } }

                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 1.0; color: root.isVideoMode ? ThemeBackend.red : ThemeBackend.mauve }
                        }
                    }
                }
            }
        }

        Repeater {
            model: qrModel
            delegate: Rectangle {
                id: qrPopupItem
                opacity: (root.showQrPopup && !root.isSelecting && !root.isRefreezing) ? 1.0 : 0.0

                x: model.qTargetX
                y: model.qTargetY + (model.fitsTop ? (1.0 - opacity) * s(15) : -(1.0 - opacity) * s(15))

                width: qrPopupLayout.implicitWidth + s(32)
                height: s(52)
                radius: ThemeBackend.borderRadius
                color: ThemeBackend.liquidGlass ? Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity) : ThemeBackend.base

                WallpaperBlur {
                    z: -1
                    anchors.fill: parent
                    surfaceEnabled: ThemeBackend.liquidGlass
                    topLeftRadius: parent.radius
                    topRightRadius: parent.radius
                    bottomLeftRadius: parent.radius
                    bottomRightRadius: parent.radius
                }

                property bool isHovered: maHover.containsMouse
                scale: isHovered ? 1.0 : model.qBaseScale
                z: isHovered ? 100 : (40 - index)
                transformOrigin: Item.Center

                Behavior on opacity { enabled: root.animateChanges && !root.isRefreezing; NumberAnimation { duration: 400; easing.type: Easing.OutQuart } }
                Behavior on scale { enabled: root.animateChanges && !root.isRefreezing; NumberAnimation { duration: 250; easing.type: Easing.OutQuart } }

                visible: opacity > 0

                MouseArea { id: maHover; anchors.fill: parent; hoverEnabled: true; acceptedButtons: Qt.NoButton }

                RowLayout {
                    id: qrPopupLayout
                    anchors.centerIn: parent
                    spacing: s(8)

                    Text {
                        text: model.qText
                        color: model.qSuccess ? ThemeBackend.text : ThemeBackend.red
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: s(13)
                        font.weight: Font.DemiBold
                        Layout.maximumWidth: s(400)
                        Layout.leftMargin: s(8)
                        elide: Text.ElideRight
                        wrapMode: Text.NoWrap
                    }

                    Rectangle { visible: model.qSuccess; width: s(2); Layout.fillHeight: true; Layout.topMargin: s(10); Layout.bottomMargin: s(10); color: ThemeBackend.surface0; radius: s(1) }

                    IconButton {
                        visible: model.qSuccess
                        size: s(36)
                        cornerRadius: ThemeBackend.borderRadius
                        buttonIcon: "󰆏"
                        iconFontSize: s(18)
                        accentColor: ThemeBackend.surface0
                        textColor: ThemeBackend.text
                        onClicked: {
                            Quickshell.execDetached(["bash", "-c", `echo -n '${model.qText.replace(/'/g, "'\\''")}' | wl-copy`]);
                            root.showQrPopup = false;
                        }
                    }

                    IconButton {
                        visible: model.qSuccess && (model.qText.startsWith("http://") || model.qText.startsWith("https://"))
                        size: s(36)
                        cornerRadius: ThemeBackend.borderRadius
                        buttonIcon: "󰌹"
                        iconFontSize: s(18)
                        accentColor: ThemeBackend.surface0
                        textColor: ThemeBackend.text
                        onClicked: {
                            AppMatcher.execDetached(["xdg-open", model.qText]);
                            root.deactivate();
                        }
                    }

                    Rectangle { width: s(2); Layout.fillHeight: true; Layout.topMargin: s(10); Layout.bottomMargin: s(10); color: ThemeBackend.surface0; radius: s(1) }
                    CloseButton { size: s(36); cornerRadius: ThemeBackend.borderRadius; iconFontSize: s(18); accentColor: ThemeBackend.red; textColor: ThemeBackend.crust; onClicked: root.showQrPopup = false }
                }
            }
        }

        ColorPickerOverlay {
            id: colorPickerOverlay
            anchors.fill: parent
            z: 60
            active: root.isColorPickerMode
            freezeImg: root.freezeImg
            imageWidth: freezeBackground.sourceSize.width
            imageHeight: freezeBackground.sourceSize.height
            initialX: root.hasSelection ? (root.selX + root.selW / 2) : (root.width / 2)
            initialY: root.hasSelection ? (root.selY + root.selH / 2) : (root.height / 2)
            animateChanges: root.animateChanges && !root.isRefreezing
            formatIndex: root.colorFormatIndex

            onFormatChanged: (idx) => {
                root.colorFormatIndex = idx;
                colorFormatFile.setText(idx + "\n");
            }

            onExited: {
                if (root.standaloneColorPicker) {
                    root.deactivate();
                } else {
                    root.isColorPickerMode = false;
                }
            }

            onColorPicked: (formatted, hex, rgb, hsl, r, g, b, keepOpen) => {
                root.handleColorPicked(formatted, hex, rgb, hsl, r, g, b, keepOpen);
            }
        }
    }

    FileView {
        id: qrReaderProcess
        path: Caching.getRunDir("screenshot") + "/qr_result"
        printErrors: false

        onLoaded: handleResult(text().trim())
        onLoadFailed: handleResult("")

        function handleResult(res) {
            if (!root.isScanningQr) return;
            root.isScanningQr = false;
            qrModel.clear();

            if (res === "") {
                qrModel.append({ 
                    qX: root.selX + (root.selW / 2), qY: root.selY + (root.selH / 2), qW: 0, qH: 0, 
                    qText: I18n.t("screenshot.qr_timeout"), qSuccess: false,
                    qTargetX: root.selX + (root.selW / 2) - s(100), qTargetY: root.selY + (root.selH / 2),
                    qBaseScale: 1.0, fitsTop: false 
                });
                root.isQrSuccess = false;
                root.showQrPopup = true;
                return;
            }

            let lines = res.split('\n');
            let anySuccess = false;
            let qrs = [];

            for (let i = 0; i < lines.length; i++) {
                let line = lines[i].trim();
                if (line === "") continue;
                let delimiterIdx = line.indexOf('|||');
                if (delimiterIdx === -1) continue;

                let coordStr = line.substring(0, delimiterIdx);
                let actualText = line.substring(delimiterIdx + 3).replace(/\\n/g, '\n').replace(/\\\\/g, '\\');
                let coords = coordStr.split(',');

                if (coords.length === 4 && !isNaN(parseInt(coords[0]))) {
                    let dpr = Screen.devicePixelRatio || 1.0;
                    let x = parseInt(coords[0]) / dpr;
                    let y = parseInt(coords[1]) / dpr;
                    let w = parseInt(coords[2]) / dpr;
                    let h = parseInt(coords[3]) / dpr;

                    let successState = !(actualText === "NOT_FOUND" || actualText.startsWith("ERROR:"));
                    if (successState) anySuccess = true;
                    let cleanText = successState ? actualText.replace(/^QR-Code:/, "") : (actualText === "NOT_FOUND" ? I18n.t("screenshot.qr_not_found") : actualText);

                    let estTextWidth = Math.min(s(400), cleanText.length * s(8.5));
                    let pw = estTextWidth + (successState ? s(140) : s(40)); 
                    let ph = s(52);
                    let absX = root.selX + x; 
                    let absY = root.selY + y;
                    let cx = absX + (w / 2);
                    let fitsTop = (absY - ph - s(15)) >= root.selY;
                    let idealX = cx - (pw / 2);
                    let targetX = Math.max(s(10), Math.min(root.width - pw - s(10), idealX));
                    let targetY = fitsTop ? (absY - ph - s(15)) : (absY + h + s(15));

                    qrs.push({ qX: absX, qY: absY, qW: w, qH: h, qText: cleanText, qSuccess: successState, pw: pw, ph: ph, targetX: targetX, targetY: targetY, cx: targetX + (pw / 2), cy: targetY + (ph / 2), scale: 1.0, fitsTop: fitsTop });
                }
            }

            for (let pass = 0; pass < 5; pass++) {
                for (let i = 0; i < qrs.length; i++) {
                    for (let j = i + 1; j < qrs.length; j++) {
                        let A = qrs[i]; let B = qrs[j];
                        let dx = Math.abs(A.cx - B.cx); let dy = Math.abs(A.cy - B.cy);
                        let req_x = (A.pw * A.scale + B.pw * B.scale) / 2 + s(10);
                        let req_y = (A.ph * A.scale + B.ph * B.scale) / 2 + s(10);

                        if (dx < req_x && dy < req_y) {
                            let factorX = dx > 0 ? (dx - s(10)) * 2 / (A.pw + B.pw) : 0;
                            let factorY = dy > 0 ? (dy - s(10)) * 2 / (A.ph + B.ph) : 0;
                            let maxFactor = Math.max(factorX, factorY);
                            maxFactor = Math.max(0.35, maxFactor); 
                            A.scale = Math.min(A.scale, maxFactor); B.scale = Math.min(B.scale, maxFactor);
                        }
                    }
                }
            }

            if (qrs.length === 0) {
                qrModel.append({ 
                    qX: root.selX + (root.selW / 2), qY: root.selY + (root.selH / 2), qW: 0, qH: 0, 
                    qText: I18n.t("screenshot.qr_not_found"), qSuccess: false,
                    qTargetX: root.selX + (root.selW / 2) - s(100), qTargetY: root.selY + (root.selH / 2),
                    qBaseScale: 1.0, fitsTop: false 
                });
            } else {
                for (let i = 0; i < qrs.length; i++) {
                    qrModel.append({ qX: qrs[i].qX, qY: qrs[i].qY, qW: qrs[i].qW, qH: qrs[i].qH, qText: qrs[i].qText, qSuccess: qrs[i].qSuccess, qTargetX: qrs[i].targetX, qTargetY: qrs[i].targetY, qBaseScale: qrs[i].scale, fitsTop: qrs[i].fitsTop });
                }
            }

            root.isQrSuccess = anySuccess;
            root.showQrPopup = true;
            Quickshell.execDetached(["rm", "-f", Caching.getRunDir("screenshot") + "/qr_result"]);
        }
    }

    Timer {
        id: qrWaitTimer
        interval: 1200
        repeat: false
        onTriggered: qrReaderProcess.reload()
    }

    function performQrScan() {
        Quickshell.execDetached(["rm", "-f", Caching.getRunDir("screenshot") + "/qr_result"]);
        root.isScanningQr = true; root.showQrPopup = false; qrModel.clear();
        let cmd = `bash ${Caching.serpantinumDir}/scripts/screenshot.sh --geometry "${root.geometryString}" --scan-qr`;
        cmd += root.frozenSourceArgs();
        Quickshell.execDetached(["bash", "-c", cmd]);
        qrWaitTimer.start();
    }   

    function enterColorPicker() {
        if (root.isVideoMode) return;
        micDropdown.showMenu = false;
        backendDropdown.showMenu = false;
        deskAudio.sliderOpen = false;
        micAudio.sliderOpen = false;
        root.showQrPopup = false;
        root.isScanningQr = false;
        qrWaitTimer.stop();
        if (root.freezeImg === "" || root.isRefreezing) {
            root.pendingColorPicker = true;
            if (!root.isRefreezing) {
                root.triggerRefreeze();
            }
            return;
        }
        root.isColorPickerMode = true;
    }

    function handleColorPicked(formatted, hex, rgb, hsl, r, g, b, keepOpen) {
        let args = [
            "bash",
            `${Caching.serpantinumDir}/scripts/screenshot.sh`,
            "--copy-color", formatted,
            "--color-hex", hex,
            "--color-rgb", rgb,
            "--color-hsl", hsl
        ];
        if (keepOpen) {
            args.push("--quiet");
        }
        Quickshell.execDetached(args);
        if (!keepOpen) {
            root.animateChanges = false;
            root.deactivate();
        }
    }

    function performOcr() {
        let cmd = `bash ${Caching.serpantinumDir}/scripts/screenshot.sh --geometry "${root.geometryString}" --ocr`;
        let useFrozen = root.frozenSourceArgs() !== "";
        if (useFrozen) {
            cmd += root.frozenSourceArgs();
            root.freezeImg = "";
        }
        root.animateChanges = false;
        if (useFrozen) {
            Quickshell.execDetached(["bash", "-c", cmd]);
        } else {
            captureTimer.pendingCmd = cmd;
            captureTimer.start();
        }
        root.deactivate();
    }

    Timer {
        id: captureTimer
        property string pendingCmd: ""
        interval: 200
        repeat: false
        onTriggered: {
            Quickshell.execDetached(["bash", "-c", pendingCmd]);
        }
    }

    function frozenSourceArgs() {
        if (root.freezeImg === "" || root.isVideoMode || root.isRefreezing) return "";
        let rect = `${Math.round(root.selX)},${Math.round(root.selY)} ${Math.round(root.selW)}x${Math.round(root.selH)}`;
        return ` --source "${root.freezeImg}" --crop "${rect}" --logical-size "${Math.round(root.width)}x${Math.round(root.height)}"`;
    }

    function executeCapture(openEditor, isRecord) {
        root.flushAudioPrefs();
        let cmd = `bash ${Caching.serpantinumDir}/scripts/screenshot.sh --geometry "${root.geometryString}"`;
        let useFrozen = !isRecord && root.frozenSourceArgs() !== "";
        if (useFrozen) {
            cmd += root.frozenSourceArgs();
            root.freezeImg = "";
        }
        if (isRecord) {
            if (root.targetMonitorName !== "") cmd += ` --monitor "${root.targetMonitorName}"`;
            cmd += " --record";
            cmd += ` --backend "${root.videoBackend}"`;
            cmd += ` --desk-vol ${root.deskVol} --desk-mute ${root.deskMute}`;
            cmd += ` --mic-vol ${root.micVol} --mic-mute ${root.micMute}`;
            if (root.micDevice !== "") cmd += ` --mic-dev "${root.micDevice}"`;
            cmd += ` --fps ${root.vidFps} --quality "${root.vidQuality}" --bitrate ${root.vidBitrate} --codec "${root.vidCodec}"`;
            cmd += ` --encoder "${root.vidEncoder}" --res ${root.vidRes} --bitrate-mode "${root.vidMode}"`;
        }
        if (openEditor) cmd += " --edit";

        root.animateChanges = false;
        if (useFrozen) {
            Quickshell.execDetached(["bash", "-c", cmd]);
        } else {
            captureTimer.pendingCmd = cmd;
            captureTimer.start();
        }
        root.deactivate();
    }
}
