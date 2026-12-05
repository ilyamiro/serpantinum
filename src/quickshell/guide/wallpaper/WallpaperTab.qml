import QtQuick
import QtQuick.Layouts
import "../../"
import "../../reusables"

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

        WallpaperDirRow { id: wallpaperDirRow; tab: wallpaperTabRoot }

        WallpaperSearchProviderRow { id: searchProviderRow; tab: wallpaperTabRoot }

        PickerStyleRow { tab: wallpaperTabRoot }

        WallpaperCarouselSection { tab: wallpaperTabRoot }

        TransitionModeRow { tab: wallpaperTabRoot }

        TransitionEffectsSection { tab: wallpaperTabRoot }
    }
}
