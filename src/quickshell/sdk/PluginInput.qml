import QtQuick
import "../"
import "../reusables"
import "SettingsBinding.js" as SettingsBinding

Input {
    id: root

    property var plugin: null
    property string settingKey: ""
    property var defaultValue: undefined
    readonly property bool bound: plugin !== null && settingKey !== ""

    function load() {
        if (!bound || hasFocus) return;
        const stored = plugin.setting(settingKey, defaultValue);
        text = stored === undefined ? "" : String(stored);
    }

    function save(value) {
        if (bound) plugin.setSetting(settingKey, value);
    }

    implicitWidth: Math.round(Scaler.s(220))
    implicitHeight: Math.round(Scaler.s(32))
    fontPixelSize: Math.round(Scaler.s(12))
    cornerRadius: ThemeBackend.borderRadius
    baseColor: ThemeBackend.surface0
    accentColor: ThemeBackend.mauve
    textColor: ThemeBackend.text
    subTextColor: ThemeBackend.subtext0
    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)

    onPluginChanged: load()
    onSettingKeyChanged: load()
    onTextEdited: function(newText) {
        saveTimer.restart();
    }
    onAccepted: function(finalText) {
        saveTimer.stop();
        save(finalText);
    }

    onCleared: {
        saveTimer.stop();
        save("");
    }

    Timer {
        id: saveTimer
        interval: 400
        onTriggered: root.save(root.text)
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
