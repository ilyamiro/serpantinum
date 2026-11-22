pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import "../../"
import "../../reusables"
import "../../plugins/Permissions.js" as Permissions

Popup {
    id: flow

    parent: rootObj ? rootObj : undefined
    x: parent && parent.width > 0 ? Math.max(0, Math.round((parent.width - width) / 2)) : 0
    y: parent && parent.height > 0 ? Math.max(0, Math.round((parent.height - height) / 2)) : 0
    modal: true
    dim: true
    width: rootObj ? Math.min(rootObj.width - rootObj.s(32), rootObj.s(520)) : 520
    padding: rootObj ? rootObj.s(20) : 20
    closePolicy: (inspecting || installing) ? Popup.NoAutoClose : (Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent)

    property var rootObj: null
    property string source: ""
    property var inspected: null
    property var revokedMap: ({})
    property string error: ""
    property bool inspecting: false
    property bool installing: false
    property int requestToken: 0

    signal installed(string id)

    readonly property bool managerReady: typeof PluginManager !== "undefined"
    readonly property bool busy: (managerReady && PluginManager.busy) || inspecting || installing
    readonly property var sensitivePermissions: ["exec", "power", "shell-settings"]

    readonly property var inspectedManifest: inspected && inspected.manifest ? inspected.manifest : ({})

    readonly property var inspectedPermissions: {
        return Array.isArray(inspectedManifest.permissions) ? inspectedManifest.permissions : [];
    }

    readonly property string inspectedName: {
        if (!inspected) return "";
        let name = inspectedManifest.name || "";
        return (name === "" || name.charAt(0) === "@") ? inspected.id : name;
    }

    readonly property string inspectedVersion: {
        return inspectedManifest.version ? String(inspectedManifest.version) : "";
    }

    readonly property string inspectedAuthors: {
        return Array.isArray(inspectedManifest.authors) ? inspectedManifest.authors.join(", ") : "";
    }

    readonly property string inspectedDescription: {
        let description = inspectedManifest.description || "";
        return description.charAt(0) === "@" ? "" : description;
    }

    readonly property string inspectedIcon: {
        return typeof inspectedManifest.icon === "string" ? inspectedManifest.icon : "";
    }

    readonly property string inspectedCommit: {
        return inspected && inspected.commit ? String(inspected.commit).substring(0, 7) : "";
    }

    function s(val) {
        return rootObj ? rootObj.s(val) : Math.round(Scaler.s(val));
    }

    function isSensitive(id) {
        return sensitivePermissions.indexOf(id) >= 0;
    }

    function permissionLabel(id) {
        let p = Permissions.find(id);
        return p ? I18n.t(p.labelKey, p.label) : id;
    }

    function permissionDesc(id) {
        let p = Permissions.find(id);
        return p ? I18n.t(p.descKey, p.desc) : I18n.t("guide.plugins.unknown_permission", "Unknown permission");
    }

    function permissionIcon(id) {
        let p = Permissions.find(id);
        return p ? p.icon : "󰋗";
    }

    function revokedIds() {
        let ids = [];
        for (let i = 0; i < inspectedPermissions.length; i++) {
            if (revokedMap[inspectedPermissions[i]]) ids.push(inspectedPermissions[i]);
        }
        return ids;
    }

    function setRevoked(id, revoked) {
        let map = Object.assign({}, revokedMap);
        map[id] = revoked;
        revokedMap = map;
    }

    function start(src) {
        let value = String(src || "").trim();
        if (value === "" || !managerReady) return;
        requestToken++;
        let token = requestToken;
        source = value;
        error = "";
        inspected = null;
        revokedMap = ({});
        inspecting = true;
        installing = false;
        open();
        PluginManager.inspect(value, function(result, message) {
            if (token !== flow.requestToken) return;
            flow.inspecting = false;
            if (!result) {
                flow.error = message || I18n.t("guide.plugins.install.failed", "Could not read the plugin");
                return;
            }
            let validation = result.validation;
            if (validation && validation.ok === false) {
                flow.error = (validation.errors || []).map(function(e) { return e.message; }).join("\n");
                return;
            }
            flow.revokedMap = ({});
            flow.inspected = result;
        });
    }

    function cancel() {
        requestToken++;
        inspecting = false;
        installing = false;
        inspected = null;
        error = "";
        revokedMap = ({});
        close();
    }

    function confirm() {
        if (!inspected || !managerReady || installing) return;
        let base = source;
        let at = base.lastIndexOf("@");
        if (at > 0 && base.indexOf("/", at) < 0) base = base.substring(0, at);
        let id = inspected.id;
        let token = requestToken;
        error = "";
        installing = true;
        PluginManager.install(base + "@" + inspected.commit, revokedIds(), function(ok, message) {
            if (token !== flow.requestToken) return;
            flow.installing = false;
            if (!ok) {
                flow.error = message || I18n.t("guide.plugins.install.failed", "Could not read the plugin");
                return;
            }
            flow.cancel();
            flow.installed(id);
        });
    }

    onClosed: {
        if (!inspecting && !installing) {
            inspected = null;
            error = "";
            revokedMap = ({});
        }
    }

    Connections {
        target: flow.rootObj ? flow.rootObj : null
        function onVisibleChanged() {
            if (flow.rootObj && !flow.rootObj.visible) flow.cancel();
        }
    }

    background: Rectangle {
        radius: ThemeBackend.clampedBorderRadius
        color: popupGlass.active ? "transparent" : ThemeBackend.base

        GlassFill {
            id: popupGlass
            anchors.fill: parent
            radius: parent.radius
            tintColor: ThemeBackend.base
            tintAmount: 0.25
        }
    }

    contentItem: ColumnLayout {
        spacing: flow.s(14)

        RowLayout {
            layoutDirection: I18n.layoutDirection
            Layout.fillWidth: true
            spacing: flow.s(10)

            PluginIconBox {
                visible: flow.inspected !== null
                rootObj: flow.rootObj
                icon: flow.inspectedIcon
                boxSize: 40
                glyphSize: 20
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: flow.s(2)

                RowLayout {
                    id: flowTitleRow
                    layoutDirection: I18n.layoutDirection
                    Layout.fillWidth: true
                    spacing: flow.s(6)

                    Text {
                        text: flow.inspected !== null ? flow.inspectedName : I18n.t("guide.plugins.install.title", "Install plugin")
                        color: ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: flow.s(15)
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.maximumWidth: Math.max(0, flowTitleRow.width - (flowVerPill.visible ? flowVerPill.implicitWidth + flowTitleRow.spacing : 0))
                    }

                    Rectangle {
                        id: flowVerPill
                        visible: flow.inspected !== null && flow.inspectedVersion !== ""
                        implicitWidth: verText.implicitWidth + flow.s(10)
                        implicitHeight: flow.s(20)
                        radius: flow.s(6)
                        color: Qt.alpha(ThemeBackend.surface1, 0.75)

                        Text {
                            id: verText
                            anchors.centerIn: parent
                            text: "v" + flow.inspectedVersion
                            color: ThemeBackend.subtext1
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: flow.s(10)
                            font.weight: Font.Medium
                        }
                    }

                    Item { Layout.fillWidth: true }
                }

                Text {
                    Layout.fillWidth: true
                    visible: flow.inspected !== null && (flow.inspectedAuthors !== "" || flow.inspectedCommit !== "")
                    text: [flow.inspectedAuthors, flow.inspectedCommit !== "" ? (I18n.t("guide.plugins.commit", "Commit") + " " + flow.inspectedCommit) : ""].filter(function(p) { return p !== ""; }).join("  •  ")
                    color: ThemeBackend.subtext0
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: flow.s(11)
                    horizontalAlignment: I18n.textAlignment
                    elide: Text.ElideRight
                }
            }

            CloseButton {
                size: flow.s(30)
                cornerRadius: Math.min(ThemeBackend.borderRadius, flow.s(8))
                iconFontSize: flow.s(14)
                enabled: !flow.installing
                opacity: enabled ? 1.0 : 0.45
                onClicked: flow.cancel()
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.topMargin: flow.s(12)
            Layout.bottomMargin: flow.s(16)
            spacing: flow.s(10)
            visible: flow.inspecting || flow.installing

            LoaderIcon {
                Layout.alignment: Qt.AlignHCenter
                implicitWidth: flow.s(42)
                implicitHeight: flow.s(42)
                accentColor: ThemeBackend.mauve
                running: flow.inspecting || flow.installing
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: flow.installing
                    ? I18n.t("guide.plugins.install.installing", "Installing plugin...")
                    : I18n.t("guide.plugins.install.inspecting", "Reading plugin details...")
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: flow.s(13)
                font.weight: Font.Medium
            }

            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: flow.source
                color: ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: flow.s(11)
                elide: Text.ElideMiddle
            }
        }

        Rectangle {
            Layout.fillWidth: true
            visible: flow.error !== "" && !flow.inspecting && !flow.installing
            implicitHeight: errRow.implicitHeight + flow.s(20)
            radius: Math.min(ThemeBackend.borderRadius, flow.s(10))
            color: Qt.alpha(ThemeBackend.red, 0.14)
            border.width: 1
            border.color: Qt.alpha(ThemeBackend.red, 0.35)

            RowLayout {
                id: errRow
                layoutDirection: I18n.layoutDirection
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: flow.s(12)
                anchors.rightMargin: flow.s(12)
                spacing: flow.s(10)

                Text {
                    text: "󰀦"
                    color: ThemeBackend.red
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: flow.s(16)
                    Layout.alignment: Qt.AlignTop
                }

                Text {
                    Layout.fillWidth: true
                    text: flow.error
                    color: ThemeBackend.red
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: flow.s(12)
                    horizontalAlignment: I18n.textAlignment
                    wrapMode: Text.WordWrap
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: flow.s(12)
            visible: flow.inspected !== null && !flow.inspecting && !flow.installing

            Text {
                Layout.fillWidth: true
                visible: flow.inspectedDescription !== ""
                text: flow.inspectedDescription
                color: ThemeBackend.subtext0
                font.family: ThemeBackend.fontFamily
                font.pixelSize: flow.s(12)
                horizontalAlignment: I18n.textAlignment
                wrapMode: Text.WordWrap
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Qt.alpha(ThemeBackend.surface1, 0.4)
            }

            Rectangle {
                Layout.fillWidth: true
                visible: flow.inspectedPermissions.length === 0
                implicitHeight: noPermRow.implicitHeight + flow.s(18)
                radius: Math.min(ThemeBackend.borderRadius, flow.s(10))
                color: Qt.alpha(ThemeBackend.green, 0.12)
                border.width: 1
                border.color: Qt.alpha(ThemeBackend.green, 0.25)

                RowLayout {
                    id: noPermRow
                    layoutDirection: I18n.layoutDirection
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: flow.s(12)
                    anchors.rightMargin: flow.s(12)
                    spacing: flow.s(10)

                    Text {
                        text: "󰄬"
                        color: ThemeBackend.green
                        font.family: ThemeBackend.iconFont
                        font.pixelSize: flow.s(16)
                    }

                    Text {
                        Layout.fillWidth: true
                        text: I18n.t("guide.plugins.install.no_permissions", "This plugin asks for no permissions")
                        color: ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: flow.s(12)
                        horizontalAlignment: I18n.textAlignment
                        wrapMode: Text.WordWrap
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: flow.s(8)
                visible: flow.inspectedPermissions.length > 0

                Text {
                    Layout.fillWidth: true
                    text: I18n.t("guide.plugins.install.permissions", "This plugin asks for access to")
                    color: ThemeBackend.subtext1
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: flow.s(11)
                    font.bold: true
                    horizontalAlignment: I18n.textAlignment
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(permListCol.implicitHeight, flow.s(260))
                    radius: Math.min(ThemeBackend.borderRadius, flow.s(10))
                    color: Qt.alpha(ThemeBackend.surface0, 0.55)
                    clip: true

                    Flickable {
                        anchors.fill: parent
                        contentWidth: width
                        contentHeight: permListCol.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds
                        clip: true

                        ScrollBar.vertical: ScrollBar {
                            active: parent.moving || parent.movingVertically
                            width: flow.s(4)
                            policy: ScrollBar.AsNeeded
                            contentItem: Rectangle {
                                implicitWidth: flow.s(4)
                                radius: flow.s(2)
                                color: ThemeBackend.surface2
                            }
                        }

                        ColumnLayout {
                            id: permListCol
                            width: parent.width
                            spacing: 0

                            Repeater {
                                model: flow.inspectedPermissions

                                delegate: Item {
                                    id: permItem
                                    required property string modelData
                                    required property int index
                                    readonly property bool granted: !flow.revokedMap[modelData]
                                    readonly property bool sensitive: flow.isSensitive(modelData)

                                    Layout.fillWidth: true
                                    implicitHeight: permRow.implicitHeight + flow.s(16)

                                    Rectangle {
                                        anchors.top: parent.top
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.leftMargin: flow.s(10)
                                        anchors.rightMargin: flow.s(10)
                                        height: 1
                                        visible: permItem.index > 0
                                        color: Qt.alpha(ThemeBackend.surface1, 0.35)
                                    }

                                    RowLayout {
                                        id: permRow
                                        layoutDirection: I18n.layoutDirection
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        anchors.leftMargin: flow.s(10)
                                        anchors.rightMargin: flow.s(6)
                                        spacing: flow.s(10)

                                        Rectangle {
                                            implicitWidth: flow.s(28)
                                            implicitHeight: flow.s(28)
                                            radius: flow.s(7)
                                            Layout.alignment: Qt.AlignVCenter
                                            color: !permItem.granted
                                                ? Qt.alpha(ThemeBackend.surface1, 0.5)
                                                : (permItem.sensitive ? Qt.alpha(ThemeBackend.peach, 0.16) : Qt.alpha(ThemeBackend.mauve, 0.14))

                                            Text {
                                                anchors.centerIn: parent
                                                text: flow.permissionIcon(permItem.modelData)
                                                color: !permItem.granted
                                                    ? ThemeBackend.subtext0
                                                    : (permItem.sensitive ? ThemeBackend.peach : ThemeBackend.mauve)
                                                font.family: ThemeBackend.iconFont
                                                font.pixelSize: flow.s(14)
                                            }
                                        }

                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: flow.s(1)

                                            Text {
                                                Layout.fillWidth: true
                                                text: flow.permissionLabel(permItem.modelData)
                                                color: permItem.granted ? ThemeBackend.text : ThemeBackend.subtext0
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: flow.s(12)
                                                font.weight: Font.Medium
                                                horizontalAlignment: I18n.textAlignment
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                Layout.fillWidth: true
                                                text: flow.permissionDesc(permItem.modelData)
                                                color: ThemeBackend.subtext0
                                                font.family: ThemeBackend.fontFamily
                                                font.pixelSize: flow.s(10)
                                                horizontalAlignment: I18n.textAlignment
                                                wrapMode: Text.WordWrap
                                            }
                                        }

                                        Toggle {
                                            Layout.alignment: Qt.AlignVCenter
                                            checked: permItem.granted
                                            accentColor: ThemeBackend.mauve
                                            baseColor: ThemeBackend.surface1
                                            handleColor: ThemeBackend.crust
                                            handleOffColor: ThemeBackend.text
                                            onToggled: function(val) { flow.setRevoked(permItem.modelData, !val); }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            layoutDirection: I18n.layoutDirection
            Layout.fillWidth: true
            spacing: flow.s(8)
            visible: !flow.inspecting && !flow.installing

            Item { Layout.fillWidth: true }

            ClickButton {
                implicitHeight: flow.s(34)
                horizontalPadding: flow.s(14)
                buttonText: I18n.t("guide.plugins.install.cancel", "Cancel")
                textFontSize: flow.s(12)
                accentColor: ThemeBackend.surface1
                textColor: ThemeBackend.text
                cornerRadius: ThemeBackend.borderRadius
                onClicked: flow.cancel()
            }

            ClickButton {
                visible: flow.inspected === null && flow.error !== ""
                implicitHeight: flow.s(34)
                horizontalPadding: flow.s(14)
                buttonText: I18n.t("guide.plugins.install.retry", "Try again")
                buttonIcon: "󰑓"
                iconFontSize: flow.s(15)
                textFontSize: flow.s(12)
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.crust
                cornerRadius: ThemeBackend.borderRadius
                onClicked: flow.start(flow.source)
            }

            ClickButton {
                visible: flow.inspected !== null
                implicitHeight: flow.s(34)
                horizontalPadding: flow.s(14)
                enabled: !flow.busy
                opacity: enabled ? 1.0 : 0.5
                buttonText: I18n.t("guide.plugins.install.confirm", "Confirm")
                buttonIcon: "󰄬"
                iconFontSize: flow.s(15)
                textFontSize: flow.s(12)
                accentColor: ThemeBackend.mauve
                textColor: ThemeBackend.crust
                cornerRadius: ThemeBackend.borderRadius
                onClicked: flow.confirm()
            }
        }
    }
}
