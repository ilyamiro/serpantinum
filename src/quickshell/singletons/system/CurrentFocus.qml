pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Wayland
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
    property bool _hasHyprTitleOverride: false
    property string _hyprTitleAddr: ""
    property string _hyprTitleOverride: ""

    function _normAddr(addr) {
        let s = String(addr || "").trim().toLowerCase();
        return s.indexOf("0x") === 0 ? s.slice(2) : s;
    }

    function _clearHyprTitleOverride() {
        root._hasHyprTitleOverride = false;
        root._hyprTitleAddr = "";
        root._hyprTitleOverride = "";
    }

    onActivated: {
        Compositor.subscribe();
        if (Compositor.name === "hyprland" && typeof Hyprland !== "undefined") {
            root.hyprlandEmpty = false;
            root._clearHyprTitleOverride();
            _syncHyprlandToplevelTarget();
            _syncWaylandToplevelTarget();
            Hyprland.refreshToplevels();
        } else {
            _syncWaylandToplevelTarget();
        }
        update();
    }

    onDeactivated: {
        hyprlandToplevelConn.target = null;
        waylandToplevelConn.target = null;
        root._clearHyprTitleOverride();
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
        let waylandTitle = t.wayland ? t.wayland.title : "";
        let activeAddr = root._normAddr(t.address);
        let title = (root._hasHyprTitleOverride && activeAddr !== "" && root._hyprTitleAddr === activeAddr)
            ? root._hyprTitleOverride
            : (t.title || waylandTitle || ipc.title || ipc.initialTitle);
        setWindow(cls, title);
    }

    function updateWayland() {
        let t = (typeof ToplevelManager !== "undefined") ? ToplevelManager.activeToplevel : null;
        if (!t) {
            setDesktop();
            return;
        }
        setWindow(t.appId || "", t.title || "");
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
        else updateWayland();
    }

    function _syncHyprlandToplevelTarget() {
        let raw = (Compositor.name === "hyprland" && typeof Hyprland !== "undefined") ? Hyprland.activeToplevel : null;
        let t = (raw !== undefined && raw !== null) ? raw : null;
        if (hyprlandToplevelConn.target !== t) hyprlandToplevelConn.target = t;
    }

    function _syncWaylandToplevelTarget() {
        let raw = null;
        if (Compositor.name === "hyprland" && typeof Hyprland !== "undefined") {
            raw = Hyprland.activeToplevel ? Hyprland.activeToplevel.wayland : null;
        } else if (Compositor.name !== "niri" && Compositor.name !== "mango" && Compositor.name !== "umbriel" && Compositor.name !== "sway" && typeof ToplevelManager !== "undefined") {
            raw = ToplevelManager.activeToplevel;
        }
        let t = (raw !== undefined && raw !== null) ? raw : null;
        if (waylandToplevelConn.target !== t) waylandToplevelConn.target = t;
    }

    Connections {
        target: (Compositor.name === "hyprland" && typeof Hyprland !== "undefined") ? Hyprland : null
        enabled: root.active
        function onActiveToplevelChanged() {
            root._clearHyprTitleOverride();
            root._syncHyprlandToplevelTarget();
            root._syncWaylandToplevelTarget();
            Hyprland.refreshToplevels();
            root.updateHyprland();
        }
        function onRawEvent(event) {
            if (!event || !event.name) return;
            if (event.name === "activewindowv2") {
                root.hyprlandEmpty = String(event.data || "").trim() === "";
                root._clearHyprTitleOverride();
                root._syncHyprlandToplevelTarget();
                root._syncWaylandToplevelTarget();
                root.updateHyprland();
                return;
            }
            if (event.name === "windowtitlev2" || event.name === "windowtitle") {
                let t = Hyprland.activeToplevel;
                if (root.hyprlandEmpty || !t || !t.address) return;
                let activeAddr = root._normAddr(t.address);
                if (activeAddr === "") return;
                let data = String(event.data || "");
                if (event.name === "windowtitlev2") {
                    let sep = data.indexOf(",");
                    let addr = sep !== -1 ? data.slice(0, sep) : data;
                    if (root._normAddr(addr) !== activeAddr) return;
                    let evTitle = sep !== -1 ? data.slice(sep + 1) : "";
                    root._hasHyprTitleOverride = true;
                    root._hyprTitleAddr = activeAddr;
                    root._hyprTitleOverride = evTitle;
                    root.updateHyprland();
                    if (t.title !== evTitle) Hyprland.refreshToplevels();
                } else {
                    if (root._normAddr(data) !== activeAddr) return;
                    Hyprland.refreshToplevels();
                }
            }
        }
    }

    Connections {
        id: hyprlandToplevelConn
        target: null
        enabled: root.active
        function onLastIpcObjectChanged() { root.updateHyprland(); }
        function onTitleChanged() {
            let t = hyprlandToplevelConn.target;
            if (t && t.address) {
                root._hasHyprTitleOverride = true;
                root._hyprTitleAddr = root._normAddr(t.address);
                root._hyprTitleOverride = t.title || "";
            }
            root.updateHyprland();
        }
        function onWaylandHandleChanged() {
            root._syncWaylandToplevelTarget();
            root.updateHyprland();
        }
    }

    Connections {
        target: (Compositor.name !== "hyprland" && Compositor.name !== "niri" && Compositor.name !== "mango" && Compositor.name !== "umbriel" && Compositor.name !== "sway" && typeof ToplevelManager !== "undefined") ? ToplevelManager : null
        enabled: root.active
        function onActiveToplevelChanged() {
            root._syncWaylandToplevelTarget();
            root.updateWayland();
        }
    }

    Connections {
        id: waylandToplevelConn
        target: null
        enabled: root.active
        function onTitleChanged() {
            if (Compositor.name === "hyprland") {
                let t = Hyprland.activeToplevel;
                let wt = waylandToplevelConn.target;
                if (t && t.address && wt) {
                    root._hasHyprTitleOverride = true;
                    root._hyprTitleAddr = root._normAddr(t.address);
                    root._hyprTitleOverride = wt.title || "";
                }
                root.updateHyprland();
            } else {
                root.updateWayland();
            }
        }
        function onAppIdChanged() {
            if (Compositor.name === "hyprland") root.updateHyprland();
            else root.updateWayland();
        }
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
            _syncWaylandToplevelTarget();
            update();
        }
    }

    Component.onDestruction: {
        hyprlandToplevelConn.target = null;
        waylandToplevelConn.target = null;
    }
}
