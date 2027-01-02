import QtQuick
import "../"
import "../reusables"
import "SettingsBinding.js" as SettingsBinding

Toggle {
    id: root

    property var plugin: null
    property string settingKey: ""
    property var defaultValue: undefined
    readonly property bool bound: plugin !== null && settingKey !== ""

    accentColor: ThemeBackend.mauve
    baseColor: ThemeBackend.surface1
    handleColor: ThemeBackend.crust
    handleOffColor: ThemeBackend.text

    function load() {
        if (bound) checked = plugin.setting(settingKey, defaultValue) === true;
    }

    onPluginChanged: load()
    onSettingKeyChanged: load()
    onToggled: function(value) {
        if (bound) plugin.setSetting(settingKey, value);
    }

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
