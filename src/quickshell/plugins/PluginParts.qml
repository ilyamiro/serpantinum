import QtQuick
import "../"

Item {
    id: root

    required property string place
    property bool shown: false
    property var ready: []

    function sync() {
        let list = [];
        for (let i = 0; i < parts.count; i++) {
            let part = parts.itemAt(i);
            if (part && part.status === Loader.Ready) list.push(part);
        }
        ready = list;
    }

    visible: false

    Repeater {
        id: parts
        model: PluginManager.additionsFor(root.place)
        onItemAdded: root.sync()
        onItemRemoved: (index, item) => { root.ready = root.ready.filter(part => part !== item); }

        PluginPart {
            required property var modelData

            entry: modelData
            shown: root.shown
        }
    }
}
