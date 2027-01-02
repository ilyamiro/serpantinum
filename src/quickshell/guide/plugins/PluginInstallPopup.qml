pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "../../"
import "../../reusables"
import "../../plugins/Permissions.js" as Permissions
import "../../plugins/PluginUtil.js" as Util

ShellOverlayWindow {
    id: popup

    WlrLayershell.namespace: "serpantinum-plugin-install"
    overlayOpen: true
    dismissOnOutsideClick: true
    focusTarget: card

    readonly property var detail: PluginInstaller.detail
    readonly property string viewState: PluginInstaller.popupState
    readonly property var manifest: (detail && detail.manifest) ? detail.manifest : ({})
    readonly property var entry: (detail && detail.registry) ? detail.registry : ({})
    readonly property bool loading: viewState === "loading"
    readonly property bool finished: viewState === "done"
    readonly property bool working: viewState === "installing" || finished
    readonly property var installedEntry: (detail && detail.installed) ? detail.installed : null
    readonly property bool sameCommit: installedEntry !== null && installedEntry.commit === detail.commit
    readonly property bool isUpdate: installedEntry !== null && !sameCommit

    readonly property string pluginName: plainText(entry.name) || plainText(manifest.name) || PluginInstaller.popupId
    readonly property string pluginDescription: plainText(entry.description) || plainText(manifest.description)
    readonly property string pluginVersion: String(entry.version || manifest.version || "")
    readonly property string pluginAuthors: (entry.authors || manifest.authors || []).join(", ")
    readonly property string shortCommit: detail ? String(detail.commit).substring(0, 7) : ""
    readonly property var permissions: Array.isArray(manifest.permissions) ? manifest.permissions : []

    readonly property var programs: Util.programs(manifest).map(p => Object.assign(p, { "installed": PluginInstaller.missing.indexOf(p.name) < 0 }))

    readonly property string additions: {
        let contributes = manifest.contributes || {};
        let kinds = [
            ["barModules", "Bar modules"],
            ["widgets", "Widgets"],
            ["windows", "Windows"],
            ["popups", "Popups"],
            ["launcher", "Launcher providers"],
            ["quickActions", "Quick actions"],
            ["settingsTabs", "Settings tabs"],
            ["settingsCards", "Settings cards"],
            ["menuItems", "Menu items"],
            ["additions", "Additions to windows"]
        ];
        return kinds.filter(kind => Array.isArray(contributes[kind[0]]) && contributes[kind[0]].length > 0)
            .map(kind => I18n.t("guide.plugins.contrib." + kind[0], kind[1])).join(", ");
    }

    readonly property string heading: {
        if (sameCommit) return I18n.t("guide.plugins.popup.already", "This plugin is already installed");
        if (isUpdate) return I18n.t("guide.plugins.popup.update_title", "Update this plugin?");
        return I18n.t("guide.plugins.popup.title", "Install this plugin?");
    }

    property real reveal: 0.0
    property var withheld: ({})
    property var addedPermissions: []
    readonly property var orderedPermissions: permissions.filter(id => addedPermissions.indexOf(id) >= 0)
        .concat(permissions.filter(id => addedPermissions.indexOf(id) < 0))

    function plainText(value) {
        let text = typeof value === "string" ? value : "";
        return text.charAt(0) === "@" ? "" : text;
    }

    function readInstalled() {
        let map = {};
        let info = PluginManager.pluginInfo(PluginInstaller.popupId);
        let list = info ? info.permissions : [];
        for (let i = 0; i < list.length; i++) {
            if (!list[i].granted) map[list[i].id] = true;
        }
        popup.withheld = map;
        let before = list.map(permission => permission.id);
        popup.addedPermissions = info ? popup.permissions.filter(id => before.indexOf(id) < 0) : [];
    }

    function setWithheld(id, value) {
        let map = Object.assign({}, popup.withheld);
        map[id] = value;
        popup.withheld = map;
    }

    function cancel() {
        PluginInstaller.close();
    }

    function install() {
        PluginInstaller.confirm(popup.permissions.filter(id => popup.withheld[id] === true));
    }

    function openSettings() {
        PluginInstaller.close();
        ShellRouter.open("guide", "plugins");
    }

    onOutsideClicked: popup.cancel()
    onEscapeDismissed: popup.cancel()
    onDetailChanged: popup.readInstalled()

    Component.onCompleted: {
        popup.screen = Compositor.focusedScreen();
        popup.readInstalled();
        revealAnim.start();
    }

    NumberAnimation {
        id: revealAnim
        target: popup
        property: "reveal"
        to: 1.0
        duration: 320
        easing.type: Easing.OutCubic
    }

    component BodyText: Text {
        Layout.fillWidth: true
        textFormat: Text.PlainText
        color: ThemeBackend.subtext1
        font.family: ThemeBackend.fontFamily
        font.pixelSize: popup.s(12)
        horizontalAlignment: I18n.textAlignment
        wrapMode: Text.Wrap
    }

    component PopupButton: ClickButton {
        implicitHeight: popup.s(34)
        cornerRadius: ThemeBackend.clampedBorderRadius
        horizontalPadding: popup.s(16)
        iconFontSize: popup.s(15)
        textFontSize: popup.s(12)
        accentColor: ThemeBackend.surface0
        textColor: ThemeBackend.text
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: 0.55 * popup.reveal
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onWheel: (wheel) => wheel.accepted = true
        onClicked: popup.cancel()
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(popup.s(940), popup.width - popup.s(48))
        height: Math.min(popup.height - popup.s(48), Math.max(popup.s(320), header.implicitHeight + footer.height + popup.s(88) + (popup.detail ? Math.max(aboutColumn.implicitHeight, bodyColumn.implicitHeight + popup.s(28)) : 0)))
        color: ThemeBackend.base
        radius: ThemeBackend.clampedBorderRadius
        opacity: popup.reveal
        scale: 0.94 + 0.06 * popup.reveal

        layer.enabled: true
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Qt.rgba(0, 0, 0, 0.4)
            shadowVerticalOffset: popup.s(4)
            shadowBlur: 0.5
        }

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            id: header
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: popup.s(24)
            spacing: popup.s(4)

            BodyText {
                text: popup.heading
                color: ThemeBackend.subtext0
            }

            BodyText {
                text: popup.pluginName
                color: ThemeBackend.text
                font.pixelSize: popup.s(24)
                font.weight: Font.DemiBold
                maximumLineCount: 2
                elide: Text.ElideRight
            }

            BodyText {
                visible: text !== ""
                text: [
                    popup.pluginVersion !== "" ? "v" + popup.pluginVersion : "",
                    popup.pluginAuthors,
                    popup.detail ? I18n.t("guide.plugins.popup.checked", "Checked by Serpantinum") : "",
                    popup.shortCommit
                ].filter(part => part !== "").join("  •  ")
                color: ThemeBackend.subtext0
            }

            BodyText {
                Layout.topMargin: popup.s(12)
                visible: popup.viewState === "error"
                text: PluginInstaller.error
                color: ThemeBackend.red
            }
        }

        LoaderIcon {
            anchors.centerIn: parent
            width: popup.s(40)
            height: popup.s(40)
            visible: popup.loading
            accentColor: ThemeBackend.mauve
            running: popup.loading
            morphSpeed: 1.2
        }

        RowLayout {
            id: body
            anchors.top: header.bottom
            anchors.bottom: footer.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: popup.s(24)
            anchors.topMargin: popup.s(20)
            anchors.bottomMargin: popup.s(20)
            visible: popup.detail !== null
            layoutDirection: I18n.layoutDirection
            spacing: popup.s(20)

            ColumnLayout {
                id: aboutColumn
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                spacing: popup.s(12)

                PluginPreview {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.round(width / aspect)
                    visible: ready
                    source: popup.entry.preview || ""
                }

                BodyText {
                    visible: text !== ""
                    text: popup.pluginDescription
                }

                BodyText {
                    visible: popup.additions !== ""
                    text: I18n.t("guide.plugins.popup.adds", "What it adds") + ": " + popup.additions
                    color: ThemeBackend.subtext0
                }

                BodyText {
                    visible: popup.programs.length > 0
                    text: I18n.t("guide.plugins.programs.title", "Programs it uses") + ": " + Util.programText(popup.programs, I18n.t("guide.plugins.programs.optional", "optional"), I18n.t("guide.plugins.programs.missing", "not installed"))
                    color: popup.programs.some(p => !p.optional && !p.installed) ? ThemeBackend.peach : ThemeBackend.subtext0
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                Layout.preferredHeight: bodyColumn.implicitHeight + popup.s(28)
                Layout.maximumHeight: body.height
                radius: ThemeBackend.borderRadius
                color: Qt.alpha(ThemeBackend.surface0, 0.4)

                Flickable {
                    anchors.fill: parent
                    anchors.margins: popup.s(14)
                    contentWidth: width
                    contentHeight: bodyColumn.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: bodyColumn
                        width: parent.width
                        spacing: popup.s(12)

                        BodyText {
                            text: popup.permissions.length > 0
                                ? I18n.t("guide.plugins.install.permissions", "This plugin asks for access to")
                                : I18n.t("guide.plugins.install.no_permissions", "This plugin asks for no permissions")
                            color: ThemeBackend.text
                            font.pixelSize: popup.s(13)
                        }

                        BodyText {
                            text: I18n.t("guide.plugins.popup.no_sandbox", "Plugins are not sandboxed. They run with your full access, and switching a permission off only turns off the shell's helper for it.")
                            font.pixelSize: popup.s(11)
                        }

                        Repeater {
                            model: popup.orderedPermissions

                            delegate: PluginPermissionRow {
                                required property string modelData
                                readonly property var known: Permissions.find(modelData)

                                Layout.fillWidth: true
                                enabled: popup.viewState === "ready" && !popup.sameCommit
                                title: known ? I18n.t(known.labelKey, known.label) : modelData
                                description: known ? I18n.t(known.descKey, known.desc) : I18n.t("guide.plugins.unknown_permission", "Unknown permission")
                                granted: popup.withheld[modelData] !== true
                                added: popup.addedPermissions.indexOf(modelData) >= 0
                                onToggled: function(value) { popup.setWithheld(modelData, !value); }
                            }
                        }
                    }
                }
            }
        }

        Item {
            id: footer
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: popup.s(24)
            height: popup.s(36)

            RowLayout {
                anchors.fill: parent
                visible: !popup.working
                layoutDirection: I18n.layoutDirection
                spacing: popup.s(8)

                PopupButton {
                    buttonText: popup.sameCommit || popup.viewState === "error"
                        ? I18n.t("guide.plugins.popup.close", "Close")
                        : I18n.t("guide.plugins.install.cancel", "Cancel")
                    onTriggered: popup.cancel()
                }

                Item { Layout.fillWidth: true }

                PopupButton {
                    visible: popup.viewState === "ready" && popup.sameCommit
                    buttonText: I18n.t("guide.plugins.popup.open_settings", "Open settings")
                    buttonIcon: "󰒓"
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.crust
                    onTriggered: popup.openSettings()
                }

                PopupButton {
                    visible: popup.loading || (popup.viewState === "ready" && !popup.sameCommit)
                    enabled: popup.viewState === "ready"
                    opacity: enabled ? 1.0 : 0.5
                    buttonText: popup.isUpdate
                        ? I18n.t("guide.plugins.update.button", "Update")
                        : I18n.t("guide.plugins.install.button", "Install")
                    buttonIcon: popup.isUpdate ? "󰚰" : "󰇚"
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.crust
                    onTriggered: popup.install()
                }
            }

            RowLayout {
                anchors.centerIn: parent
                visible: popup.working
                layoutDirection: I18n.layoutDirection
                spacing: popup.s(12)

                LoaderIcon {
                    Layout.preferredWidth: popup.s(36)
                    Layout.preferredHeight: popup.s(36)
                    accentColor: ThemeBackend.mauve
                    running: popup.working
                    morphSpeed: 1.2
                }

                Text {
                    text: popup.finished
                        ? I18n.t("guide.plugins.popup.reloading", "Reloading the shell...")
                        : (popup.isUpdate
                            ? I18n.t("guide.plugins.install.updating", "Updating plugin...")
                            : I18n.t("guide.plugins.install.installing", "Installing plugin..."))
                    color: ThemeBackend.text
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: popup.s(14)
                    font.bold: true
                }
            }
        }
    }
}
