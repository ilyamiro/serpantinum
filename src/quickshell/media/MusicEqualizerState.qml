import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import "../"

MusicPlayerState {
    id: root

    readonly property var eqPresets: ({
        "Flat": [0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        "Bass": [5, 7, 5, 2, 1, 0, 0, 0, 1, 2],
        "Treble": [-2, -1, 0, 1, 2, 3, 4, 5, 6, 6],
        "Vocal": [-2, -1, 1, 3, 5, 5, 4, 2, 1, 0],
        "Pop": [2, 4, 2, 0, 1, 2, 4, 2, 1, 2],
        "Rock": [5, 4, 2, -1, -2, -1, 2, 4, 5, 6],
        "Jazz": [3, 3, 1, 1, 1, 1, 2, 1, 2, 3],
        "Classic": [0, 1, 2, 2, 2, 2, 1, 2, 3, 4]
    })

    readonly property var pluginPresets: PluginManager.additionsFor("music.preset")
    readonly property var pluginPreset: eqData && eqData.preset === "Custom"
        ? pluginPresets.find(entry => JSON.parse(entry.bands).every((gain, i) => Number(eqData["b" + (i + 1)]) === gain)) || null
        : null

    property var eqData: {
        "b1": 0, "b2": 0, "b3": 0, "b4": 0, "b5": 0,
        "b6": 0, "b7": 0, "b8": 0, "b9": 0, "b10": 0,
        "preset": "Flat", "pending": false, "balance": 0,
        "mono": false, "swap": false, "dynamics": "off", "dyneq": false
    }

    property var savedEqData: ({
        "b1": 0, "b2": 0, "b3": 0, "b4": 0, "b5": 0,
        "b6": 0, "b7": 0, "b8": 0, "b9": 0, "b10": 0,
        "preset": "Flat", "pending": false, "balance": 0,
        "mono": false, "swap": false, "dynamics": "off", "dyneq": false
    })

    property bool audioTestRunning: false

    Timer {
        id: audioTestTimer
        interval: 3200
        repeat: false
        onTriggered: root.audioTestRunning = false
    }

    function restoreLastSavedEqualizer() {
        if (!root.savedEqData) return;
        var wasPending = root.eqData && root.eqData.pending;
        var needsRestore = wasPending;
        if (!needsRestore && root.eqData) {
            for (var i = 1; i <= 10; i++) {
                if (root.eqData["b" + i] !== root.savedEqData["b" + i]) {
                    needsRestore = true;
                    break;
                }
            }
        }
        var restored = Object.assign({}, root.savedEqData);
        restored.pending = false;
        root.eqData = restored;
        if (needsRestore) {
            root.lastEqUpdate = Date.now();
            if (root.savedEqData.preset && root.savedEqData.preset !== "Custom") {
                root.execEq(["preset", String(root.savedEqData.preset)]);
            } else {
                var args = ["set_bands"];
                for (var b = 1; b <= 10; b++) {
                    args.push(String(root.savedEqData["b" + b] !== undefined ? root.savedEqData["b" + b] : 0));
                }
                root.execEq(args);
            }
        }
    }

    property color eqAccentColor: Festive.decorations ? Festive.green : (ThemeBackend.mauve || "#cba6f7")
    property string accumulatedEqOut: ""
    property real lastEqUpdate: 0

    property real eqLightningProgress: 0.0
    property real eqLightningFade: 1.0

    SequentialAnimation {
        id: eqLightningAnim
        running: false
        ScriptAction { script: { root.eqLightningFade = 0.0; root.eqLightningProgress = 0.0; } }
        NumberAnimation {
            target: root; property: "eqLightningProgress";
            from: 0.0; to: 10.0;
            duration: 650;
            easing.type: Easing.OutSine
        }
        PauseAnimation { duration: 150 }
        NumberAnimation {
            target: root; property: "eqLightningFade";
            from: 0.0; to: 1.0;
            duration: 800;
            easing.type: Easing.OutQuad
        }
        ScriptAction { script: { root.eqLightningProgress = 0.0; } }
    }

    function triggerEqLightning() {
        Sounds.playSfx("musicpopup/swoosh.wav", 0.75);
        eqLightningAnim.restart();
    }

    function execEq(args) {
        var cmd = [Caching.qsDir + "/media/equalizer.sh"];
        for (var i = 0; i < args.length; i++) cmd.push(String(args[i]));
        Quickshell.execDetached(cmd);
    }

    function applyPresetOptimistically(presetName) {
        root.applyBands(root.eqPresets[presetName], presetName, ["preset", presetName]);
    }

    function applyPluginPreset(entry) {
        var vals = JSON.parse(entry.bands);
        root.applyBands(vals, "Custom", ["set_bands"].concat(vals));
    }

    function applyBands(vals, presetName, command) {
        if (vals) {
            var temp = Object.assign({}, root.eqData);
            for (var i = 0; i < 10; i++) {
                temp["b" + (i + 1)] = vals[i];
            }
            temp.preset = presetName;
            temp.pending = false;
            root.eqData = temp;
            root.savedEqData = Object.assign({}, temp);

            root.lastEqUpdate = Date.now();

            root.triggerEqLightning();
            root.execEq(command);
        }
    }

    function setBalance(value) {
        var clamped = Math.max(-1.0, Math.min(1.0, Number(value)));
        if (isNaN(clamped)) return;

        var temp = Object.assign({}, root.eqData);
        temp.balance = Math.round(clamped * 100) / 100;
        root.eqData = temp;
        root.savedEqData = Object.assign({}, temp);
        root.lastEqUpdate = Date.now();
        root.execEq(["set_balance", String(temp.balance)]);
    }

    function setAudioFlag(name, value) {
        if (name !== "mono" && name !== "swap" && name !== "dyneq") return;
        var temp = Object.assign({}, root.eqData);
        temp[name] = value === true;
        root.eqData = temp;
        root.savedEqData = Object.assign({}, temp);
        root.lastEqUpdate = Date.now();
        root.execEq(["set_" + name, temp[name] ? "true" : "false"]);
    }

    function setDynamics(value) {
        if (["off", "balanced", "night"].indexOf(value) < 0) return;
        var temp = Object.assign({}, root.eqData);
        temp.dynamics = value;
        root.eqData = temp;
        root.savedEqData = Object.assign({}, temp);
        root.lastEqUpdate = Date.now();
        root.execEq(["set_dynamics", value]);
    }

    function resetAudio() {
        var temp = Object.assign({}, root.eqData);
        temp.balance = 0;
        temp.mono = false;
        temp.swap = false;
        temp.dynamics = "off";
        root.eqData = temp;
        root.savedEqData = Object.assign({}, temp);
        root.audioTestRunning = false;
        audioTestTimer.stop();
        root.lastEqUpdate = Date.now();
        root.execEq(["reset_audio"]);
    }

    function toggleAudioTest() {
        if (root.audioTestRunning) {
            root.execEq(["stop_test"]);
            root.audioTestRunning = false;
            audioTestTimer.stop();
        } else {
            root.execEq(["test"]);
            root.audioTestRunning = true;
            audioTestTimer.restart();
        }
    }

    property bool eqInitDone: false

    function applyEqState(text) {
        var outStr = text ? text.trim() : "";
        if (outStr.length === 0) return;

        var sinceLocal = Date.now() - root.lastEqUpdate;
        if (sinceLocal < 2000) {
            eqResyncTimer.interval = 2000 - sinceLocal;
            eqResyncTimer.restart();
            return;
        }

        try {
            var parsed = JSON.parse(outStr);
            root.eqData = parsed;
            if (!parsed.pending) {
                root.savedEqData = Object.assign({}, parsed);
            }
        } catch (e) { console.warn("MusicEqualizerState: parsing equalizer state failed", e); }
    }

    FileView {
        id: eqStateFile
        path: Caching.runDir + "/music/eq_state.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.applyEqState(text())
        onLoadFailed: {
            if (!root.eqInitDone && !eqInitProc.running) {
                root.eqInitDone = true;
                eqInitProc.running = true;
            }
        }
    }

    Timer {
        id: eqResyncTimer
        repeat: false
        onTriggered: eqStateFile.reload()
    }

    Process {
        id: eqInitProc
        running: false
        command: [Caching.qsDir + "/media/equalizer.sh", "get"]
        onExited: eqStateFile.reload()
    }
}
