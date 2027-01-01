import QtQuick
import "../"
import "../../"

GuideTab {
    id: host
    wide: true

    property string tabKey: ""
    readonly property var tab: PluginManager.settingsTabs.find(t => t.key === host.tabKey) || null
    readonly property string url: tab ? tab.url : ""
    readonly property var context: tab ? tab.context : null
    readonly property var info: tab ? PluginManager.plugins.find(p => p.id === host.tab.pluginId) || null : null

    property string loadedUrl: ""
    property var loadedContext: null

    function sync() {
        if (url === loadedUrl && context === loadedContext) return;
        loadedUrl = url;
        loadedContext = context;
        page.source = "";
        if (url !== "" && context) page.setSource(url, { "plugin": context, "tabId": tab.id, "active": Qt.binding(() => host.visible) });
    }

    onUrlChanged: Qt.callLater(sync)
    onContextChanged: Qt.callLater(sync)
    Component.onCompleted: {
        tabKey = rootObj.tabsModel[tabIndex].subtabs[subTabIndex].key;
        sync();
    }

    Loader {
        id: page
        anchors.fill: parent
    }

    Text {
        anchors.centerIn: parent
        width: Math.min(parent.width - rootObj.s(48), rootObj.s(520))
        visible: page.status === Loader.Error
        text: host.info && host.info.problems.length > 0 ? host.info.problems.join("\n") : I18n.t("guide.plugins.problems", "Problems")
        textFormat: Text.PlainText
        color: ThemeBackend.red
        font.family: ThemeBackend.fontFamily
        font.pixelSize: rootObj.s(12)
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
    }
}
