import QtQuick
import "../../"
import "../../lock/redactor"

Item {
    id: stage

    property string mode: ""
    property var queue: []
    property var captured: []
    property string dir: ""
    property string presetId: ""
    property var onDone: null

    readonly property bool busy: stage.onDone !== null
    QtObject {
        id: previewCtx

        readonly property string currentUser: I18n.t("lock.default_user")
        readonly property string faceIconPath: ""
        readonly property bool backdropSettled: true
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

    function capture(dir, id, width, height, onDone) {
        if (stage.busy || width <= 0 || height <= 0) {
            onDone([]);
            return;
        }
        stage.width = width;
        stage.height = height;
        stage.dir = dir;
        stage.presetId = id;
        stage.captured = [];
        stage.queue = [{ mode: "screen", key: "lockscreen" }, { mode: "panel", key: "lockpanel" }];
        stage.onDone = onDone;
        stage.next();
    }

    function next() {
        if (stage.queue.length === 0) {
            let done = stage.onDone;
            let result = stage.captured;
            stage.mode = "";
            stage.onDone = null;
            done(result);
            return;
        }
        stage.mode = stage.queue[0].mode;
        settleTimer.restart();
    }

    function grab() {
        let step = stage.queue[0];
        stage.queue = stage.queue.slice(1);
        let file = stage.presetId + "_" + step.key + ".png";
        let started = content.grabToImage(function(result) {
            if (result.saveToFile(stage.dir + "/" + file)) stage.captured = stage.captured.concat([{ key: step.key, file: file }]);
            stage.next();
        });
        if (!started) stage.next();
    }

    Timer {
        id: settleTimer
        interval: 600
        onTriggered: stage.grab()
    }

    Item {
        id: content
        anchors.fill: parent

        Item {
            width: LockLayoutStore.refW
            height: LockLayoutStore.refH
            anchors.centerIn: parent
            scale: stage.fit

            Loader {
                anchors.fill: parent
                active: stage.mode === "screen"
                sourceComponent: LockLayoutView {
                    scope: "screen"
                    ctx: previewCtx
                }
            }

            Loader {
                anchors.fill: parent
                active: stage.mode === "panel"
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
                        }
                    }
                }
            }
        }
    }
}
