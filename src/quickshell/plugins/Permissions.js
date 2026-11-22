.pragma library

var catalogue = [
    { id: "media", icon: "󰎈", label: "Media", desc: "See the current track and control playback" },
    { id: "audio", icon: "󰕾", label: "Audio", desc: "Read and change the volume and see audio devices" },
    { id: "system", icon: "󰍛", label: "System information", desc: "Read CPU, memory, temperature, disk and battery state" },
    { id: "network", icon: "󰤨", label: "Network", desc: "See network state and make internet requests" },
    { id: "weather", icon: "󰖐", label: "Weather", desc: "Read the current weather" },
    { id: "location", icon: "󰍎", label: "Location", desc: "Read your approximate location" },
    { id: "compositor", icon: "󰖲", label: "Windows and workspaces", desc: "See windows and workspaces and switch between them" },
    { id: "notifications", icon: "󰂚", label: "Notifications", desc: "Read, clear and mute notifications" },
    { id: "clipboard", icon: "󰅍", label: "Clipboard", desc: "Read the clipboard history and copy text" },
    { id: "wallpaper", icon: "󰸉", label: "Wallpaper", desc: "See and change the wallpaper" },
    { id: "theme-control", icon: "󰏘", label: "Theme control", desc: "Switch theme presets and the Matugen colors" },
    { id: "power", icon: "󰐥", label: "Power", desc: "Lock, suspend, restart, power off and log out" },
    { id: "shell-settings", icon: "󰒓", label: "Shell settings", desc: "Read and change the global shell settings" },
    { id: "ipc", icon: "󰘦", label: "Shell commands", desc: "Call other IPC targets of the shell" },
    { id: "exec", icon: "󰆍", label: "Run programs", desc: "Run any program with your user rights" }
];

function list() {
    return catalogue.map(function (p) {
        return {
            id: p.id,
            icon: p.icon,
            labelKey: "plugins.permissions." + p.id + ".label",
            label: p.label,
            descKey: "plugins.permissions." + p.id + ".desc",
            desc: p.desc
        };
    });
}

function find(id) {
    var all = list();
    for (var i = 0; i < all.length; i++) {
        if (all[i].id === id) return all[i];
    }
    return null;
}
