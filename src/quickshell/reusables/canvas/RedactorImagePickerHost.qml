import QtQuick
import "../"
import "../../widgets"

Loader {
    id: host

    required property var rootObj

    property string targetType: ""
    property string targetId: ""
    property string currentPath: ""
    property bool circleMask: false
    readonly property string resolvedType: host.targetType.startsWith("widget:") ? host.targetType.substring(7) : host.targetType
    readonly property bool videoOnly: {
        let p = WidgetRegistry.pickerFor(host.resolvedType);
        return !!(p && p.kind === "video");
    }
    readonly property bool isOpen: host.active && host.item !== null && host.item.visible

    signal imagePicked(string targetType, string targetId, string filePath, string fileName)

    anchors.fill: parent
    z: 300000
    active: false

    function open(typeKey, itemId, curPath, useCircleMask) {
        host.targetType = typeKey || "";
        host.targetId = itemId ? String(itemId) : "";
        host.currentPath = curPath || "";
        host.circleMask = !!useCircleMask;
        host.active = true;
        if (host.status === Loader.Ready && host.item) {
            host.item.openPicker(host.currentPath, host.circleMask);
        }
    }

    onLoaded: {
        if (host.item) {
            host.item.openPicker(host.currentPath, host.circleMask);
        }
    }

    property bool _destroyed: false
    Component.onDestruction: _destroyed = true

    sourceComponent: ImagePicker {
        rootObj: host.rootObj
        videoOnly: host.videoOnly
        property bool _wasOpened: false

        onVisibleChanged: {
            if (visible) {
                _wasOpened = true;
            } else if (_wasOpened) {
                Qt.callLater(() => {
                    if (!host._destroyed && host.item && !host.item.visible) {
                        host.active = false;
                    }
                });
            }
        }

        onImageSelected: (filePath, fileName) => {
            let tType = host.targetType;
            let tId = host.targetId;
            host.targetType = "";
            host.targetId = "";
            host.imagePicked(tType, tId, filePath, fileName);
        }
    }
}
