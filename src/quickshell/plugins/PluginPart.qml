import QtQuick

Loader {
    id: root

    property var entry: null
    property bool shown: false
    property bool wanted: true

    function sync() {
        if (!wanted || !entry || source.toString() !== "") return;
        setSource(entry.url, {
            "plugin": entry.context,
            "additionId": entry.id,
            "active": Qt.binding(() => root.shown)
        });
    }

    visible: status === Loader.Ready

    onWantedChanged: sync()
    Component.onCompleted: sync()
}
