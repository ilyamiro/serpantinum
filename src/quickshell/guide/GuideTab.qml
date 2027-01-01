import QtQuick

Item {
    id: guideTabRoot
    required property var rootObj
    required property int tabIndex
    property int subTabIndex: -1
    readonly property bool isGuideTab: true
    property var primaryFlickable: null
    property bool wide: false

    readonly property bool isCurrent: rootObj.currentTab === tabIndex && (subTabIndex < 0 || rootObj.currentSubTab === subTabIndex)
    readonly property bool isLeaving: rootObj.leavingSlot !== "" && rootObj.leavingSlot === rootObj.slotKey(tabIndex, subTabIndex)

    anchors.fill: parent
    visible: (isCurrent || isLeaving) && rootObj.visible
}
