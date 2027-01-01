import QtQuick

Item {
    id: guideTabRoot
    required property var rootObj
    required property int tabIndex
    property int subTabIndex: -1
    readonly property bool isGuideTab: true
    property var primaryFlickable: null
    property bool wide: false
    property Component headerAction: null
    property Component preview: null

    default property alias content: body.data

    readonly property bool isCurrent: rootObj.currentTab === tabIndex && (subTabIndex < 0 || rootObj.currentSubTab === subTabIndex)
    readonly property bool isLeaving: rootObj.leavingSlot !== "" && rootObj.leavingSlot === rootObj.slotKey(tabIndex, subTabIndex)

    anchors.fill: parent
    visible: (isCurrent || isLeaving) && rootObj.visible

    Loader {
        id: previewLoader
        active: guideTabRoot.preview !== null && guideTabRoot.height > guideTabRoot.rootObj.s(430)
        sourceComponent: guideTabRoot.preview
        anchors.top: parent.top
        anchors.topMargin: guideTabRoot.rootObj.s(8)
        anchors.horizontalCenter: parent.horizontalCenter
        width: guideTabRoot.rootObj.pageWidth(parent.width - guideTabRoot.rootObj.s(16), guideTabRoot.wide)
        height: active ? guideTabRoot.rootObj.s(190) : 0
    }

    Item {
        id: body
        anchors.fill: parent
        anchors.topMargin: previewLoader.active ? previewLoader.y + previewLoader.height : 0
    }
}
