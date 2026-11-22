import QtQuick
import Quickshell
import "../../"

QtObject {
    readonly property string current: Wallpaper.screenWallpaperPaths ? Wallpaper.getWallpaperPath("") : ""

    function set(path) {
        let screens = Quickshell.screens;
        for (let i = 0; i < screens.length; i++) Wallpaper.setWallpaper(screens[i].name, String(path), "");
    }
}
