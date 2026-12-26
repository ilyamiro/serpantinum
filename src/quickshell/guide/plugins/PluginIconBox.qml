import QtQuick
import "../../"
import "../../reusables"
import "../../plugins/PluginUtil.js" as Util

Rectangle {
    id: root

    property var rootObj: null
    property string icon: ""
    property string pluginDir: ""
    property real boxSize: 36
    property real glyphSize: 18
    property color tintColor: ThemeBackend.mauve
    property color glyphColor: ThemeBackend.mauve
    property bool muted: false

    readonly property bool isImage: icon !== "" && (icon.indexOf(".") >= 0 || icon.indexOf("/") >= 0)
    readonly property string imageSource: {
        if (!isImage) return "";
        if (icon.indexOf("://") >= 0) return icon;
        return pluginDir !== "" ? Util.fileUrl(pluginDir + "/" + icon) : "";
    }
    readonly property bool showImage: imageSource !== "" && img.status === Image.Ready

    function s(val) {
        return rootObj ? rootObj.s(val) : Math.round(Scaler.s(val));
    }

    implicitWidth: s(boxSize)
    implicitHeight: s(boxSize)
    radius: Math.min(ThemeBackend.borderRadius, s(Math.round(boxSize * 0.28)))
    color: iconGlass.active ? "transparent" : (muted ? Qt.alpha(ThemeBackend.surface1, 0.55) : Qt.alpha(tintColor, 0.14))
    clip: true

    GlassFill {
        id: iconGlass
        anchors.fill: parent
        radius: parent.radius
        tintColor: root.muted ? ThemeBackend.surface1 : root.tintColor
        tintAmount: root.muted ? 0.2 : 0.26
    }

    Image {
        id: img
        anchors.fill: parent
        anchors.margins: root.s(5)
        source: root.imageSource
        visible: root.showImage
        asynchronous: true
        fillMode: Image.PreserveAspectFit
        smooth: true
        mipmap: true
        opacity: root.muted ? 0.55 : 1.0
    }

    Text {
        anchors.centerIn: parent
        visible: !root.showImage
        text: (!root.isImage && root.icon !== "") ? root.icon : "󰏗"
        color: root.muted ? ThemeBackend.subtext0 : root.glyphColor
        font.family: ThemeBackend.iconFont
        font.pixelSize: root.s(root.glyphSize)
    }
}
