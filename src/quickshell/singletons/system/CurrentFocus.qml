pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../../"

RefCountedService {
    id: root

    property string appClass: "Desktop"
    property string windowTitle: ""
    readonly property bool isDesktop: appClass === "Desktop"
    readonly property string appTitle: isDesktop ? I18n.t("guide.wellbeing.desktop") : windowTitle
    readonly property string displayText: appTitle !== "" ? appTitle : appClass
    readonly property bool isFocused: displayText !== ""

    property bool hyprlandEmpty: false

    onActivated: {
        Compositor.subscribe();
        if (Compositor.name === "hyprland" && typeof Hyprland !== "undefined") {
            root.hyprlandEmpty = false;
            _syncHyprlandToplevelTarget();
            Hyprland.refreshToplevels();
        }
        update();
    }

    onDeactivated: {
        hyprlandToplevelConn.target = null;
        Compositor.unsubscribe();
    }

    function setWindow(cls, title) {
        cls = String(cls || "").trim();
        title = String(title || "").trim();
        let clsLower = cls.toLowerCase();
        if (clsLower.indexOf("quickshell") !== -1 || clsLower.indexOf("qs-master") !== -1 || title.toLowerCase().indexOf("qs-master") !== -1) {
            cls = "Quickshell";
            title = "Quickshell";
        }
        if (cls === "") cls = "Unknown";
        root.windowTitle = title !== "" ? title : cls;
        root.appClass = cls;
    }

    function setDesktop() {
        root.windowTitle = "";
        root.appClass = "Desktop";
    }

    function updateHyprland() {
        let t = Hyprland.activeToplevel;
        if (root.hyprlandEmpty || !t || !t.address) {
            setDesktop();
            return;
        }
        let ipc = t.lastIpcObject || {};
        let cls = ipc.initialClass || ipc["class"] || (t.wayland ? t.wayland.appId : "");
        let title = ipc.initialTitle || ipc.title || t.title;
        setWindow(cls, title);
    }

    function updateNiri() {
        let map = NiriState.windowsMap || {};
        for (let id in map) {
            let w = map[id];
            if (w && w.is_focused) {
                setWindow(w.app_id, w.title);
                return;
            }
        }
        setDesktop();
    }

    function updateSway() {
        let list = SwayState.windows || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].focused) {
                setWindow(list[i].appId, list[i].title);
                return;
            }
        }
        setDesktop();
    }

    function updateMango() {
        let list = MangoState.clients || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].is_focused) {
                setWindow(list[i].appid, list[i].title);
                return;
            }
        }
        setDesktop();
    }

    function updateUmbriel() {
        let list = UmbrielState.windows || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].active === true) {
                setWindow(list[i].app_id, list[i].title);
                return;
            }
        }
        setDesktop();
    }

    function update() {
        if (Compositor.name === "niri") updateNiri();
        else if (Compositor.name === "mango") updateMango();
        else if (Compositor.name === "umbriel") updateUmbriel();
        else if (Compositor.name === "sway") updateSway();
        else if (Compositor.name === "hyprland") updateHyprland();
        else setDesktop();
    }

    function _syncHyprlandToplevelTarget() {
        let raw = (Compositor.name === "hyprland" && typeof Hyprland !== "undefined") ? Hyprland.activeToplevel : null;
        let t = (raw !== undefined && raw !== null) ? raw : null;
        if (hyprlandToplevelConn.target !== t) hyprlandToplevelConn.target = t;
    }

    Connections {
        target: (Compositor.name === "hyprland" && typeof Hyprland !== "undefined") ? Hyprland : null
        enabled: root.active
        function onActiveToplevelChanged() {
            root._syncHyprlandToplevelTarget();
            Hyprland.refreshToplevels();
            root.updateHyprland();
        }
        function onRawEvent(event) {
            if (!event || event.name !== "activewindowv2") return;
            root.hyprlandEmpty = event.data.trim() === "";
            root.updateHyprland();
        }
    }

    Connections {
        id: hyprlandToplevelConn
        target: null
        enabled: root.active
        function onLastIpcObjectChanged() { root.updateHyprland(); }
        function onTitleChanged() { root.updateHyprland(); }
    }

    Connections {
        target: Compositor.name === "niri" ? NiriState : null
        enabled: root.active
        function onWindowsUpdated() { root.updateNiri(); }
    }

    Connections {
        target: Compositor.name === "sway" ? SwayState : null
        enabled: root.active
        function onWindowsUpdated() { root.updateSway(); }
    }

    Connections {
        target: Compositor.name === "mango" ? MangoState : null
        enabled: root.active
        function onClientsUpdated() { root.updateMango(); }
    }

    Connections {
        target: Compositor.name === "umbriel" ? UmbrielState : null
        enabled: root.active
        function onWindowsUpdated() { root.updateUmbriel(); }
    }

    Component.onCompleted: {
        if (root.active) {
            _syncHyprlandToplevelTarget();
            update();
        }
    }

    Component.onDestruction: {
        hyprlandToplevelConn.target = null;
    }
}
