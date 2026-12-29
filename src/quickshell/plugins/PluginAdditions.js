.pragma library

const PLACES = {
    "system.section": { "kind": "file", "window": "system" },
    "system.toggle": { "kind": "file", "window": "system" },
    "system.slider": { "kind": "file", "window": "system" },
    "system.header": { "kind": "button", "window": "system" },
    "network.tab": { "kind": "file", "window": "network" },
    "network.info": { "kind": "file", "window": "network" },
    "volume.tab": { "kind": "file", "window": "volume" },
    "volume.header": { "kind": "button", "window": "volume", "targets": ["output", "input", "app"] },
    "volume.item": { "kind": "button", "window": "volume", "targets": ["output", "input", "app"] },
    "music.tab": { "kind": "file", "window": "music" },
    "music.preset": { "kind": "bands", "window": "music" },
    "music.lyrics": { "kind": "file", "window": "music" },
    "wallpaper.source": { "kind": "file", "window": "wallpaper" },
    "wallpaper.filter": { "kind": "file", "window": "wallpaper" },
    "wallpaper.item": { "kind": "button", "window": "wallpaper", "targets": ["image", "video"] },
    "desktop.menu": { "kind": "button", "window": "desktop" },
    "dock.menu": { "kind": "button", "window": "dock", "targets": ["app", "window"] },
    "dock.item": { "kind": "file", "window": "dock" },
    "screenshot.tool": { "kind": "button", "window": "screenshot" },
    "screenshot.qr": { "kind": "button", "window": "screenshot" }
};

function find(place) {
    return typeof place === "string" && Object.prototype.hasOwnProperty.call(PLACES, place) ? PLACES[place] : null;
}

function bands(value) {
    if (!value || value.length !== 10) return null;
    let out = [];
    for (let i = 0; i < 10; i++) {
        if (typeof value[i] !== "number" || !isFinite(value[i]) || Math.abs(value[i]) > 12) return null;
        out.push(value[i]);
    }
    return out;
}
