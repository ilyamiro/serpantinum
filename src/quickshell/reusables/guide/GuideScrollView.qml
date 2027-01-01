import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../"
import "../"

Flickable {
    id: root

    property var rootObj: null
    property var _owningTab: null

    readonly property var effectiveRootObj: {
        if (rootObj) return rootObj;
        let p = root.parent;
        while (p) {
            if (p.rootObj) return p.rootObj;
            if (p.isGuidePopup) return p;
            p = p.parent;
        }
        return null;
    }

    function s(val) {
        let dummy = effectiveRootObj;
        return (dummy && typeof dummy.s === "function") ? dummy.s(val) : Scaler.s(val);
    }

    function _registerPrimaryFlickable() {
        let p = root.parent;
        while (p) {
            if (p.isGuideTab) {
                if (p.primaryFlickable !== undefined) {
                    p.primaryFlickable = root;
                    root._owningTab = p;
                }
                break;
            }
            p = p.parent;
        }
    }

    Component.onCompleted: _registerPrimaryFlickable()
    Component.onDestruction: {
        if (root._owningTab && root._owningTab.primaryFlickable === root) {
            root._owningTab.primaryFlickable = null;
        }
        root._owningTab = null;
    }

    property real edgeMargin: root.s(8)
    property real bottomEdgeMargin: root.s(4)
    property real spacing: root.s(6)
    property real topPadding: 0
    property real bottomPadding: root.s(16)
    property real leftPadding: 0
    property real rightPadding: 0
    property bool backgroundClickable: false

    readonly property alias contentColumn: contentCol
    default property alias content: contentCol.data

    signal backgroundClicked()

    anchors.fill: parent
    anchors.topMargin: root.edgeMargin
    anchors.leftMargin: 0
    anchors.rightMargin: 0
    anchors.bottomMargin: root.bottomEdgeMargin

    contentWidth: width
    contentHeight: contentCol.implicitHeight + root.topPadding + root.bottomPadding
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    HoverHandler {
        id: scrollHover
    }

    ScrollBar.vertical: StyledScrollBar {
        policy: ScrollBar.AlwaysOff
        rootObj: root.effectiveRootObj
        hoveredActive: scrollHover.hovered
        leftPadding: root.s(2)
        rightPadding: root.s(2)
    }

    MouseArea {
        width: Math.max(root.width, root.contentWidth)
        height: Math.max(root.height, root.contentHeight)
        z: -1
        visible: root.backgroundClickable
        enabled: root.backgroundClickable
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: root.backgroundClicked()
    }

    ColumnLayout {
        id: contentCol
        readonly property real available: Math.max(0, root.width - root.edgeMargin * 2 - root.leftPadding - root.rightPadding)
        x: (root.width - width + root.leftPadding - root.rightPadding) / 2
        y: root.topPadding
        width: root._owningTab && !root._owningTab.wide ? Math.min(available, root.s(820)) : available
        spacing: root.spacing
    }
}
