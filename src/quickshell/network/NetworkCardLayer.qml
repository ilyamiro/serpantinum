import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import QtQuick.Window
import QtCore
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Networking
import "../"
import "../reusables"

Item {
    id: cardLayerRoot
    required property var window
    required property Item orbitContainer
    required property var coreRepeater
    property alias repeater: orbitRepeater
    anchors.fill: parent
    opacity: window.currentPower ? 1.0 : 0.0
    visible: opacity > 0.01
    Behavior on opacity { enabled: window.visible; NumberAnimation { duration: 600; easing.type: Easing.InOutQuad } }

    Repeater {
        id: orbitRepeater
        model: (cardLayerRoot.visible || window.currentPower) ? window.orbitModel : null

        delegate: Item {
            id: floatCardDelegateContainer
            width: window.s(150); height: window.s(52)

            property bool isCardHovered: false
            property bool isLoaded: false
            opacity: (isLoaded && window.currentPower) ? 1.0 : 0.0
            visible: opacity > 0.01
            Behavior on opacity { enabled: window.visible; NumberAnimation { duration: 400; easing.type: Easing.OutQuint } }

            property real entryAnim: isLoaded ? 1.0 : 0.0
            Behavior on entryAnim { enabled: window.visible; NumberAnimation { duration: 600; easing.type: Easing.OutBack } }

            Connections {
                target: window
                function onVisibleChanged() {
                    if (!window.visible) {
                        floatCardDelegateContainer.isLoaded = false;
                    }
                }
                function onCurrentPowerChanged() {
                    if (!window.currentPower) {
                        floatCardDelegateContainer.isLoaded = false;
                    }
                }
            }

            Timer {
                id: entranceTimer
                running: window.visible && window.currentPower && !floatCardDelegateContainer.isLoaded
                interval: window.activeMode === "eth" ? (400 + (index * 60)) : (40 + (index * 30))
                onTriggered: floatCardDelegateContainer.isLoaded = true
            }

            Component.onCompleted: {
                if (window.visible && window.currentPower) {
                    entranceTimer.restart();
                }
            }

            property int myParentIdx: (typeof model !== "undefined" && model !== null && typeof model.parentIndex !== "undefined") ? model.parentIndex : ((typeof parentIndex !== "undefined" && parentIndex !== null) ? parentIndex : -1)
            property int siblingsCount: (typeof model !== "undefined" && model !== null && typeof model.siblingsCount !== "undefined" && model.siblingsCount > 0) ? model.siblingsCount : 1
            property int localIndex: (typeof model !== "undefined" && model !== null && typeof model.localIndex !== "undefined") ? model.localIndex : 0

            property real unifiedRatio: window.activeMode === "wifi" || window.activeMode === "eth" ? 0.0 : window.multiTransitionState

            property real activeCount: (unifiedRatio > 0.5 && myParentIdx !== -1) ? siblingsCount : window.orbitModel.count
            property real dynamicScale: activeCount > 10 ? Math.max(0.6, 10.0 / activeCount) : (unifiedRatio > 0.5 ? (window.activeCoreCount > 2 ? 0.7 : 0.8) : 1.0)

            property real safeMultiShift: window.activeMode === "wifi" || window.activeMode === "eth" ? 0.0 : window.multiTransitionState
            property var pItem: (myParentIdx !== -1 && myParentIdx >= 0 && myParentIdx < coreRepeater.count) ? coreRepeater.itemAt(myParentIdx) : null

            property real parentBaseAngle: pItem ? pItem.animatedBaseAngle : 0
            property real parentCoreAngle: (myParentIdx !== -1 && safeMultiShift > 0.0001) ? ((window.globalOrbitAngle * 1.5) + parentBaseAngle) : parentBaseAngle

            property real safeParentX: (myParentIdx !== -1 && safeMultiShift > 0.0001 && pItem && !isNaN(pItem.x)) ? (orbitContainer.width / 2) + (Math.cos(parentCoreAngle) * (pItem.myOrbitRadiusX || 0) * safeMultiShift * (pItem.activeTransition || 0)) : (orbitContainer.width / 2)
            property real safeParentY: (myParentIdx !== -1 && safeMultiShift > 0.0001 && pItem && !isNaN(pItem.y)) ? (orbitContainer.height / 2) + (Math.sin(parentCoreAngle) * (pItem.myOrbitRadiusY || 0) * safeMultiShift * (pItem.activeTransition || 0)) : (orbitContainer.height / 2)

            property real targetSingleBaseAngle: (index / Math.max(1, window.orbitModel.count)) * Math.PI * 2
            property real singleBaseAngle: targetSingleBaseAngle
            Behavior on singleBaseAngle { enabled: window.visible; NumberAnimation { duration: 800; easing.type: Easing.OutExpo } }

            property real singleLiveAngle: (window.globalOrbitAngle * 1.5) + singleBaseAngle

            property real arcSpread: Math.PI * Math.min(1.4, 0.8 * Math.max(1, (siblingsCount - 1) / 3))
            property real targetNodeOffset: (siblingsCount > 1) ? ((localIndex / (siblingsCount - 1)) - 0.5) * arcSpread : 0
            property real nodeOffset: targetNodeOffset
            Behavior on nodeOffset { enabled: window.visible; NumberAnimation { duration: 800; easing.type: Easing.OutExpo } }

            property real multiLiveAngle: (myParentIdx === -1 || unifiedRatio <= 0.0001) ? singleLiveAngle : (parentCoreAngle + nodeOffset)

            property int ringIndex: (typeof isInfoNode !== "undefined" && isInfoNode) ? 0 : index % 2
            property real targetRingOffset: ringIndex * window.s(32)
            property real ringOffset: targetRingOffset
            Behavior on ringOffset { enabled: window.visible; NumberAnimation { duration: 800; easing.type: Easing.OutExpo } }

            property real singleRadX: (typeof isInfoNode !== "undefined" && isInfoNode) ? window.s(253) : window.s(260) + ringOffset
            property real singleRadY: (typeof isInfoNode !== "undefined" && isInfoNode) ? window.s(154) : window.s(160) + ringOffset

            property real multiRadX: (typeof isInfoNode !== "undefined" && isInfoNode) ? (myParentIdx === -1 ? 0 : (window.activeCoreCount > 2 ? window.s(165) : window.s(149))) : window.s(292) + ringOffset
            property real multiRadY: (typeof isInfoNode !== "undefined" && isInfoNode) ? (myParentIdx === -1 ? 0 : (window.activeCoreCount > 2 ? window.s(165) : window.s(149))) : window.s(212) + ringOffset

            property real currentRadX: window.activeMode === "eth" ? window.s(253) : (unifiedRatio <= 0.0001 ? singleRadX : ((singleRadX * (1 - unifiedRatio)) + (multiRadX * unifiedRatio)))
            property real currentRadY: window.activeMode === "eth" ? window.s(154) : (unifiedRatio <= 0.0001 ? singleRadY : ((singleRadY * (1 - unifiedRatio)) + (multiRadY * unifiedRatio)))
            property real currentAngle: unifiedRatio <= 0.0001 ? singleLiveAngle : ((singleLiveAngle * (1 - unifiedRatio)) + (multiLiveAngle * unifiedRatio))

            property real pwrDrift: window.currentPower ? 0 : window.s(32)
            Behavior on pwrDrift { enabled: window.visible; NumberAnimation { duration: 600; easing.type: Easing.OutQuint } }

            property real animRadX: (currentRadX + pwrDrift) * entryAnim
            property real animRadY: (currentRadY + pwrDrift) * entryAnim

            function keepInside(value, size, extent) {
                let inset = window.s(8) - size * (1 - dynamicScale) / 2;
                return Math.max(inset, Math.min(extent - size - inset, value));
            }

            property real targetX: {
                let tx = (myParentIdx === -1 || safeMultiShift <= 0.0001)
                    ? (orbitContainer.width / 2) - (width / 2) + Math.cos(currentAngle) * animRadX
                    : safeParentX - (width / 2) + Math.cos(currentAngle) * animRadX;
                return isNaN(tx) ? (orbitContainer.width / 2 - width / 2) : keepInside(tx, width, orbitContainer.width);
            }

            property real targetY: {
                let ty = (myParentIdx === -1 || safeMultiShift <= 0.0001)
                    ? (orbitContainer.height / 2) - (height / 2) + Math.sin(currentAngle) * animRadY
                    : safeParentY - (height / 2) + Math.sin(currentAngle) * animRadY;
                return isNaN(ty) ? (orbitContainer.height / 2 - height / 2) : keepInside(ty, height, orbitContainer.height);
            }

            property real liveBob: myParentIdx === -1 && (typeof isInfoNode !== "undefined" && isInfoNode) && unifiedRatio < 0.999
                ? Math.sin(window.globalOrbitAngle * 6) * window.s(10) * (1 - unifiedRatio)
                : 0

            x: targetX
            y: targetY + liveBob

            property bool isHoveredOrHighlighted: btnLoader.item ? btnLoader.item.isHoveredOrHighlighted : false
            property real currentPopScale: btnLoader.item ? btnLoader.item.popScale : 1.0
            property real currentFillLevel: (isMyActionable && btnLoader.item) ? btnLoader.item.fillLevel : 0.0

            scale: (!isLoaded ? 0.0 : (isHoveredOrHighlighted ? dynamicScale * 1.025 : dynamicScale)) * currentPopScale
            Behavior on scale { enabled: window.visible; NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
            z: floatCardDelegateContainer.isCardHovered ? 10 : index

            HoverHandler {
                id: cardHoverHandler
                enabled: window.visible
                onHoveredChanged: {
                    if (floatCardDelegateContainer.isCardHovered !== hovered) {
                        floatCardDelegateContainer.isCardHovered = hovered;
                        if (hovered) window.hoveredCardCount++;
                        else window.hoveredCardCount = Math.max(0, window.hoveredCardCount - 1);
                    }
                }
            }

            Component.onDestruction: {
                if (floatCardDelegateContainer.isCardHovered) {
                    floatCardDelegateContainer.isCardHovered = false;
                    window.hoveredCardCount = Math.max(0, window.hoveredCardCount - 1);
                }
            }

            property string itemId: typeof model !== "undefined" && model !== null && model.id !== undefined ? model.id : (typeof id !== "undefined" && id !== null ? id : "")
            property bool isFailed: window.failedId === itemId
            property bool isMyBusy: window.connectingId === itemId || !!window.busyTasks[itemId]

            property bool isPairedBT: window.activeMode === "bt" && (typeof action !== "undefined" && action === "Connect")
            property bool isTargetWifi: window.activeMode === "wifi" && !window.isWifiConn && itemId === window.targetWifiSsid
            property bool isSpecialAction: itemId === "action_scan" || itemId === "action_settings" || itemId === "ip_0" || itemId === "action_portal" || itemId.indexOf("forget_") === 0 || (itemId.startsWith("p:") && isMyActionable)
            property bool isViewToggle: itemId === "action_scan" || itemId === "action_settings"
            property bool isHighlighted: isPairedBT || isTargetWifi || isSpecialAction

            property bool isCurrentlyConnected: {
                if (window.activeMode === "eth") return (window.ethConnected && window.ethConnected.id === itemId);
                if (window.activeMode === "wifi") return (window.wifiConnected && window.wifiConnected.ssid === itemId);
                for (let i = 0; i < window.btConnected.length; i++) {
                    if (window.btConnected[i] && window.btConnected[i].mac === itemId) return true;
                }
                return false;
            }

            property real myFillLevel: isCurrentlyConnected ? 1.0 : 0.0

            property string myButtonText: {
                let n = typeof model !== "undefined" && model !== null && model.name !== undefined ? model.name : (typeof name !== "undefined" && name !== null ? name : "");
                return n !== "" ? n : (typeof ssid !== "undefined" ? ssid : "");
            }

            property string myButtonIcon: typeof icon !== "undefined" ? icon : ""
            property bool isMyActionable: typeof isActionable !== "undefined" ? isActionable : true

            property color dynamicTextColor: {
                if (isFailed) return ThemeBackend.red;
                if (isHighlighted && !ThemeBackend.liquidGlass) return window.activeColor;
                return ThemeBackend.text;
            }

            property bool isInfoCard: typeof isInfoNode !== "undefined" && isInfoNode
            property color cardColor: isViewToggle ? Qt.tint(ThemeBackend.surface0, Qt.alpha(window.activeColor, 0.25)) : (isInfoCard ? ThemeBackend.surface0 : ThemeBackend.surface1)
            property color cardHoverColor: isViewToggle ? Qt.tint(ThemeBackend.surface0, Qt.alpha(window.activeColor, 0.35)) : (isInfoCard ? ThemeBackend.surface1 : ThemeBackend.surface2)
            property bool isAccentGlass: ThemeBackend.liquidGlass && (isHighlighted || isCurrentlyConnected)
            property color filledContentColor: ThemeBackend.liquidGlass ? ThemeBackend.text : ThemeBackend.crust

            function handleTrigger() {
                let currentCmd = typeof cmdStr !== "undefined" ? cmdStr : "";
                let currentSsid = typeof ssid !== "undefined" ? ssid : "";
                let currentMac = typeof mac !== "undefined" ? mac : "";
                let currentIsInfoNode = typeof isInfoNode !== "undefined" ? isInfoNode : false;

                if (currentCmd === "TOGGLE_VIEW") {
                    floatCardDelegateContainer.isCardHovered = false;
                    window.hoveredCardCount = 0;
                    window.showInfoView = !window.showInfoView;
                } else if (currentIsInfoNode && currentCmd) {
                    if (currentCmd.indexOf("BT_FORGET_") === 0) {
                        let macToForget = currentCmd.substring(10);
                        window.withBtOpLock(macToForget, function() {
                            let devList = window.getBtDevicesList();
                            let devToForget = null;
                            for (let i = 0; i < devList.length; i++) {
                                if (devList[i] && devList[i].address === macToForget) { devToForget = devList[i]; break; }
                            }
                            if (!devToForget) return;

                            let map = Object.assign({}, window.btDeviceMap);
                            delete map[macToForget];
                            window.btDeviceMap = map;

                            let bt = window.busyTasks; delete bt[macToForget]; window.busyTasks = Object.assign({}, bt);
                            let dd = window.disconnectingDevices; delete dd[macToForget]; window.disconnectingDevices = Object.assign({}, dd);
                            if (window.connectingId === macToForget) window.connectingId = "";
                            if (window.failedId === macToForget) window.failedId = "";

                            devToForget.forget();
                            window.requestBtRebuild();
                        });
                    } else if (currentCmd.indexOf("COPY:") === 0) {
                        Quickshell.execDetached(["bash", "-c", "printf '%s' \"$1\" | wl-copy", "_", currentCmd.substring(5)]);
                    } else if (currentCmd.indexOf("OPEN:") === 0) {
                        AppMatcher.execDetached(["xdg-open", currentCmd.substring(5)]);
                    } else if (currentCmd.indexOf("PLUGIN:") === 0) {
                        window.pluginNodeClicked(currentCmd.substring(7));
                    }
                } else {
                    let sec = typeof security !== "undefined" && security ? security.trim().toLowerCase() : "";
                    let isSecure = sec !== "" && sec !== "open" && sec !== "owe" && sec !== "--" && sec !== "none";
                    let isSaved = false;
                    if (window.wifiDevice && window.wifiDevice.networks) {
                        let nets = window.wifiDevice.networks.values;
                        for (let i = 0; i < nets.length; i++) {
                            let n = nets[i];
                            if (n && n.name === currentSsid && n.known) { isSaved = true; break; }
                        }
                    }

                    if (window.activeMode === "wifi" && isSecure && !isSaved) {
                        window.pendingWifiSsid = currentSsid;
                        window.pendingWifiId = itemId;
                    } else {
                        window.connectDevice(window.activeMode, itemId, window.activeMode === "wifi" ? currentSsid : (window.activeMode === "eth" ? itemId : currentMac), "");
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                radius: ThemeBackend.borderRadius
                color: Qt.alpha("#000000", 0.28)
                visible: ThemeBackend.liquidGlass
            }

            Loader {
                id: btnLoader
                anchors.fill: parent
                sourceComponent: floatCardDelegateContainer.isMyActionable ? fillBtnComp : clickBtnComp
            }

            Component {
                id: fillBtnComp
                FillButton {
                    enabled: !floatCardDelegateContainer.isMyBusy && !window.isBtOpBusy(floatCardDelegateContainer.itemId)
                    cornerRadius: ThemeBackend.borderRadius
                    fillDuration: 600
                    buttonText: ""
                    buttonIcon: ""
                    accentColor: window.activeColor
                    baseColor: floatCardDelegateContainer.isAccentGlass ? window.activeColor : floatCardDelegateContainer.cardColor
                    hoverColor: floatCardDelegateContainer.isAccentGlass ? window.activeColor : (floatCardDelegateContainer.isCardHovered ? floatCardDelegateContainer.cardHoverColor : floatCardDelegateContainer.cardColor)
                    bgOpacity: floatCardDelegateContainer.isAccentGlass ? 2.0 : ThemeBackend.elementOpacity
                    textColor: floatCardDelegateContainer.dynamicTextColor
                    filledTextColor: floatCardDelegateContainer.filledContentColor
                    action_highlight: floatCardDelegateContainer.isHighlighted
                    contentAlignment: Qt.AlignLeft
                    horizontalPadding: window.s(10)
                    textFontSize: window.s(12)
                    iconFontSize: window.s(18)
                    fillLevel: floatCardDelegateContainer.myFillLevel
                    onTriggered: floatCardDelegateContainer.handleTrigger()
                }
            }

            Component {
                id: clickBtnComp
                ClickButton {
                    enabled: !floatCardDelegateContainer.isMyBusy && !window.isBtOpBusy(floatCardDelegateContainer.itemId)
                    cornerRadius: ThemeBackend.borderRadius
                    accentColor: floatCardDelegateContainer.isAccentGlass ? window.activeColor : ThemeBackend.surface0
                    glassTintScale: floatCardDelegateContainer.isAccentGlass ? 2.6 : 1.0
                    bgOpacity: ThemeBackend.elementOpacity
                    textColor: floatCardDelegateContainer.dynamicTextColor
                    action_highlight: floatCardDelegateContainer.isHighlighted
                    buttonText: ""
                    buttonIcon: ""
                    onTriggered: floatCardDelegateContainer.handleTrigger()
                }
            }

            Item {
                id: cardContentOverlay
                anchors.fill: parent

                Item {
                    id: baseContent
                    anchors.fill: parent
                    anchors.leftMargin: window.s(10)
                    anchors.rightMargin: window.s(10)

                    Row {
                        id: baseRow
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: window.s(6)
                        height: parent.height

                        Text {
                            id: overlayIcon
                            visible: myButtonIcon !== ""
                            text: myButtonIcon
                            font.family: ThemeBackend.iconFont
                            font.pixelSize: window.s(18)
                            color: dynamicTextColor
                            anchors.verticalCenter: parent.verticalCenter
                            Behavior on color { enabled: window.visible; ColorAnimation { duration: 250 } }
                        }

                        MarqueeText {
                            id: marqueeClip
                            width: floatCardDelegateContainer.width - window.s(20) - (overlayIcon.visible ? overlayIcon.implicitWidth + window.s(6) : 0)
                            height: parent.height
                            text: myButtonText
                            font.family: ThemeBackend.fontFamily
                            font.weight: Font.Bold
                            font.pixelSize: window.s(12)
                            color: dynamicTextColor
                            marqueeSpacing: window.s(30)
                            active: window.visible && floatCardDelegateContainer.visible && cardLayerRoot.visible

                            Behavior on color { enabled: window.visible; ColorAnimation { duration: 250 } }
                        }
                    }
                }

                Loader {
                    anchors.fill: parent
                    active: floatCardDelegateContainer.currentFillLevel > 0.001
                    sourceComponent: Component {
                        Item {
                            anchors.fill: parent

                            Item {
                                id: filledClipItem
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: parent.width * floatCardDelegateContainer.currentFillLevel
                                clip: true
                                visible: width > 0

                                Item {
                                    width: cardContentOverlay.width
                                    height: cardContentOverlay.height
                                    anchors.left: parent.left
                                    anchors.top: parent.top

                                    Item {
                                        anchors.fill: parent
                                        anchors.leftMargin: window.s(10)
                                        anchors.rightMargin: window.s(10)

                                        Row {
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: window.s(6)
                                            height: parent.height

                                            Text {
                                                visible: floatCardDelegateContainer.myButtonIcon !== ""
                                                text: floatCardDelegateContainer.myButtonIcon
                                                font.family: ThemeBackend.iconFont
                                                font.pixelSize: window.s(18)
                                                color: floatCardDelegateContainer.filledContentColor
                                                anchors.verticalCenter: parent.verticalCenter
                                            }

                                            Item {
                                                width: marqueeClip.width
                                                height: parent.height
                                                clip: true

                                                Item {
                                                    height: parent.height
                                                    width: marqueeClip.textWidth + marqueeClip.marqueeSpacing
                                                    x: marqueeClip.scrollX

                                                    Row {
                                                        anchors.verticalCenter: parent.verticalCenter
                                                        spacing: marqueeClip.marqueeSpacing

                                                        Text {
                                                            textFormat: Text.PlainText
                                                            text: floatCardDelegateContainer.myButtonText
                                                            font.family: ThemeBackend.fontFamily
                                                            font.weight: Font.Bold
                                                            font.pixelSize: window.s(12)
                                                            color: floatCardDelegateContainer.filledContentColor
                                                        }

                                                        Text {
                                                            textFormat: Text.PlainText
                                                            text: floatCardDelegateContainer.myButtonText
                                                            font.family: ThemeBackend.fontFamily
                                                            font.weight: Font.Bold
                                                            font.pixelSize: window.s(12)
                                                            color: floatCardDelegateContainer.filledContentColor
                                                            visible: marqueeClip.canMarquee
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
