import QtQuick
import Quickshell.Io

Item {
    id: root
    visible: false

    property string path: ""
    property bool watchChanges: false
    property bool printErrors: false
    property bool preload: true
    property string lastWrittenText: ""
    property string _lastSyncedText: ""
    property bool _inCallback: false
    property string _pendingWriteText: ""
    property bool _hasPendingWrite: false
    property bool _pendingReload: false
    property var loadedHandler: null

    signal loaded(string json)
    signal loadFailed()

    onPathChanged: {
        lastWrittenText = "";
        _lastSyncedText = "";
        _pendingWriteText = "";
        _hasPendingWrite = false;
        _pendingReload = false;
    }

    function _flushPending() {
        if (!root.path) {
            _pendingWriteText = "";
            _hasPendingWrite = false;
            _pendingReload = false;
            return;
        }
        if (_hasPendingWrite) {
            let textOut = _pendingWriteText;
            _pendingWriteText = "";
            _hasPendingWrite = false;
            _pendingReload = false;
            let trimmed = textOut.trim();
            if (trimmed === root._lastSyncedText) return;
            root.lastWrittenText = trimmed;
            root._lastSyncedText = trimmed;
            fileView.setText(textOut);
            return;
        }
        if (_pendingReload) {
            _pendingReload = false;
            fileView.reload();
        }
    }

    function reload() {
        if (!root.path) return;
        if (_inCallback) {
            _pendingReload = true;
            Qt.callLater(root._flushPending);
            return;
        }
        fileView.reload();
    }

    function save(obj) {
        if (!root.path) return;
        let payload = JSON.stringify(obj);
        if (payload === undefined) return;
        let trimmed = payload.trim();
        let textOut = payload + "\n";
        if (_inCallback || _hasPendingWrite) {
            if (trimmed === root._lastSyncedText) {
                _pendingWriteText = "";
                _hasPendingWrite = false;
                return;
            }
            _pendingWriteText = textOut;
            _hasPendingWrite = true;
            Qt.callLater(root._flushPending);
            return;
        }
        if (trimmed === root._lastSyncedText) return;
        root.lastWrittenText = trimmed;
        root._lastSyncedText = trimmed;
        fileView.setText(textOut);
    }

    FileView {
        id: brokenCopy
        path: root.path + ".broken"
        preload: false
        printErrors: false
    }

    FileView {
        id: fileView
        path: root.path
        watchChanges: root.watchChanges
        printErrors: root.printErrors
        preload: root.preload
        atomicWrites: true
        onFileChanged: {
            if (!root.path) return;
            root._pendingReload = true;
            Qt.callLater(root._flushPending);
        }
        onLoaded: {
            let raw = typeof text === "function" ? text() : text;
            let trimmed = raw ? String(raw).trim() : "";
            if (root.lastWrittenText !== "" && trimmed === root.lastWrittenText) {
                root._lastSyncedText = trimmed;
                return;
            }
            root.lastWrittenText = "";
            root._inCallback = true;
            try {
                if (trimmed === "") {
                    root._lastSyncedText = "";
                    if (typeof root.loadedHandler === "function") {
                        root.loadedHandler(null);
                    } else {
                        root.loaded("null");
                    }
                } else {
                    let parsed;
                    let ok = true;
                    try {
                        parsed = JSON.parse(trimmed);
                    } catch (e) {
                        ok = false;
                        brokenCopy.setText(raw);
                    }
                    if (ok) {
                        root._lastSyncedText = trimmed;
                        if (typeof root.loadedHandler === "function") {
                            root.loadedHandler(parsed);
                        } else {
                            root.loaded(trimmed);
                        }
                    } else {
                        root._lastSyncedText = "";
                        root.loadFailed();
                    }
                }
            } finally {
                root._inCallback = false;
            }
        }
        onLoadFailed: {
            root.lastWrittenText = "";
            root._lastSyncedText = "";
            root._inCallback = true;
            try {
                root.loadFailed();
            } finally {
                root._inCallback = false;
            }
        }
    }
}
