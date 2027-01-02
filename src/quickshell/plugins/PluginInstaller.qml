pragma Singleton

import QtQuick
import "../"
import "PluginUtil.js" as Util

QtObject {
    id: root

    property bool popupOpen: false
    property string popupId: ""
    property string popupState: "loading"
    property var detail: null
    property var missing: []
    property string error: ""

    property int _request: 0

    function open(id): bool {
        let value = String(id || "");
        if (value.length < 3 || value.length > 64 || !/^[a-z0-9-]+(\.[a-z0-9-]+)+$/.test(value)) return false;
        if (root.popupOpen && root.popupState === "installing") return false;
        root._request++;
        let request = root._request;
        root.popupId = value;
        root.detail = null;
        root.error = "";
        root.popupState = "loading";
        root.popupOpen = true;
        PluginManager.inspect(value, function(result, message) {
            if (request !== root._request) return;
            if (!result) {
                root._fail(message || I18n.t("guide.plugins.install.failed", "Could not read the plugin"));
            } else if (result.approved !== true || result.id !== value) {
                root._fail(I18n.t("guide.plugins.popup.not_approved", "Only plugins from the marketplace can be installed here"));
            } else if (result.revoked) {
                root._fail(I18n.t("guide.plugins.popup.revoked", "This plugin was revoked from the marketplace") + (result.revoked.reason ? ": " + result.revoked.reason : ""));
            } else if (result.validation && result.validation.ok === false) {
                root._fail((result.validation.errors || []).map(e => e.message).join("\n"));
            } else {
                PluginManager.missingPrograms(Util.programs(result.manifest).map(p => p.name), missing => {
                    if (request !== root._request) return;
                    root.missing = missing;
                    root.detail = result;
                    root.popupState = "ready";
                });
            }
        });
        return true;
    }

    function confirm(revoked) {
        if (root.popupState !== "ready" || !root.detail) return;
        root.popupState = "installing";
        PluginManager.installApproved(root.popupId, root.detail.commit, revoked, function(ok, message) {
            if (ok) root.popupState = "done";
            else root._fail(message || I18n.t("guide.plugins.popup.failed", "Could not install the plugin"));
        });
    }

    function close() {
        if (root.popupState === "installing") return;
        root._request++;
        root.popupOpen = false;
        root.detail = null;
        root.error = "";
    }

    function _fail(message) {
        root.error = message;
        root.popupState = "error";
    }
}
