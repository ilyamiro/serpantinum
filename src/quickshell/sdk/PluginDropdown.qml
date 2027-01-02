import QtQuick
import "../"
import "../reusables"
import "SettingsBinding.js" as SettingsBinding

Dropdown {
    id: root

    property var plugin: null
    property string settingKey: ""
    property var values: []
    property var defaultValue: undefined
    readonly property bool bound: plugin !== null && settingKey !== ""
    readonly property var storedValues: values.length > 0 ? values : options

    function load() {
        if (!bound) return;
        const index = storedValues.indexOf(plugin.setting(settingKey, defaultValue));
        if (index >= 0) currentIndex = index;
    }

    implicitWidth: Math.round(Scaler.s(180))
    implicitHeight: Math.round(Scaler.s(32))
    fontPixelSize: Math.round(Scaler.s(11))
    cornerRadius: ThemeBackend.borderRadius
    accentColor: ThemeBackend.mauve
    baseColor: ThemeBackend.surface1
    hoverColor: ThemeBackend.surface2
    dropdownColor: ThemeBackend.surface1
    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
    textColor: ThemeBackend.text
    activeTextColor: ThemeBackend.crust

    onPluginChanged: load()
    onSettingKeyChanged: load()
    onStoredValuesChanged: load()
    onValueChanged: function(index) {
        if (bound) plugin.setSetting(settingKey, storedValues[index]);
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
