pragma Singleton
import QtQuick
import Quickshell.Services.Pipewire
import "../../"

RefCountedService {
    id: root

    property var cameraProcesses: []
    property int appIndexRevision: 0

    readonly property var linkGroups: active ? [...Pipewire.linkGroups.values] : []

    readonly property var cameraApps: {
        let apps = [];
        for (const names of cameraProcesses) addApp(apps, names);
        for (const group of linkGroups) {
            if (isCapturing(group) && isCamera(group.source)) addApp(apps, streamNames(group.target));
        }
        return apps;
    }

    readonly property var microphoneApps: {
        let apps = [];
        for (const group of linkGroups) {
            if (isCapturing(group) && isMicrophone(group.source) && isRecorder(group.target)) addApp(apps, streamNames(group.target));
        }
        return apps;
    }

    function isCapturing(group) {
        return group && group.source && group.target && group.state === PwLinkState.Active;
    }

    function isCamera(node) {
        return node.properties["media.class"] === "Video/Source" && node.properties["media.role"] === "Camera";
    }

    function isMicrophone(node) {
        return /^Audio\/(Source|Duplex)/.test(node.properties["media.class"] || "");
    }

    function isRecorder(node) {
        let p = node.properties;
        return p["media.class"] === "Stream/Input/Audio"
            && p["stream.capture.sink"] !== "true"
            && p["stream.monitor"] !== "true"
            && !p["node.link-group"];
    }

    function streamNames(node) {
        let p = node.properties;
        let binary = String(p["application.process.binary"] || "").replace(/^\.(.+)-wrapped_*$/, "$1");
        let name = String(p["application.name"] || "").replace(/ input$/, "");
        return [p["pipewire.access.portal.app_id"], p["application.id"], binary, name, node.description, node.name].filter(n => n);
    }

    function addApp(apps, names) {
        void appIndexRevision;
        let known = names.filter(n => AppMatcher.wrapperExecs.indexOf(n) === -1);
        let entry = null;
        for (let i = 0; i < known.length && !entry; i++) entry = AppMatcher.entry(AppMatcher.resolve(known[i]));
        let name = entry ? entry.name : (known[0] || names[0]);
        if (apps.some(a => a.name === name)) return;
        let icon = entry ? AppMatcher.iconSource(entry.icon) : "";
        apps.push({ name: name, icon: AppMatcher.iconMissing(icon) ? "" : icon });
    }

    onDeactivated: cameraProcesses = []

    PwObjectTracker {
        objects: root.linkGroups.concat(root.linkGroups.map(g => g.source), root.linkGroups.map(g => g.target)).filter(o => o)
    }

    JsonStreamProcess {
        active: root.active
        command: ["python3", Caching.serpantinumDir + "/scripts/system/camera_watch.py"]
        onMessage: json => root.cameraProcesses = JSON.parse(json)
    }

    Connections {
        target: AppMatcher
        function onIndexChanged() { root.appIndexRevision++; }
    }
}
