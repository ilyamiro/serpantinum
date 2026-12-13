pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

Item {
    id: root

    readonly property string release: "2.7.3"

    readonly property string helperScript: Caching.serpantinumDir + "/scripts/whats_new.sh"

    property bool isOpen: false
    property string previousVersion: ""
    property string currentVersion: root.release
    property bool _forceOpen: false
    property bool dryRun: false

    function show(previous, current) {
        root.dryRun = false;
        root.open(previous, current);
    }

    function open(previous, current) {
        root.previousVersion = previous || "";
        root.currentVersion = current || root.release;
        root.isOpen = true;
    }

    function dismiss() {
        if (!root.isOpen) return;
        root.isOpen = false;
        if (!root.dryRun) root.markSeen();
        root.dryRun = false;
    }

    function markSeen() {
        Quickshell.execDetached(["bash", root.helperScript, "--mark", root.release]);
    }

    function versionAtLeast(a, b) {
        let pa = String(a || "").replace(/^v/, "").split(".").map(x => parseInt(x, 10) || 0);
        let pb = String(b || "").replace(/^v/, "").split(".").map(x => parseInt(x, 10) || 0);
        let len = Math.max(pa.length, pb.length);
        for (let i = 0; i < len; i++) {
            let va = i < pa.length ? pa[i] : 0;
            let vb = i < pb.length ? pb[i] : 0;
            if (va !== vb) return va > vb;
        }
        return true;
    }

    function check(force) {
        root._forceOpen = force;
        if (force || seenFileView.path === "") {
            checkProcess.running = true;
            return;
        }
        seenFileView.reload();
        seenFileView.text();
    }

    Connections {
        target: FirstLaunch
        function onFirstLaunchStarted() {
            root.markSeen();
        }
        function onFirstLaunchSkipped() {
            root.check(false);
        }
    }

    Timer {
        id: showDelayTimer
        property string previous: ""
        property string current: ""
        interval: 1200
        repeat: false
        onTriggered: root.show(previous, current)
    }

    FileView {
        id: seenFileView
        path: (typeof Caching !== "undefined" && Caching.stateDir) ? (Caching.stateDir + "/whats_new.seen") : ""
        preload: false
        printErrors: false
        onLoaded: {
            let raw = typeof text === "function" ? text() : text;
            let seen = raw ? raw.trim() : "";
            if (seen !== "" && root.versionAtLeast(seen, root.release)) return;
            checkProcess.running = true;
        }
        onLoadFailed: checkProcess.running = true
    }

    Process {
        id: checkProcess
        running: false
        command: ["bash", root.helperScript, "--check", root.release]
        stdout: StdioCollector {
            onStreamFinished: {
                let parts = this.text.trim().split("|");
                let previous = parts.length > 1 ? parts[1] : "";
                let current = parts.length > 2 ? parts[2] : "";
                if (root._forceOpen) {
                    root.show(previous, current);
                } else if (parts[0] === "SHOW") {
                    showDelayTimer.previous = previous;
                    showDelayTimer.current = current;
                    showDelayTimer.start();
                }
            }
        }
    }

    IpcHandler {
        target: "whatsnew"

        function open(): bool {
            root.check(true);
            return true;
        }

        function preview(from: string, to: string): bool {
            root.show(from, to);
            return true;
        }

        function dryRun(): bool {
            root.dryRun = true;
            root.open(root.previousVersion, root.release);
            return true;
        }

        function reset(): bool {
            Quickshell.execDetached(["bash", root.helperScript, "--reset"]);
            return true;
        }
    }
}
