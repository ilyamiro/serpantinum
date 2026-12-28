import QtQuick
import QtQuick.Layouts
import "../../../reusables"
import "../../../"
import "../../"

BarFaceBase {
    id: root

    readonly property color moduleAccent: themeAccent("prayer")
    readonly property string prayerStyle: String(readSetting("prayerStyle", "", "default"))
    readonly property bool isMinimal: prayerStyle === "minimal"
    readonly property string barPosition: (barWindow && barWindow.barPosition) ? String(barWindow.barPosition) : "top"
    readonly property bool isBottomBar: !isVertical && barPosition === "bottom"
    readonly property bool isRightSideBar: isVertical && barPosition === "right"
    readonly property bool isLoading: !isPreview && Prayer.isLoading && !Prayer.isReady
    readonly property bool isUnavailable: !isPreview && !Prayer.isReady
    readonly property string previewName: I18n.t("prayer.fajr", "Fajr")
    readonly property string previewCountdown: Prayer.formatCountdown(4980)

    readonly property string displayName: {
        if (root.isPreview) return root.previewName;
        if (Prayer.isReady && Prayer.nextPrayerName !== "") return Prayer.nextPrayerName;
        return "--";
    }
    readonly property string displayCountdown: {
        if (root.isPreview) return root.previewCountdown;
        if (Prayer.isReady && Prayer.countdownText !== "") return Prayer.countdownText;
        return "--";
    }

    readonly property int iconSize: isVertical ? s(isCompact ? 16 : 18) : s(isCompact ? 18 : 20)
    readonly property int nameFontSize: isVertical ? s(isCompact ? 9 : (isMinimal ? 9 : 10)) : s(isCompact ? 12 : (isMinimal ? 12 : 14))
    readonly property int countdownFontSize: isVertical ? s(isCompact ? 8 : 9) : s(isCompact ? 11 : (isMinimal ? 11 : 13))
    readonly property real contentSpacing: isVertical
        ? s(isCompact ? 1 : (isMinimal ? 1 : 2))
        : s(isCompact ? 4 : (isMinimal ? 4 : 7))

    property real lengthPadding: isVertical ? s(isCompact ? 10 : 12) : s(isCompact ? 10 : (isMinimal ? 10 : 12))
    property bool isFaceVisible: isPreview || Prayer.prayerEnabled
    readonly property real targetLength: isFaceVisible ? (isVertical ? prayerLayout.implicitHeight : prayerLayout.implicitWidth) + (lengthPadding * 2) : 0

    implicitWidth: isVertical ? Math.max(s(28), prayerLayout.implicitWidth + s(8)) : targetLength
    implicitHeight: isVertical ? targetLength : Math.max(s(24), prayerLayout.implicitHeight + s(8))

    SubscriptionGate {
        target: Prayer
        wanted: root.moduleActive && !root.isPreview && root.activeTarget !== null && Prayer.prayerEnabled
    }

    function openPrayerPopup(action) {
        if (root.isPreview) return;
        let pt = root.anchorPointFor(module ? module : root);
        let scr = barWindow ? barWindow.screen : null;
        if (barWindow && scr) {
            let origin = SurfaceRegistry.windowOrigin(barWindow, scr);
            if (origin && isFinite(Number(origin.x)) && isFinite(Number(origin.y))) {
                pt = Qt.point(pt.x + Number(origin.x), pt.y + Number(origin.y));
            }
        }
        let right = root.isRightSideBar;
        let bottom = root.isBottomBar;
        let side = root.isVertical;
        if (action === "click") {
            PrayerController.click(scr, pt.x, pt.y, right, bottom, side);
        } else {
            PrayerController.itemEntered(scr, pt.x, pt.y, right, bottom, side);
        }
    }

    MouseArea {
        id: prayerMouse
        anchors.fill: parent
        enabled: !root.isPreview && root.isFaceVisible
        hoverEnabled: !root.isPreview
        cursorShape: Qt.PointingHandCursor
        property bool hoverRegistered: false

        onEntered: {
            if (root.isPreview) return;
            prayerMouse.hoverRegistered = true;
            root.openPrayerPopup("enter");
        }
        onExited: {
            if (!prayerMouse.hoverRegistered) return;
            prayerMouse.hoverRegistered = false;
            PrayerController.itemExited();
        }
        onClicked: {
            if (root.isPreview) return;
            root.openPrayerPopup("click");
        }
        Component.onDestruction: {
            if (prayerMouse.hoverRegistered) {
                PrayerController.itemExited();
            }
        }
    }

    AxisFlow {
        id: prayerLayout
        vertical: root.isVertical
        horizontalItemAlignment: Grid.AlignHCenter
        verticalItemAlignment: Grid.AlignVCenter
        anchors.centerIn: parent
        spacing: root.contentSpacing

        LoaderIcon {
            width: root.iconSize
            height: root.iconSize
            accentColor: root.moduleAccent
            running: root.isLoading
            visible: root.isLoading
        }

        Text {
            id: iconText
            text: "󱠧"
            font.family: ThemeBackend.iconFont
            font.pixelSize: root.iconSize
            color: root.isUnavailable ? ThemeBackend.subtext0 : root.moduleAccent
            visible: !root.isLoading
        }

        Text {
            id: nameText
            text: root.displayName
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.nameFontSize
            font.weight: root.isMinimal ? Font.Medium : Font.DemiBold
            color: root.isUnavailable ? ThemeBackend.subtext0 : (root.isMinimal ? ThemeBackend.subtext0 : ThemeBackend.text)
            visible: text !== ""
        }

        Text {
            id: countdownText
            text: root.displayCountdown
            font.family: ThemeBackend.fontFamily
            font.pixelSize: root.countdownFontSize
            font.weight: Font.Medium
            color: root.isUnavailable ? ThemeBackend.subtext0 : (root.isMinimal ? ThemeBackend.subtext0 : root.moduleAccent)
            visible: text !== ""
        }
    }
}
