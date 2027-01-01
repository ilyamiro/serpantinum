import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../"
import "../reusables"
import "../reusables/buttons"

Item {
    id: contentArea
    required property var popup
    property alias searchInput: searchField
    property alias searchResults: resultsList
    function currentActiveItem() {
        void contentRepeater.count;
        let w = contentRepeater.itemAt(popup.currentTab);
        return w ? w.currentItem() : null;
    }

    function slotItem(slot) {
        for (let i = 0; i < contentRepeater.count; i++) {
            let w = contentRepeater.itemAt(i);
            if (!w) continue;
            if (w.singleLoader.slotEnabled && w.singleLoader.slot === slot) return w.singleLoader.item;
            for (let j = 0; j < w.subLoadersRepeater.count; j++) {
                let sub = w.subLoadersRepeater.itemAt(j);
                if (sub && sub.slot === slot) return sub.item;
            }
        }
        return null;
    }

    readonly property real searchHeaderHeight: popup.s(64)
    readonly property var page: currentActiveItem()

    component TabSlotLoader: Loader {
        id: slotLoader
        property int slotTabIndex: -1
        property int slotSubTabIndex: -1
        property string slotFile: ""
        property bool slotEnabled: true
        property bool slotCurrent: true
        property var slotHost: null
        property bool pendingRelease: false
        property bool _keepAliveCounted: false
        readonly property bool itemKeepAlive: !!(item && item.keepAlive === true)

        property int tabIndex: slotTabIndex
        property int subTabIndex: slotSubTabIndex
        property string slotSubKey: ""
        readonly property string slot: popup.tabsDefinition[slotTabIndex].key + "|" + slotSubKey

        property real shift: 0
        readonly property bool slotLeaving: slotEnabled && popup.leavingSlot === slot
        readonly property real shiftX: popup.pageMovesSideways ? (I18n.rtl ? -shift : shift) : 0
        readonly property real shiftY: popup.pageMovesSideways ? 0 : shift

        anchors.fill: parent
        asynchronous: false
        active: slotEnabled
        enabled: slotEnabled && (slotCurrent || slotLeaving)
        visible: slotEnabled && (slotCurrent || slotLeaving || itemKeepAlive)
        opacity: 0
        transform: Translate { x: slotLoader.shiftX; y: slotLoader.shiftY }

        function enter(animated) {
            leaveAnim.stop();
            enterAnim.stop();
            if (!animated) {
                opacity = 1;
                shift = 0;
                return;
            }
            if (opacity < 0.01) shift = popup.pageDirection * popup.s(36);
            enterAnim.start();
        }

        function leave() {
            enterAnim.stop();
            leaveAnim.to = -popup.pageDirection * popup.s(28);
            leaveAnim.restart();
        }

        function rest() {
            enterAnim.stop();
            let interrupted = leaveAnim.running;
            leaveAnim.stop();
            opacity = 0;
            shift = 0;
            if (interrupted) popup.pageLeft(slot);
        }

        ParallelAnimation {
            id: enterAnim
            SequentialAnimation {
                PauseAnimation { duration: 70 }
                NumberAnimation { target: slotLoader; property: "opacity"; to: 1; duration: 210; easing.type: Easing.OutCubic }
            }
            NumberAnimation { target: slotLoader; property: "shift"; to: 0; duration: 480; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.05, 0.7, 0.1, 1, 1, 1] }
        }

        ParallelAnimation {
            id: leaveAnim
            property real to: 0
            NumberAnimation { target: slotLoader; property: "opacity"; to: 0; duration: 90; easing.type: Easing.OutQuad }
            NumberAnimation { target: slotLoader; property: "shift"; to: leaveAnim.to; duration: 160; easing.type: Easing.OutCubic }
            onFinished: slotLoader.rest()
        }

        function syncKeepAliveCount() {
            let want = slotLoader.itemKeepAlive;
            if (want === slotLoader._keepAliveCounted) return;
            slotLoader._keepAliveCounted = want;
            if (slotLoader.slotHost) {
                slotLoader.slotHost.keepAliveCount += want ? 1 : -1;
            }
        }

        onSlotCurrentChanged: {
            if (slotCurrent) pendingRelease = false;
        }

        onItemKeepAliveChanged: {
            syncKeepAliveCount();
            if (!itemKeepAlive && pendingRelease && !slotCurrent) {
                pendingRelease = false;
                release();
            }
        }

        Component.onDestruction: {
            if (_keepAliveCounted && slotHost) {
                _keepAliveCounted = false;
                slotHost.keepAliveCount = Math.max(0, slotHost.keepAliveCount - 1);
            }
        }

        function ensureLoaded() {
            if (status === Loader.Null && slotFile !== "") {
                let props = {
                    "rootObj": popup,
                    "tabIndex": slotTabIndex
                };
                if (slotSubTabIndex >= 0) {
                    props["subTabIndex"] = Qt.binding(() => slotLoader.slotSubTabIndex);
                }
                setSource(Qt.resolvedUrl(slotFile), props);
            }
        }

        function release() {
            if (status === Loader.Null) return;
            popup.setSlotLoaded(slot, false);
            source = "";
        }

        onStatusChanged: {
            if (status === Loader.Ready) popup.setSlotLoaded(slot, true);
            if (status === Loader.Error) {
                console.warn("Guide tab failed to load:", source);
            }
        }

        Connections {
            target: popup
            enabled: slotLoader.slotEnabled
            function onRequestLoad(slot) {
                if (slot === slotLoader.slot) slotLoader.ensureLoaded();
            }
            function onReleaseTab(slot) {
                if (slot !== slotLoader.slot || (popup.visible && slot === popup.currentSlot)) return;
                if (slotLoader.itemKeepAlive) {
                    slotLoader.pendingRelease = true;
                    return;
                }
                slotLoader.release();
            }
            function onPageChanged(from, to) {
                if (to === slotLoader.slot) slotLoader.enter(from !== "");
                else if (from === slotLoader.slot && slotLoader.slotLeaving) slotLoader.leave();
                else slotLoader.rest();
            }
        }
    }

    opacity: popup.introContent
    scale: 0.95 + (0.05 * popup.introContent)
    transform: Translate { y: popup.s(20) * (1.0 - popup.introContent) }

    GuideHeader {
        id: pageHeader
        popup: contentArea.popup
        page: contentArea.page
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
    }

    Item {
        id: body
        clip: popup.leavingSlot !== ""
        anchors.top: pageHeader.bottom
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
    Repeater {
        id: contentRepeater
        model: popup.tabsDefinition
        delegate: Item {
            id: tabContentWrapper
            x: 0
            y: 0

            property int parentTabIndex: index
            property int tabIndex: parentTabIndex
            property var tabData: popup.tabsModel[index]
            property bool hasSubtabs: !!tabData.subtabs
            property alias singleLoader: singleTabLoader
            property alias subLoadersRepeater: subRepeat
            function currentItem() {
                if (hasSubtabs) {
                    let sub = subRepeat.itemAt(popup.currentSubTab);
                    return sub ? sub.item : null;
                }
                return singleTabLoader.item;
            }

            property bool isCurrent: popup.currentTab === parentTabIndex
            property int keepAliveCount: 0
            readonly property bool leaving: popup.leavingSlot.startsWith(popup.tabsDefinition[parentTabIndex].key + "|")
            enabled: isCurrent || leaving
            visible: isCurrent || leaving || keepAliveCount > 0

            Binding {
                target: tabContentWrapper
                property: "width"
                value: body.width
                when: tabContentWrapper.visible
            }

            Binding {
                target: tabContentWrapper
                property: "height"
                value: body.height
                when: tabContentWrapper.visible
            }

            TabSlotLoader {
                id: singleTabLoader
                slotHost: tabContentWrapper
                slotTabIndex: tabContentWrapper.parentTabIndex
                slotSubTabIndex: -1
                slotFile: tabContentWrapper.tabData.file || ""
                slotEnabled: !tabContentWrapper.hasSubtabs
                slotCurrent: tabContentWrapper.isCurrent
            }

            Repeater {
                id: subRepeat
                model: ScriptModel {
                    values: tabContentWrapper.hasSubtabs ? tabContentWrapper.tabData.subtabs.map(st => st.key) : []
                }

                delegate: TabSlotLoader {
                    id: subTabLoader
                    slotHost: tabContentWrapper
                    required property int index
                    required property string modelData
                    slotTabIndex: tabContentWrapper.parentTabIndex
                    slotSubTabIndex: index
                    slotSubKey: modelData
                    slotFile: (tabContentWrapper.tabData.subtabs.find(st => st.key === modelData) || {}).file || ""
                    slotEnabled: true
                    slotCurrent: popup.currentTab === tabContentWrapper.parentTabIndex && popup.currentSubTab === index
                }
            }
        }
    }
    }

    Rectangle {
        id: searchOverlay
        anchors.fill: parent
        color: Qt.alpha(ThemeBackend.base, ThemeBackend.elementOpacity)
        topRightRadius: !I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
        bottomRightRadius: !I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
        topLeftRadius: I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
        bottomLeftRadius: I18n.rtl ? ThemeBackend.clampedBorderRadius : 0
        property real reveal: popup.searchActive ? 1.0 : 0.0
        Behavior on reveal { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }
        visible: popup.searchActive || reveal > 0.001
        opacity: reveal
        z: 10

        WallpaperBlur {
            z: -1
            anchors.fill: parent
            standalone: true
            surfaceEnabled: searchOverlay.visible
            topLeftRadius: parent.topLeftRadius
            topRightRadius: parent.topRightRadius
            bottomLeftRadius: parent.bottomLeftRadius
            bottomRightRadius: parent.bottomRightRadius
        }

        Item {
            id: header
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: contentArea.searchHeaderHeight
            transform: Translate { y: popup.s(-10) * (1.0 - searchOverlay.reveal) }

            Input {
                id: searchField
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: popup.s(12)
                anchors.rightMargin: popup.s(12)
                implicitHeight: popup.s(40)
                height: popup.s(40)
                leadingIcon: "󰍉"
                placeholderText: I18n.t("guide.search.placeholder", "Search settings...")
                showClearButton: true
                fontPixelSize: popup.s(12)
                baseColor: Qt.alpha(ThemeBackend.surface0, 0.6)
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.text
                subTextColor: ThemeBackend.subtext0
                borderColor: Qt.alpha(ThemeBackend.surface2, 0.4)
                cornerRadius: ThemeBackend.borderRadius

                onTextEdited: (txt) => {
                    popup.searchQuery = txt;
                    popup.searchSelectedIndex = 0;
                }
                onCleared: {
                    popup.searchQuery = "";
                    popup.searchSelectedIndex = 0;
                }

                Keys.onEscapePressed: (event) => {
                    if (popup.searchQuery !== "") {
                        searchField.text = "";
                        popup.searchQuery = "";
                    } else {
                        popup.closeSearch();
                    }
                    event.accepted = true;
                }
                Keys.onDownPressed: (event) => { popup.navigateSearch(1); event.accepted = true; }
                Keys.onUpPressed: (event) => { popup.navigateSearch(-1); event.accepted = true; }
                Keys.onReturnPressed: (event) => { popup.activateSelectedSearch(); event.accepted = true; }
                Keys.onEnterPressed: (event) => { popup.activateSelectedSearch(); event.accepted = true; }
            }
        }

        GuideSearchResults {
            id: resultsList
            popup: contentArea.popup
            anchors.top: header.bottom
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: popup.s(12)
            anchors.rightMargin: popup.s(12)
            anchors.bottomMargin: popup.s(8)
            transform: Translate { y: popup.s(12) * (1.0 - searchOverlay.reveal) }
        }
    }
}
