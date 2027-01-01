import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"
import "../plugins"

WallpaperTabState {
    id: wallpaperTabRoot

    property alias wpDirDropdown: wallpaperDirRow.wpDirDropdown
    property alias searchProviderDropdown: searchProviderRow.providerDropdown

    onVisibleChanged: {
        if (!visible && wpDirDropdown.isOpen) wpDirDropdown.closePopup();
        if (!visible && searchProviderDropdown.isOpen) searchProviderDropdown.closePopup();
    }

    GuideScrollView {
        rootObj: wallpaperTabRoot.rootObj

        WallpaperPreview { tab: wallpaperTabRoot }

        SettingsSection {
            title: I18n.t("guide.sections.wallpaper_picker", "Folder and picker")

            WallpaperDirRow { id: wallpaperDirRow; tab: wallpaperTabRoot }

            WallpaperSearchProviderRow { id: searchProviderRow; tab: wallpaperTabRoot }

            PickerStyleRow { tab: wallpaperTabRoot }
        }

        SettingsSection {
            title: I18n.t("guide.sections.wallpaper_change", "Changing wallpapers")

            WallpaperCarouselSection { tab: wallpaperTabRoot }

            TransitionModeRow { tab: wallpaperTabRoot }

            TransitionEffectsSection { tab: wallpaperTabRoot }
        }

        PluginCards { page: "wallpapers"; tab: wallpaperTabRoot }
    }
}
