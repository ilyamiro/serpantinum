import QtQuick

Item {
    id: layerRoot

    property int slot: 0
    property Item host: null

    signal imageStatusChanged()

    readonly property bool isIncoming: host !== null && host.incomingSlot === slot
    readonly property bool holding: host !== null && !isIncoming && (host.needsOldLayer || host.incomingWaiting)
    readonly property string wanted: (host !== null && (isIncoming || host.needsOldLayer)) ? host.layerSource(slot) : ""
    readonly property bool ready: img.source == "" || img.status === Image.Ready || img.status === Image.Error
    readonly property bool loading: shown !== "" && img.status === Image.Loading
    property string shown: ""
    readonly property bool hasTexture: shown !== ""

    function sync() {
        const w = layerRoot.wanted;
        if (w !== "" || !layerRoot.holding) layerRoot.shown = w;
    }

    onWantedChanged: sync()
    onHoldingChanged: sync()
    Component.onCompleted: sync()

    width: host ? host.screenWidth : 1
    height: host ? host.screenHeight : 1
    visible: false
    layer.enabled: hasTexture
    layer.textureSize: host ? host.textureSize : Qt.size(1, 1)
    layer.smooth: true

    Image {
        id: img
        anchors.fill: parent
        source: layerRoot.shown
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: true
        smooth: true
        sourceSize: layerRoot.host ? layerRoot.host.textureSize : Qt.size(1, 1)
        onStatusChanged: layerRoot.imageStatusChanged()
    }
}
