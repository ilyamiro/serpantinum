import QtQuick
import "../"
import "../reusables"
import "SettingsBinding.js" as SettingsBinding

NumberSelector {
    id: root

    property var plugin: null
    property string settingKey: ""
    property real defaultValue: from
    readonly property bool bound: plugin !== null && settingKey !== ""

    function load() {
        if (!bound || isEditing) return;
        const stored = plugin.setting(settingKey, defaultValue !== from ? defaultValue : undefined);
        value = Number(stored !== undefined ? stored : defaultValue);
    }

    implicitWidth: Math.round(Scaler.s(130))
    implicitHeight: Math.round(Scaler.s(32))
    cornerRadius: ThemeBackend.borderRadius
    fontPixelSize: Math.round(Scaler.s(13))
    iconFontSize: Math.round(Scaler.s(14))
    accentColor: ThemeBackend.mauve

    onPluginChanged: load()
    onSettingKeyChanged: load()
    onTriggered: if (bound) plugin.setSetting(settingKey, value)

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
