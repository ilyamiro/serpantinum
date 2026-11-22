import QtQuick

Item {
    id: root

    property var plugin: null
    property string providerId: ""

    signal resultsReady(string text, var items)

    function query(text) {
        return [];
    }

    function publish(text, items) {
        resultsReady(text, items);
    }

    function activate(item) {
        return true;
    }

    visible: false
}
