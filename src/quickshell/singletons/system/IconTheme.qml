pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../../"

Singleton {
    id: root

    property string name: ""
    property var index: null

    function use(theme) {
        name = String(theme || "");
        if (name === "") index = null;
        else reader.exec(["python3", "-I", Caching.serpantinumDir + "/scripts/theming/icon_paths.py", name]);
    }

    function resolve(icon) {
        if (!index || icon.startsWith("/")) return icon;
        for (let part = icon; part !== ""; part = part.substring(0, part.lastIndexOf("-"))) {
            let place = index.icons[part];
            if (typeof place === "number") return index.places[place][0] + part + index.places[place][1];
        }
        return icon;
    }

    Process {
        id: reader

        stdout: StdioCollector {
            onStreamFinished: {
                if (text === "") return;
                let found = JSON.parse(text);
                if (found.theme === root.name) root.index = found;
            }
        }
    }
}
