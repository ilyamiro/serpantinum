import QtQuick
import QtQuick.Layouts
import "../../reusables"
import "../plugins"

ThemeTabState {
    id: themeTabRoot

    property alias fontDropdown: appearanceSection.fontDropdown
    property alias scrollView: scrollView

    property real gridAvailableWidth: Math.max(0, scrollView.contentColumn.width - rootObj.s(24))
    property real tileWidth: Math.max(rootObj.s(80), (gridAvailableWidth - 3 * rootObj.s(10)) / 4)

    onVisibleChanged: {
        if (!visible) {
            if (fontDropdown.isOpen) fontDropdown.closePopup();
            if (themeEditorLoader.item) themeEditorLoader.item.close();
        }
    }

    function openThemeEditorForNew() {
        themeEditorLoader.active = true;
        themeEditorLoader.item.openForNew();
    }

    Loader {
        id: themeEditorLoader
        active: false
        sourceComponent: ThemeEditor {
            rootObj: themeTabRoot.rootObj
            tileWidth: themeTabRoot.tileWidth
            onSaveRequested: function(themeObj) {
                themeTabRoot.saveCustomTheme(themeObj);
                themeTabRoot.applyPreset(themeObj);
            }
            onClosed: Qt.callLater(function() {
                if (!opened) themeEditorLoader.active = false;
            })
        }
    }

    GuideScrollView {
        id: scrollView
        rootObj: themeTabRoot.rootObj

        ThemeCommunityBanner { tab: themeTabRoot; scrollView: scrollView }

        ThemeAppearanceSection { id: appearanceSection; tab: themeTabRoot }

        ThemeChristmasRow { tab: themeTabRoot; scrollView: scrollView }

        ThemePresetsSection { tab: themeTabRoot; scrollView: scrollView }

        PluginCards { page: "appearance"; tab: themeTabRoot }
    }
}
