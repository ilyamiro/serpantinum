import QtQuick
import "../"
import "../../"

Item {
    id: root
    clip: true
    visible: Lyrics.hasLyrics

    function s(val) {
        return (typeof Scaler !== "undefined") ? Scaler.s(val) : val;
    }

    property bool animate: false
    property bool userScrolling: false
    property real dragStartY: 0

    property real sideMargin: root.s(4)
    property real baseActiveFont: root.s(16)
    property real lineHeight: Math.max(root.s(24), baseActiveFont * 1.4)
    property real lineSpacing: Math.max(root.s(4), baseActiveFont * 0.25)
    readonly property real itemStep: lineHeight + lineSpacing

    property string alignment: "left"
    readonly property int effectiveHorizontalAlignment: {
        if (root.alignment === "center" || root.alignment === "middle") return Text.AlignHCenter;
        if (root.alignment === "right") return Text.AlignRight;
        return Text.AlignLeft;
    }
    readonly property int effectiveTransformOrigin: {
        if (root.alignment === "center" || root.alignment === "middle") return Item.Center;
        if (root.alignment === "right") return Item.Right;
        return Item.Left;
    }

    property int linesBehind: -1
    property int linesAfter: -1
    property int lyricsBehind: -1
    property int lyricsAfter: -1
    readonly property int effectiveLinesBehind: root.linesBehind >= 0 ? root.linesBehind : root.lyricsBehind
    readonly property int effectiveLinesAfter: root.linesAfter >= 0 ? root.linesAfter : root.lyricsAfter

    property real inactiveOpacity: -1

    property color activeLineColor: (typeof ThemeBackend !== "undefined" && ThemeBackend.mauve) ? ThemeBackend.mauve : "#cba6f7"
    property color inactiveLineColor: (typeof ThemeBackend !== "undefined" && ThemeBackend.text) ? ThemeBackend.text : "#cdd6f4"
    property string fontFamily: (typeof ThemeBackend !== "undefined" && ThemeBackend.fontFamily) ? ThemeBackend.fontFamily : "sans-serif"
    property int fontWeight: Font.Bold
    property real centerRatio: 0.44
    // Pronunciation (romaji, pinyin, ...) under lines written in another script
    property bool showRomanization: true

    property real activeItemCenterY: 0
    // Line under the pointer while tap-to-sync is armed: drawn as the one that would be set
    property int hoveredLine: -1

    readonly property real autoY: {
        let center = root.height * root.centerRatio;
        if (Lyrics.unsynced && Lyrics.hasLyrics) {
            // No timestamps: move through the text as the song goes on
            let colH = lyricsColumn.height;
            return center - (root.lineHeight / 2) - Math.max(0, colH - root.lineHeight) * Lyrics.unsyncedProgress;
        }
        if (Lyrics.currentIndex >= 0 && Lyrics.hasLyrics) {
            if (root.activeItemCenterY > 0) {
                return center - root.activeItemCenterY;
            }
            if (lyricsRepeater && lyricsRepeater.count > Lyrics.currentIndex) {
                let it = lyricsRepeater.itemAt(Lyrics.currentIndex);
                if (it && (Lyrics.currentIndex === 0 || it.y > 0)) {
                    return center - (it.y + it.height / 2);
                }
            }
            return center - (Lyrics.currentIndex * root.itemStep + root.lineHeight / 2);
        }
        return center - (root.lineHeight / 2);
    }

    property real targetY: autoY

    function clampY(val) {
        let center = root.height * root.centerRatio;
        let colH = lyricsColumn.height;
        if (colH <= 0) return val;

        let maxScrollY = center - (root.lineHeight / 2) + root.s(40);
        let minScrollY = center - colH + (root.lineHeight / 2) - root.s(40);

        if (minScrollY > maxScrollY) {
            return center - (root.lineHeight / 2);
        }
        return Math.max(minScrollY, Math.min(maxScrollY, val));
    }

    function scrollBy(delta) {
        if (!Lyrics.hasLyrics || !Lyrics.lyrics || Lyrics.lyrics.length === 0) return;

        let step = Math.max(root.s(20), root.itemStep);
        let scrollAmount = (delta / 120.0) * step * 1.5;

        root.userScrolling = true;
        root.animate = true;
        userScrollTimer.restart();

        root.targetY = root.clampY(root.targetY + scrollAmount);
    }

    function returnToPlayingLine() {
        userScrollTimer.stop();
        root.userScrolling = false;
        root.animate = true;
        root.targetY = root.autoY;
    }

    function seekToTimestamp(t) {
        let p = (typeof Lyrics !== "undefined" && Lyrics.player) ? Lyrics.player : ((typeof MprisController !== "undefined" && MprisController.activePlayer) ? MprisController.activePlayer : null);
        if (p && p.canSeek) {
            p.position = t;
            if (typeof Lyrics !== "undefined") {
                Lyrics.noteSeek(t);
            }
            if (typeof MprisController !== "undefined") {
                MprisController.livePosition = t;
            }
        }
    }

    function hitLineAt(mx, my) {
        let localY = my - scrollContainer.y;
        let item = lyricsColumn.childAt(mx, localY);
        if (!item || !item.lineTextItem) return null;
        let lt = item.lineTextItem;
        if (!lt.visible) return null;
        if (mx >= lt.x && mx <= lt.x + lt.width) return item;
        return null;
    }

    Timer {
        id: userScrollTimer
        interval: 4000
        repeat: false
        onTriggered: {
            root.returnToPlayingLine();
        }
    }

    Connections {
        target: Lyrics
        function onLyricsChanged() {
            userScrollTimer.stop();
            root.userScrolling = false;
            root.animate = false;
            root.activeItemCenterY = 0;
            root.targetY = root.autoY;
        }
        function onCurrentIndexChanged() {
            if (root.activeItemCenterY > 0) {
                root.animate = true;
            }
            if (Lyrics.currentIndex >= 0 && lyricsRepeater && lyricsRepeater.count > Lyrics.currentIndex) {
                let it = lyricsRepeater.itemAt(Lyrics.currentIndex);
                if (it && (Lyrics.currentIndex === 0 || it.y > 0)) {
                    root.activeItemCenterY = it.y + it.height / 2;
                }
            }
            if (!root.userScrolling) {
                root.targetY = root.autoY;
            }
        }
    }

    onHeightChanged: {
        if (!root.userScrolling) {
            root.targetY = root.autoY;
        }
    }

    onAutoYChanged: {
        if (!root.userScrolling) {
            root.targetY = root.autoY;
        }
    }

    WheelHandler {
        id: wheelHandler
        target: null
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: function(event) {
            let delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
            if (delta === 0) return;
            root.scrollBy(delta);
        }
    }

    TapHandler {
        id: rightClickHandler
        target: null
        acceptedButtons: Qt.RightButton
        onTapped: {
            root.returnToPlayingLine();
        }
    }

    Item {
        id: scrollContainer
        width: parent.width
        height: lyricsColumn.height
        y: root.targetY

        Behavior on y {
            enabled: root.animate
            NumberAnimation {
                duration: 650
                easing.type: Easing.OutCubic
                onRunningChanged: {
                    if (!running && !root.userScrolling) {
                        root.animate = false;
                    }
                }
            }
        }

        Column {
            id: lyricsColumn
            width: parent.width
            spacing: root.lineSpacing

            Repeater {
                id: lyricsRepeater
                model: Lyrics.lyrics

                delegate: Item {
                    id: lineDelegate
                    width: lyricsColumn.width
                    height: Math.max(root.lineHeight, lineBlock.implicitHeight)
                    readonly property alias lineTextItem: lineText
                    readonly property var lineData: modelData
                    readonly property int lineIndex: index

                    readonly property bool isCurrent: index === Lyrics.currentIndex
                    readonly property bool inViewport: {
                        let screenY = y + scrollContainer.y;
                        let margin = root.s(120);
                        return screenY + height >= -margin && screenY <= root.height + margin;
                    }

                    readonly property bool isWithinRange: {
                        if (root.userScrolling || Lyrics.unsynced) return true;
                        let behind = root.effectiveLinesBehind;
                        let after = root.effectiveLinesAfter;
                        if (behind < 0 && after < 0) return true;

                        let cur = (typeof Lyrics !== "undefined" && Lyrics.currentIndex >= 0) ? Lyrics.currentIndex : 0;
                        let diff = index - cur;
                        if (diff < 0) {
                            return behind < 0 || (-diff) <= behind;
                        } else if (diff > 0) {
                            return after < 0 || diff <= after;
                        }
                        return true;
                    }

                    Component.onCompleted: {
                        if (isCurrent && (index === 0 || y > 0)) {
                            root.activeItemCenterY = y + height / 2;
                        }
                    }

                    onIsCurrentChanged: {
                        if (isCurrent && (index === 0 || y > 0)) {
                            root.activeItemCenterY = y + height / 2;
                        }
                    }

                    onYChanged: {
                        if (isCurrent && (index === 0 || y > 0)) {
                            root.activeItemCenterY = y + height / 2;
                        }
                    }

                    onHeightChanged: {
                        if (isCurrent && (index === 0 || y > 0)) {
                            root.activeItemCenterY = y + height / 2;
                        }
                    }

                    // Not a Column: lines out of range hide, and must keep their height
                    Item {
                        id: lineBlock
                        width: parent.width
                        implicitHeight: lineText.implicitHeight + (romanText.reading !== "" ? romanText.implicitHeight : 0)
                        height: implicitHeight
                        anchors.verticalCenter: parent.verticalCenter

                    Text {
                        id: lineText
                        width: Math.min(parent.width - (root.sideMargin * 2), implicitWidth)
                        x: {
                            if (root.effectiveHorizontalAlignment === Text.AlignHCenter) {
                                return Math.round((parent.width - width) / 2);
                            }
                            if (root.effectiveHorizontalAlignment === Text.AlignRight) {
                                return parent.width - root.sideMargin - width;
                            }
                            return root.sideMargin;
                        }
                        horizontalAlignment: root.effectiveHorizontalAlignment
                        wrapMode: Text.WordWrap
                        font.family: root.fontFamily
                        font.weight: root.fontWeight
                        font.pixelSize: root.baseActiveFont
                        color: (index === root.hoveredLine || (index === Lyrics.currentIndex && (!modelData.words || modelData.words.length === 0))) ? root.activeLineColor : root.inactiveLineColor
                        opacity: {
                            if (!lineDelegate.isWithinRange) return 0.0;
                            if (index === Lyrics.currentIndex || index === root.hoveredLine) return 1.0;
                            if (root.inactiveOpacity >= 0) return root.inactiveOpacity;
                            return (typeof Lyrics !== "undefined" && typeof Lyrics.getLineOpacity === "function") ? Lyrics.getLineOpacity(index, Lyrics.currentIndex) : 0.4;
                        }
                        visible: opacity > 0.0
                        scale: {
                            if (index === Lyrics.currentIndex) return 1.0;
                            let d = Math.abs(index - Lyrics.currentIndex);
                            if (d === 1) return 0.88;
                            return 0.80;
                        }
                        transformOrigin: root.effectiveTransformOrigin

                        textFormat: (index === Lyrics.currentIndex && modelData.words && modelData.words.length > 0) ? Text.StyledText : Text.PlainText

                        text: {
                            if (index === Lyrics.currentIndex && modelData.words && modelData.words.length > 0) {
                                return Lyrics.renderActiveLineText(modelData, Lyrics.currentPosition, root.activeLineColor, root.inactiveLineColor);
                            }
                            return modelData.text !== "" ? modelData.text : "♪";
                        }

                        Behavior on color {
                            enabled: lineDelegate.inViewport
                            ColorAnimation {
                                duration: 650
                                easing.type: Easing.OutCubic
                            }
                        }

                        Behavior on opacity {
                            enabled: lineDelegate.inViewport
                            NumberAnimation {
                                duration: 650
                                easing.type: Easing.OutCubic
                            }
                        }

                        Behavior on scale {
                            enabled: lineDelegate.inViewport
                            NumberAnimation {
                                duration: 650
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    Text {
                        id: romanText
                        readonly property string reading: (root.showRomanization && modelData.roman) ? String(modelData.roman) : ""
                        visible: reading !== "" && lineText.visible
                        y: lineText.implicitHeight
                        width: Math.min(parent.width - (root.sideMargin * 2), implicitWidth)
                        x: {
                            if (root.effectiveHorizontalAlignment === Text.AlignHCenter) {
                                return Math.round((parent.width - width) / 2);
                            }
                            if (root.effectiveHorizontalAlignment === Text.AlignRight) {
                                return parent.width - root.sideMargin - width;
                            }
                            return root.sideMargin;
                        }
                        horizontalAlignment: root.effectiveHorizontalAlignment
                        wrapMode: Text.WordWrap
                        textFormat: Text.PlainText
                        text: reading
                        font.family: root.fontFamily
                        font.weight: Font.Medium
                        font.pixelSize: Math.round(root.baseActiveFont * 0.62)
                        color: lineText.color
                        opacity: lineText.opacity * 0.7
                        scale: lineText.scale
                        transformOrigin: root.effectiveTransformOrigin
                    }
                    }
                }
            }
        }
    }

    MouseArea {
        id: viewportMouseArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        preventStealing: isDragging
        cursorShape: hoverSeekable ? Qt.PointingHandCursor : Qt.ArrowCursor

        property real startY: 0
        property bool isDragging: false
        property bool hoverSeekable: false
        property var pressedItem: null

        function updateHoverCursor(mx, my) {
            let item = root.hitLineAt(mx, my);
            hoverSeekable = !Lyrics.unsynced && Boolean(item && item.lineData && item.lineData.time !== undefined);
            root.hoveredLine = (Lyrics.tapSyncArmed && item) ? item.lineIndex : -1;
        }

        onEntered: updateHoverCursor(mouseX, mouseY)
        onExited: {
            hoverSeekable = false;
            root.hoveredLine = -1;
        }

        onPressed: mouse => {
            pressedItem = root.hitLineAt(mouse.x, mouse.y);
            if (!pressedItem) {
                mouse.accepted = false;
                return;
            }
            startY = mouse.y;
            root.dragStartY = scrollContainer.y;
            isDragging = false;
        }

        onPositionChanged: mouse => {
            if (pressed) {
                let dy = mouse.y - startY;
                if (!isDragging && Math.abs(dy) > root.s(4)) {
                    isDragging = true;
                    root.userScrolling = true;
                    userScrollTimer.stop();
                    root.animate = false;
                }
                if (isDragging) {
                    let newY = root.clampY(root.dragStartY + dy);
                    scrollContainer.y = newY;
                    root.targetY = newY;
                }
            } else {
                updateHoverCursor(mouse.x, mouse.y);
            }
        }

        onReleased: mouse => {
            if (isDragging) {
                isDragging = false;
                root.animate = true;
                userScrollTimer.restart();
                root.targetY = root.clampY(scrollContainer.y);
            } else if (Lyrics.tapSyncArmed && pressedItem && !Lyrics.unsynced) {
                Lyrics.syncLineToNow(pressedItem.lineIndex);
                root.hoveredLine = -1;
            } else if (!Lyrics.unsynced && pressedItem && pressedItem.lineData && pressedItem.lineData.time !== undefined && !isNaN(pressedItem.lineData.time)) {
                root.seekToTimestamp(pressedItem.lineData.time);
            }
            pressedItem = null;
        }

        onCanceled: {
            if (isDragging) {
                isDragging = false;
                root.animate = true;
                userScrollTimer.restart();
                root.targetY = root.clampY(scrollContainer.y);
            }
            pressedItem = null;
        }
    }
}
