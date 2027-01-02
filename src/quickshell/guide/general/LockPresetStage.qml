import QtQuick
import "../../"
import "../../lock/redactor"

Item {
    id: stage

    property bool capturing: false
    property bool grabbing: false
    property var jobs: []
    property var captured: []
    property string dir: ""
    property string presetId: ""
    property var onDone: null
    property int generation: 0
    property int settledFrames: 0
    property real waitedMs: 0
    readonly property int maxCaptureWidth: 1600

    readonly property bool busy: stage.capturing || stage.onDone !== null
    QtObject {
        id: previewCtx

        readonly property string currentUser: I18n.t("lock.default_user")
        readonly property string faceIconPath: ""
        readonly property bool backdropSettled: true
        readonly property bool skipIntroAnim: true
        readonly property bool isPlayingIntro: false
        readonly property bool isUnlocking: false
        property bool inputActive: true
        property bool powerMenuOpen: false
        readonly property var surface: ({ screen: null })

        readonly property QtObject rootLock: QtObject {
            readonly property bool locked: true
        }

        readonly property QtObject root: QtObject {
            readonly property bool isDesktop: false
            readonly property bool fingerprintAvailable: LockLayoutStore.fingerprintSupported
            readonly property int fingerprintMaxAttempts: 5
        }

        readonly property QtObject lockUI: QtObject {
            property bool failed: false
            property bool authenticating: false
            property bool lockedOut: false
            property string passwordText: ""
            property string statusText: I18n.t("lock.status.locked")
            readonly property int fpFailures: 0
            readonly property string fpState: "ready"
            readonly property string fpLabel: I18n.t("lock.fingerprint.ready")

            function submitPassword(text) {}
        }

        readonly property QtObject idleTimer: QtObject {
            function restart() {}
        }

        function restoreFocus() {}
    }
    readonly property real fit: Math.min(width / LockLayoutStore.refW, height / LockLayoutStore.refH)
    readonly property real panelLeft: LockLayoutStore.panelX >= 0 ? LockLayoutStore.panelX : (LockLayoutStore.refW - LockLayoutStore.panelW) / 2
    readonly property real panelTop: LockLayoutStore.panelY >= 0 ? LockLayoutStore.panelY : (LockLayoutStore.refH - LockLayoutStore.panelH) / 2

    function grabSize() {
        let scale = stage.width > stage.maxCaptureWidth ? (stage.maxCaptureWidth / stage.width) : 1.0;
        return Qt.size(Math.max(1, Math.round(stage.width * scale)), Math.max(1, Math.round(stage.height * scale)));
    }

    function subtreeReady(item) {
        if (!item) return true;
        if (item.status !== undefined && item.active !== undefined && item.source !== undefined) {
            if (item.active && (item.status === Loader.Loading || (item.status === Loader.Null && (String(item.source || "") !== "" || item.sourceComponent !== null)))) return false;
        } else if (item.status !== undefined && item.source !== undefined && item.fillMode !== undefined) {
            if (item.status === Image.Loading) return false;
        }
        if (item.scaled === true && item.refW !== undefined && item.refW <= 0) return false;
        let res = item.resources;
        for (let i = 0; res && i < res.length; i++) {
            let r = res[i];
            if (r && r.status === FontLoader.Loading && r.source !== undefined) return false;
        }
        let kids = item.children;
        for (let i = 0; kids && i < kids.length; i++) {
            if (!stage.subtreeReady(kids[i])) return false;
        }
        return true;
    }

    function loadingFaces(item) {
        if (item.sourceComponent !== undefined && item.status === Loader.Loading) return true;
        return Array.from(item.children).some(stage.loadingFaces);
    }

    function capture(dir, id, width, height, onDone) {
        if (width <= 0 || height <= 0) {
            if (onDone) onDone([], false);
            return;
        }
        let replaced = [];
        let kept = [];
        for (let i = 0; i < stage.jobs.length; i++) {
            if (stage.jobs[i].id === id) replaced.push(stage.jobs[i]);
            else kept.push(stage.jobs[i]);
        }
        kept.push({ dir: dir, id: id, width: width, height: height, onDone: onDone || null });
        stage.jobs = kept;
        for (let i = 0; i < replaced.length; i++) {
            if (replaced[i].onDone) replaced[i].onDone([], true);
        }
        if (!stage.busy) stage.startNext();
    }

    function cancel(id) {
        let cancelled = [];
        let kept = [];
        for (let i = 0; i < stage.jobs.length; i++) {
            if (stage.jobs[i].id === id) cancelled.push(stage.jobs[i]);
            else kept.push(stage.jobs[i]);
        }
        stage.jobs = kept;
        for (let i = 0; i < cancelled.length; i++) {
            if (cancelled[i].onDone) cancelled[i].onDone([], true);
        }
        if (stage.presetId !== id) return;
        stage.generation++;
        stage.capturing = false;
        stage.grabbing = false;
        stage.presetId = "";
        let done = stage.onDone;
        stage.onDone = null;
        if (done) done([], true);
        Qt.callLater(stage.startNext);
    }

    function startNext() {
        if (stage.busy || stage.jobs.length === 0) return;
        let job = stage.jobs[0];
        stage.jobs = stage.jobs.slice(1);
        stage.generation++;
        stage.width = job.width;
        stage.height = job.height;
        stage.dir = job.dir;
        stage.presetId = job.id;
        stage.onDone = job.onDone;
        stage.captured = [];
        stage.settledFrames = 0;
        stage.waitedMs = 0;
        stage.grabbing = false;
        stage.capturing = true;
    }

    function finishCurrent(gen) {
        if (gen !== stage.generation) return;
        let done = stage.onDone;
        let result = stage.captured;
        stage.capturing = false;
        stage.grabbing = false;
        stage.presetId = "";
        stage.onDone = null;
        if (done) done(result, false);
        Qt.callLater(stage.startNext);
    }

    function grabStep(gen, targetItem, key, nextStep) {
        if (gen !== stage.generation) return;
        let file = stage.presetId + "_" + key + ".png";
        let targetPath = stage.dir + "/" + file;
        let started = targetItem.grabToImage(function(result) {
            if (gen !== stage.generation) return;
            if (result.saveToFile(targetPath)) {
                stage.captured = stage.captured.concat([{ key: key, file: file }]);
            }
            Qt.callLater(nextStep);
        }, stage.grabSize());
        if (!started) Qt.callLater(nextStep);
    }

    function beginGrabs() {
        let gen = stage.generation;
        stage.grabbing = true;
        stage.grabStep(gen, screenContent, "lockscreen", function() {
            stage.grabStep(gen, panelContent, "lockpanel", function() {
                stage.finishCurrent(gen);
            });
        });
    }

    FrameAnimation {
        id: settleWatch
        running: stage.capturing && !stage.grabbing
        onTriggered: {
            stage.waitedMs += frameTime * 1000;
            let ready = (screenLoader.status === Loader.Ready || screenLoader.status === Loader.Error)
                && (panelLoader.status === Loader.Ready || panelLoader.status === Loader.Error)
                && stage.subtreeReady(screenContent)
                && stage.subtreeReady(panelContent);
            if (ready) stage.settledFrames++;
            else stage.settledFrames = 0;
            if (stage.settledFrames >= 3 || (stage.waitedMs >= 1500 && !stage.loadingFaces(screenContent) && !stage.loadingFaces(panelContent))) {
                stage.beginGrabs();
            }
        }
    }

    Item {
        id: screenContent
        anchors.fill: parent

        Item {
            width: LockLayoutStore.refW
            height: LockLayoutStore.refH
            anchors.centerIn: parent
            scale: stage.fit

            Loader {
                id: screenLoader
                anchors.fill: parent
                asynchronous: true
                active: stage.capturing
                sourceComponent: LockLayoutView {
                    scope: "screen"
                    ctx: previewCtx
                    asyncFaces: true
                }
            }
        }
    }

    Item {
        id: panelContent
        anchors.fill: parent

        Item {
            width: LockLayoutStore.refW
            height: LockLayoutStore.refH
            anchors.centerIn: parent
            scale: stage.fit

            Loader {
                id: panelLoader
                anchors.fill: parent
                asynchronous: true
                active: stage.capturing
                sourceComponent: Item {
                    Rectangle {
                        x: stage.panelLeft
                        y: stage.panelTop + Scaler.s(1.5)
                        width: LockLayoutStore.panelW
                        height: LockLayoutStore.panelH
                        radius: ThemeBackend.borderRadius * 1.5
                        color: Qt.rgba(0, 0, 0, 0.14 * LockLayoutStore.panelOpacity)
                    }

                    Rectangle {
                        x: stage.panelLeft
                        y: stage.panelTop
                        width: LockLayoutStore.panelW
                        height: LockLayoutStore.panelH
                        radius: ThemeBackend.borderRadius * 1.5
                        color: Qt.alpha(ThemeBackend.surface0, ThemeBackend.elementOpacity * LockLayoutStore.panelOpacity)
                        clip: true

                        LockLayoutView {
                            anchors.fill: parent
                            scope: "panel"
                            ctx: previewCtx
                            asyncFaces: true
                        }
                    }
                }
            }
        }
    }
}
