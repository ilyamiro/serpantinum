import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import "../"
import "../reusables"

ClickButton {
    required property var root
    property string name: ""
    property var entry: null
    bgOpacity: ThemeBackend.elementOpacity
    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: root.s(28)
    cornerRadius: ThemeBackend.borderRadius
    buttonText: entry ? entry.name : I18n.t("music.presets." + name.toLowerCase())
    textFontSize: root.s(11.5)
    horizontalPadding: 0
    property bool isActivePreset: entry ? root.pluginPreset === entry : (root.eqData && root.eqData.preset === name)
    accentColor: isActivePreset
        ? (Festive.decorations ? Festive.green : (ThemeBackend.mauve || "#cba6f7"))
        : (ThemeBackend.surface0 || "#313244")
    textColor: isActivePreset
        ? (Festive.decorations ? Festive.cream : (ThemeBackend.base || "#1e1e2e"))
        : (ThemeBackend.subtext0 || "#a6adc8")
    onClicked: {
        if (entry) root.applyPluginPreset(entry);
        else root.applyPresetOptimistically(name);
    }
}
