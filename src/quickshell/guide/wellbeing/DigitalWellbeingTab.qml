import QtQuick
import QtQuick.Layouts
import "../../reusables"

WellbeingState {
    id: tabRoot

    property bool crawlingSettings: false
    property bool _crawledSettings: false

    function crawlStep() {
        if (!_crawledSettings) {
            _crawledSettings = true;
            if (!isSettingsView) {
                crawlingSettings = true;
                return true;
            }
        }
        crawlingSettings = false;
        _crawledSettings = false;
        return false;
    }

    Connections {
        target: tabRoot.rootObj || null
        ignoreUnknownSignals: true
        function onHighlightTokenChanged() {
            let sid = tabRoot.rootObj ? String(tabRoot.rootObj.highlightedSettingId || "") : "";
            if (sid.indexOf("wellbeing_") === 0) {
                tabRoot.isSettingsView = true;
            }
        }
    }

    ColumnLayout {
        width: parent.width - rootObj.s(16)
        height: parent.height - rootObj.s(12)
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.topMargin: rootObj.s(8)
        spacing: rootObj.s(8)

        WellbeingHeader { tab: tabRoot }

        WellbeingUndoBar { tab: tabRoot }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            WellbeingDailyView { tab: tabRoot }

            Loader {
                anchors.fill: parent
                active: tabRoot.isWeekView || tabRoot.weekViewFocus > 0.001
                sourceComponent: WellbeingWeekView { tab: tabRoot }
            }

            Loader {
                anchors.fill: parent
                active: tabRoot.isSettingsView || tabRoot.settingsViewFocus > 0.001 || tabRoot.crawlingSettings
                sourceComponent: WellbeingSettingsView { tab: tabRoot }
            }
        }
    }

    Loader {
        active: tabRoot.appPickerMode !== ""
        sourceComponent: WellbeingAppPicker {
            tab: tabRoot
            Component.onCompleted: {
                allApps = tab.installedAppList();
                openPicker();
            }
        }
    }
}
