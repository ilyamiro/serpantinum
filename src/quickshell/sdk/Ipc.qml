import QtQuick

Item {
    id: root

    property var plugin: parent && parent.plugin !== undefined ? parent.plugin : null
    property bool registered: false

    function registerSelf() {
        if (registered || !plugin) return;
        registered = true;
        plugin.registerIpc(root);
    }

    visible: false

    onPluginChanged: registerSelf()
    Component.onCompleted: registerSelf()
    Component.onDestruction: {
        if (registered && plugin) plugin.unregisterIpc(root);
    }
}
