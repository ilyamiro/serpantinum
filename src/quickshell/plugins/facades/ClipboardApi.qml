import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

QtObject {
    id: root

    property Component fetcher: Component {
        Process {
            id: proc
            property var callback: null
            stdout: StdioCollector {
                id: collector
            }
            onExited: (code) => {
                let items = null;
                if (code === 0) {
                    try { items = JSON.parse(collector.text.trim()); } catch (e) { items = null; }
                }
                if (proc.callback) proc.callback(items);
                proc.destroy();
            }
        }
    }

    function list(offset, limit, cb) {
        let proc = fetcher.createObject(root, { callback: cb });
        proc.command = [Caching.coreBinary, "clipboard", "list", String(Number(offset) || 0), String(Number(limit) || 20), "--cache-dir", Caching.getCacheDir("clipboard")];
        proc.running = true;
    }

    function copy(text) {
        Quickshell.execDetached(["wl-copy", "--", String(text)]);
    }
}
