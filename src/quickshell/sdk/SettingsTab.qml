import QtQuick
import "../reusables"

GuideScrollView {
    id: root

    property var plugin: null
    property string tabId: ""
    property bool active: false
    property bool fillPage: false

    Binding {
        target: root.contentColumn
        property: "height"
        value: Math.max(root.contentColumn.implicitHeight, root.height - root.topPadding - root.bottomPadding)
        when: root.fillPage
    }
}
