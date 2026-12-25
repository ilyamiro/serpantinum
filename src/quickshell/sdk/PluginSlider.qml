import QtQuick
import "../"
import "../reusables"
import "SettingsBinding.js" as SettingsBinding

Draggable {
    id: root

    property var plugin: null
    property string settingKey: ""
    readonly property bool bound: plugin !== null && settingKey !== ""

    function load() {
        if (!bound || isDragging) return;
        const stored = plugin.setting(settingKey, defaultValue !== from ? defaultValue : undefined);
        value = Number(stored !== undefined ? stored : defaultValue);
    }

    function save() {
        if (bound) plugin.setSetting(settingKey, value);
    }

    implicitHeight: Math.round(Scaler.s(18))
    backgroundColor: ThemeBackend.surface1
    accentColor: ThemeBackend.mauve
    handleColor: ThemeBackend.text
    handleBorderColor: ThemeBackend.mantle

    onPluginChanged: load()
    onSettingKeyChanged: load()
    onMoved: function(val) {
        value = val;
        if (!isDragging) save();
    }
    onDragFinished: save()

    Component.onCompleted: {
        if (plugin === null) plugin = SettingsBinding.ancestorPlugin(root);
        load();
    }

    Connections {
        target: root.plugin
        ignoreUnknownSignals: true
        function onSettingsChanged() { root.load(); }
    }
}
