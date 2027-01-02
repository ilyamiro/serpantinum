import QtQuick
import QtQuick.Layouts
import "../../"
import "../"

Rectangle {
    id: root
    Layout.fillWidth: true

    readonly property bool isSettingsBlob: true

    readonly property Item sectionChild: {
        let child = root;
        for (let p = root.parent; p; p = p.parent) {
            if (p.isSectionColumn) return child;
            if (p.isGuideTab) break;
            child = p;
        }
        return null;
    }
    readonly property bool dividerVisible: {
        if (!sectionChild || height < 0.01) return false;
        for (let item of sectionChild.parent.children) {
            if (item === sectionChild) return false;
            if (item.visible && item.height > 0.01) return true;
        }
        return false;
    }

    property real cornerRadius: sectionChild ? 0 : ThemeBackend.borderRadius
    property color baseColor: sectionChild ? "transparent" : Qt.alpha(ThemeBackend.surface0, 0.4)

    default property alias content: blobCol.data

    radius: root.cornerRadius
    color: blobGlass.active ? "transparent" : root.baseColor
    clip: true

    implicitHeight: blobCol.implicitHeight
    Layout.preferredHeight: implicitHeight

    GlassFill {
        id: blobGlass
        anchors.fill: parent
        radius: root.cornerRadius
        allowed: !root.sectionChild
        tintColor: ThemeBackend.surface0
        tintAmount: 0.26
    }

    ColumnLayout {
        id: blobCol
        readonly property bool isBlobColumn: true
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: 0
    }

    Rectangle {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Scaler.s(14)
        anchors.rightMargin: Scaler.s(14)
        height: 1
        color: Qt.alpha(ThemeBackend.surface1, 0.3)
        visible: root.dividerVisible
    }
}
