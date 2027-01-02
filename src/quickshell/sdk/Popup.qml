import QtQuick

Item {
    id: root

    property var plugin: null
    property string popupId: ""
    property bool shown: false

    function close() {
        if (plugin) plugin.popups.close(popupId);
    }
}
