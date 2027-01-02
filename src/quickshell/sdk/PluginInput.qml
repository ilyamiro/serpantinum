import QtQuick
import "../"
import "../reusables"
import "SettingsBinding.js" as SettingsBinding

Input {
    id: root

    property var plugin: null
    property string settingKey: ""
    property var defaultValue: undefined
    property bool edited: false
    readonly property bool bound: plugin !== null && settingKey !== ""

    function load() {
        if (!bound || edited) return;
        const stored = plugin.setting(settingKey, defaultValue);
        text = stored === undefined ? "" : String(stored);
    }

    function commit() {
        if (!edited) return;
        if (bound) plugin.setSetting(settingKey, text);
        edited = false;
    }

    implicitWidth: Math.round(Scaler.s(220))
    implicitHeight: Math.round(Scaler.s(32))
    fontPixelSize: Math.round(Scaler.s(12))
    cornerRadius: ThemeBackend.borderRadius
    baseColor: ThemeBackend.surface1
    accentColor: ThemeBackend.mauve
    textColor: ThemeBackend.text
    subTextColor: ThemeBackend.subtext0
    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)

    onPluginChanged: load()
    onSettingKeyChanged: load()
    onTextEdited: edited = true
    onAccepted: commit()
    onCleared: {
        edited = true;
        commit();
    }
    onHasFocusChanged: {
        if (!hasFocus) commit();
    }
    Component.onDestruction: commit()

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
