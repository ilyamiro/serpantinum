import QtQuick
import QtQuick.Layouts
import "../../"

Loader {
    id: delegateLoader
    required property var tab
    required property var modelData
    required property int index
    property var sectionItem: null
    property Component dividerComponent: null
    property Component tileComponent: null
    readonly property var rootObj: tab.rootObj
    property var themeData: modelData
    property int itemIndex: index
    readonly property bool isDiv: modelData.isDivider === true
    readonly property bool inViewport: !sectionItem || (y + height >= sectionItem.viewTop && y <= sectionItem.viewBottom)

    active: isDiv || inViewport
    asynchronous: false
    sourceComponent: isDiv ? dividerComponent : tileComponent

    Layout.columnSpan: isDiv ? 4 : 1
    Layout.fillWidth: true
    Layout.preferredWidth: isDiv ? tab.gridAvailableWidth : tab.tileWidth
    Layout.minimumWidth: isDiv ? 0 : tab.tileWidth
    Layout.preferredHeight: isDiv ? rootObj.s(17) : rootObj.s(72)
    Layout.alignment: Qt.AlignLeft | Qt.AlignTop
}
