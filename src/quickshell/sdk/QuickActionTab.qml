import QtQuick

Item {
    id: root

    property var plugin: null
    property string tabId: ""
    property bool active: false

    readonly property bool hasInputFocus: {
        let item = Window.activeFocusItem;
        if (!item || item.cursorPosition === undefined) return false;
        while (item && item !== root) item = item.parent;
        return item === root;
    }
}
