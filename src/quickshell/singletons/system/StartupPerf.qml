pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

Item {
    id: root

    readonly property string stateDir: Caching.stateDir
    readonly property string path: stateDir ? (stateDir + "/startup.json") : ""

    property var marks: ({})
    property bool ready: false

    JsonStateFile {
        id: stateFile
        path: root.path
        watchChanges: false
        printErrors: false
        preload: false
    }

    function mark(name, value) {
        if (!name) return;
        let t = value !== undefined ? value : Date.now();
        let m = Object.assign({}, root.marks);
        m[name] = t;
        root.marks = m;
        root.save();
    }

    function save() {
        if (!root.path) return;
        stateFile.save(root.marks);
    }

    function flush() {
        stateFile.save(root.marks);
        root.ready = true;
    }

    Component.onCompleted: {
        root.mark("qmlStart");
    }
}
