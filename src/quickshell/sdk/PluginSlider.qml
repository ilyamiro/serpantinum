import QtQuick
import "../"
import "../reusables"
import "SettingsBinding.js" as SettingsBinding

SliderProgress {
    id: root

    property var plugin: null
    property string settingKey: ""
    property real defaultValue: 0
    readonly property bool bound: plugin !== null && settingKey !== ""

    function load() {
        if (bound && !isDragging) value = Number(plugin.setting(settingKey, defaultValue));
    }

    function save() {
        if (bound) plugin.setSetting(settingKey, value);
    }

    implicitHeight: Math.round(Scaler.s(12))
    backgroundColor: ThemeBackend.surface1
    gradColor1: ThemeBackend.mauve

    onPluginChanged: load()
    onSettingKeyChanged: load()
    onMoved: {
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
