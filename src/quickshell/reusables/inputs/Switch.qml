import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../"
import "../../"

Item {
    id: root
    implicitWidth: Math.max(120, (root.maxNeededWidth > 0 ? root.maxNeededWidth : 28) * (root.options ? root.options.length : 1))
    implicitHeight: 32

    property var options: ["x", "y"]
    property int currentIndex: 0

    property color accentColor: ThemeBackend.blue
    property color baseColor: "#1affffff"
    property color textColor: ThemeBackend.text
    property color activeTextColor: ThemeBackend.crust

    property int cornerRadius: 8
    property int smallRadius: 2
    property string fontFamily: ThemeBackend.fontFamily
    property int fontPixelSize: 11
    property int minFontPixelSize: 7
    property real horizontalPadding: 10
    property bool enabled: true
    property string switchSound: "reusables/switch/sfx.wav"

    signal valueChanged(int index, string value)
    signal toggled(int index)
    signal clicked()

    property real flashOpacity: 0.0
    property real popScale: 1.0
    readonly property bool glassActive: baseGlass.active

    property int itemsRevision: 0
    property real maxNeededWidth: 0
    property real totalNeededWidth: 0
    property var allocatedWidths: []

    function recalculateLayout() {
        var count = root.options ? root.options.length : 0;
        if (count === 0) {
            root.allocatedWidths = [];
            return;
        }

        var needs = [];
        var totalNeeded = 0;
        var maxNeeded = 0;

        for (var i = 0; i < count; i++) {
            var it = tabsRepeater.itemAt(i);
            var req = it ? it.fitWidth : 28;
            needs.push(req);
            totalNeeded += req;
            if (req > maxNeeded) {
                maxNeeded = req;
            }
        }

        root.maxNeededWidth = maxNeeded;
        root.totalNeededWidth = totalNeeded;

        var availableW = root.width;
        if (availableW <= 0) {
            availableW = Math.max(120, maxNeeded * count);
        }

        var equalW = availableW / count;
        var widths = [];

        if (maxNeeded <= equalW) {
            for (var i = 0; i < count; i++) {
                widths.push(equalW);
            }
        } else if (availableW >= totalNeeded) {
            var totalDeficit = 0;
            var totalSurplus = 0;

            for (var i = 0; i < count; i++) {
                if (needs[i] > equalW) {
                    totalDeficit += (needs[i] - equalW);
                } else {
                    totalSurplus += (equalW - needs[i]);
                }
            }

            var f = totalSurplus > 0 ? (totalDeficit / totalSurplus) : 0;
            if (f > 1.0) f = 1.0;

            for (var i = 0; i < count; i++) {
                if (needs[i] > equalW) {
                    widths.push(needs[i]);
                } else {
                    widths.push(equalW - f * (equalW - needs[i]));
                }
            }
        } else {
            for (var i = 0; i < count; i++) {
                widths.push(totalNeeded > 0 ? (availableW * (needs[i] / totalNeeded)) : equalW);
            }
        }

        root.allocatedWidths = widths;
        if (root.width > 0) Qt.callLater(root.settle);
    }

    property bool settled: false
    function settle() { settled = true; }

    property int highlightIndex: currentIndex

    onWidthChanged: recalculateLayout()
    onOptionsChanged: recalculateLayout()
    onFontPixelSizeChanged: recalculateLayout()

    property real bgOpacity: 1.0
    function withBgOpacity(c) { return Qt.rgba(c.r, c.g, c.b, c.a * root.bgOpacity); }

    Rectangle {
        id: bgShape
        anchors.fill: parent
        radius: root.cornerRadius
        color: ThemeBackend.liquidGlass ? "transparent" : root.withBgOpacity(root.baseColor)
        clip: !baseGlass.active
        opacity: root.enabled ? 1.0 : 0.5

        Behavior on color { ColorAnimation { duration: 150 } }
        Behavior on opacity { NumberAnimation { duration: 150 } }

        scale: root.popScale
        Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.OutQuint } }

        GlassFill {
            id: baseGlass
            anchors.fill: parent
            radius: root.cornerRadius
            tintColor: root.baseColor
            tintAmount: 0.22 * root.bgOpacity
        }

        readonly property Item currentTabItem: (root.itemsRevision >= 0 && tabsRepeater && root.options && root.currentIndex >= 0 && root.currentIndex < tabsRepeater.count)
            ? tabsRepeater.itemAt(root.currentIndex)
            : null
        readonly property real hlTopLeftRadius: (!I18n.rtl ? root.currentIndex === 0 : root.currentIndex === root.options.length - 1) ? root.cornerRadius : root.smallRadius
        readonly property real hlBottomLeftRadius: (!I18n.rtl ? root.currentIndex === 0 : root.currentIndex === root.options.length - 1) ? root.cornerRadius : root.smallRadius
        readonly property real hlTopRightRadius: (!I18n.rtl ? root.currentIndex === root.options.length - 1 : root.currentIndex === 0) ? root.cornerRadius : root.smallRadius
        readonly property real hlBottomRightRadius: (!I18n.rtl ? root.currentIndex === root.options.length - 1 : root.currentIndex === 0) ? root.cornerRadius : root.smallRadius

        readonly property bool lensGlassActive: activeTabHighlightLoader.item !== null && activeTabHighlightLoader.item.glassActive

        Rectangle {
            id: solidHighlight
            visible: !bgShape.lensGlassActive && bgShape.currentTabItem !== null
            y: 0
            height: bgShape.height
            property real itemWidth: root.allocatedWidths[root.currentIndex] || 0
            x: Math.max(0, morph.start)
            width: Math.max(0, Math.min(bgShape.width, morph.start + morph.stretch + itemWidth) - x)
            z: 0
            color: root.accentColor
            radius: root.cornerRadius

            Behavior on itemWidth { enabled: root.settled; NumberAnimation { duration: 250; easing.type: Easing.OutExpo } }
            Behavior on color { ColorAnimation { duration: 150 } }

            StretchSpring {
                id: morph
                animated: root.settled
                reach: root.width / Math.max(1, root.allocatedWidths.length)
                target: {
                    let before = 0;
                    for (let i = 0; i < root.allocatedWidths.length; i++) {
                        if (I18n.rtl ? i > root.currentIndex : i < root.currentIndex) before += root.allocatedWidths[i];
                    }
                    return before;
                }
            }
        }

        Loader {
            id: activeTabHighlightLoader
            z: bgShape.lensGlassActive ? 2 : 0
            active: ThemeBackend.liquidGlass
            sourceComponent: Component {
                GlassLens {
                    shown: bgShape.currentTabItem !== null
                    targetX: bgShape.currentTabItem ? bgShape.currentTabItem.x : 0
                    targetY: 0
                    targetWidth: bgShape.currentTabItem ? bgShape.currentTabItem.width : 0
                    targetHeight: bgShape.height
                    topLeftRadius: bgShape.hlTopLeftRadius
                    bottomLeftRadius: bgShape.hlBottomLeftRadius
                    topRightRadius: bgShape.hlTopRightRadius
                    bottomRightRadius: bgShape.hlBottomRightRadius
                    tintColor: root.accentColor
                    tintAmount: 0.4
                    shadow: 1
                    restPress: 0.35
                    pulse: Math.min(1, root.flashOpacity * 2.5)
                    magnify: 1000
                    maxMagnify: 0.16
                    fastDuration: 200
                    slowDuration: 350
                    liftDuration: 250
                }
            }
        }

        Row {
            id: tabsRow
            layoutDirection: I18n.layoutDirection
            anchors.fill: parent
            spacing: 0
            z: bgShape.lensGlassActive ? 3 : 1

            Repeater {
                id: tabsRepeater
                model: root.options
                onCountChanged: root.recalculateLayout()
                onItemAdded: root.itemsRevision++
                onItemRemoved: root.itemsRevision++

                Item {
                    id: optionItem
                    required property string modelData
                    required property int index

                    readonly property real fitWidth: Math.max(28, Math.ceil(optMetrics.width) + root.horizontalPadding * 2)

                    width: (root.allocatedWidths && root.allocatedWidths.length > optionItem.index)
                        ? root.allocatedWidths[optionItem.index]
                        : (root.options && root.options.length > 0 ? (parent.width / root.options.length) : 0)
                    height: parent.height

                    Component.onCompleted: root.recalculateLayout()

                    TextMetrics {
                        id: optMetrics
                        font.family: root.fontFamily
                        font.weight: Font.Normal
                        font.pixelSize: root.fontPixelSize
                        text: optionItem.modelData
                        onWidthChanged: root.recalculateLayout()
                    }

                    Rectangle {
                        anchors.fill: parent
                        topLeftRadius: optionItem.index === 0 ? root.cornerRadius : root.smallRadius
                        bottomLeftRadius: optionItem.index === 0 ? root.cornerRadius : root.smallRadius
                        topRightRadius: optionItem.index === root.options.length - 1 ? root.cornerRadius : root.smallRadius
                        bottomRightRadius: optionItem.index === root.options.length - 1 ? root.cornerRadius : root.smallRadius
                        color: (root.currentIndex === optionItem.index || optionGlass.active) ? "transparent" : (optionMa.containsMouse ? "#1affffff" : "transparent")
                        Behavior on color { ColorAnimation { duration: 250 } }

                        GlassFill {
                            id: optionGlass
                            anchors.fill: parent
                            topLeftRadius: parent.topLeftRadius
                            topRightRadius: parent.topRightRadius
                            bottomLeftRadius: parent.bottomLeftRadius
                            bottomRightRadius: parent.bottomRightRadius
                            allowed: !!root && optionMa.containsMouse && root.enabled && root.currentIndex !== optionItem.index
                            tintColor: root ? root.textColor : "transparent"
                            tintAmount: 0.12
                            tintStrength: 1.0
                            press: optionMa.pressed ? 0.8 : 0.25
                        }
                    }

                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: root.horizontalPadding
                        anchors.rightMargin: root.horizontalPadding
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: optionItem.modelData
                        font.family: root.fontFamily
                        font.weight: Font.Normal
                        font.pixelSize: root.fontPixelSize
                        fontSizeMode: Text.Fit
                        minimumPixelSize: root.minFontPixelSize
                        color: (root.currentIndex === optionItem.index && !ThemeBackend.liquidGlass) ? root.activeTextColor : root.textColor
                        Behavior on color { ColorAnimation { duration: 250 } }
                    }

                    MouseArea {
                        id: optionMa
                        anchors.fill: parent
                        enabled: root.enabled
                        hoverEnabled: true
                        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

                        onClicked: {
                            if (!root.enabled) return;
                            if (root.currentIndex !== optionItem.index) {
                                root.currentIndex = optionItem.index;
                                root.valueChanged(optionItem.index, optionItem.modelData);
                                root.toggled(optionItem.index);
                            }
                            btnPopAnim.start();
                            root.flashOpacity = 0.2;
                            btnFlashAnim.start();
                            Sounds.playSfx(root.switchSound);
                            root.clicked();
                        }
                    }
                }
            }
        }

        Rectangle {
            anchors.fill: parent
            radius: root.cornerRadius
            color: "#ffffff"
            opacity: root.flashOpacity
            visible: !baseGlass.active && root.flashOpacity > 0.001
            z: 2
        }

        NumberAnimation {
            id: btnFlashAnim
            target: root
            property: "flashOpacity"
            to: 0
            duration: 400
            easing.type: Easing.OutExpo
        }
    }

    SequentialAnimation {
        id: btnPopAnim
        NumberAnimation { target: root; property: "popScale"; to: 1.04; duration: 100; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "popScale"; to: 1.0; duration: 400; easing.type: Easing.OutQuint }
    }
}
