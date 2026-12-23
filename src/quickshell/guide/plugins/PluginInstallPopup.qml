pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "../../"
import "../../reusables"
import "../../plugins/Permissions.js" as Permissions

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
    readonly property bool working: viewState === "installing"
    readonly property bool finished: viewState === "done"
    readonly property var installedEntry: (detail && detail.installed) ? detail.installed : null
    readonly property bool sameCommit: installedEntry !== null && installedEntry.commit === detail.commit
    readonly property bool isUpdate: installedEntry !== null && !sameCommit

    readonly property string pluginName: plainText(entry.name) || plainText(manifest.name) || PluginInstaller.popupId
    readonly property string pluginDescription: plainText(entry.description) || plainText(manifest.description)
    readonly property string pluginVersion: String(entry.version || manifest.version || "")
    readonly property string pluginIcon: String(entry.icon || manifest.icon || "")
    readonly property string pluginAuthors: (entry.authors || manifest.authors || []).join(", ")
    readonly property string shortCommit: detail ? String(detail.commit).substring(0, 7) : ""
    readonly property var permissions: Array.isArray(manifest.permissions) ? manifest.permissions : []

    readonly property var additions: {
        let contributes = manifest.contributes || {};
        let kinds = [
            { key: "barModules", icon: "󰖲", label: I18n.t("guide.plugins.contrib.barModules", "Bar modules") },
            { key: "widgets", icon: "󰕰", label: I18n.t("guide.plugins.contrib.widgets", "Widgets") },
            { key: "windows", icon: "󰖯", label: I18n.t("guide.plugins.contrib.windows", "Windows") },
            { key: "popups", icon: "󰏌", label: I18n.t("guide.plugins.contrib.popups", "Popups") },
            { key: "launcher", icon: "󰵆", label: I18n.t("guide.plugins.contrib.launcher", "Launcher providers") },
            { key: "quickActions", icon: "󱐋", label: I18n.t("guide.plugins.contrib.quickActions", "Quick actions") },
            { key: "menuItems", icon: "󰍜", label: I18n.t("guide.plugins.contrib.menuItems", "Menu items") }
        ];
        return kinds.filter(kind => Array.isArray(contributes[kind.key]) && contributes[kind.key].length > 0)
            .map(kind => ({ icon: kind.icon, text: kind.label + ": " + contributes[kind.key].length }));
    }

    readonly property string heading: {
        if (viewState === "done") return I18n.t("guide.plugins.popup.done", "Plugin installed");
        if (sameCommit) return I18n.t("guide.plugins.popup.already", "This plugin is already installed");
        if (isUpdate) return I18n.t("guide.plugins.popup.update_title", "Update this plugin?");
        return I18n.t("guide.plugins.popup.title", "Install this plugin?");
    }

    property real reveal: 0.0
    property var withheld: ({})

    function plainText(value) {
        let text = typeof value === "string" ? value : "";
        return text.charAt(0) === "@" ? "" : text;
    }

    function resetWithheld() {
        let map = {};
        let info = PluginManager.pluginInfo(PluginInstaller.popupId);
        let list = info ? info.permissions : [];
        for (let i = 0; i < list.length; i++) {
            if (!list[i].granted) map[list[i].id] = true;
        }
        popup.withheld = map;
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
    onDetailChanged: popup.resetWithheld()

    Component.onCompleted: {
        popup.screen = Compositor.focusedScreen();
        popup.resetWithheld();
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

    component SectionLabel: Text {
        Layout.fillWidth: true
        color: ThemeBackend.subtext1
        font.family: ThemeBackend.fontFamily
        font.pixelSize: popup.s(11)
        font.bold: true
        horizontalAlignment: I18n.textAlignment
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
    }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(popup.s(900), popup.width - popup.s(48))
        height: Math.min(popup.height - popup.s(48), Math.max(popup.s(420), bodyColumn.implicitHeight + footer.height + popup.s(20) * 3))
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

        Item {
            id: hero
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: I18n.rtl ? undefined : parent.left
            anchors.right: I18n.rtl ? parent.right : undefined
            width: Math.round(card.width * 0.4)

            Rectangle {
                anchors.fill: parent
                topLeftRadius: I18n.rtl ? 0 : card.radius
                bottomLeftRadius: I18n.rtl ? 0 : card.radius
                topRightRadius: I18n.rtl ? card.radius : 0
                bottomRightRadius: I18n.rtl ? card.radius : 0
                color: Qt.alpha(ThemeBackend.mauve, 0.16)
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

            PluginIconBox {
                anchors.centerIn: parent
                visible: !popup.loading && shot.status !== Image.Ready
                icon: popup.pluginIcon
                boxSize: 120
                glyphSize: 56
                scale: popup.reveal
            }

            Item {
                id: shotFrame
                anchors.centerIn: parent
                readonly property real ratio: shot.implicitWidth > 0 ? shot.implicitHeight / shot.implicitWidth : 0.625
                width: Math.min(parent.width - popup.s(32), (parent.height - popup.s(32)) / ratio)
                height: width * ratio
                visible: shot.status === Image.Ready

                Rectangle {
                    id: shotMask
                    anchors.fill: parent
                    radius: ThemeBackend.borderRadius
                    visible: false
                    layer.enabled: true
                }

                Image {
                    id: shot
                    anchors.fill: parent
                    source: popup.entry.screenshot || ""
                    asynchronous: true
                    fillMode: Image.PreserveAspectFit
                    sourceSize.width: 1200
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: shotMask
                        maskThresholdMin: 0.5
                        maskSpreadAtMin: 1.0
                    }
                }
            }
        }

        Item {
            id: side
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.left: I18n.rtl ? parent.left : hero.right
            anchors.right: I18n.rtl ? hero.left : parent.right
            anchors.margins: popup.s(20)

            Flickable {
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: footer.top
                anchors.bottomMargin: popup.s(20)
                contentWidth: width
                contentHeight: bodyColumn.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                ColumnLayout {
                    id: bodyColumn
                    width: parent.width
                    spacing: popup.s(14)

                    Text {
                        Layout.fillWidth: true
                        text: popup.heading
                        color: ThemeBackend.subtext0
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(12)
                        font.weight: Font.Medium
                        horizontalAlignment: I18n.textAlignment
                        wrapMode: Text.WordWrap
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        layoutDirection: I18n.layoutDirection
                        spacing: popup.s(12)

                        PluginIconBox {
                            icon: popup.pluginIcon
                            boxSize: 46
                            glyphSize: 22
                            Layout.alignment: Qt.AlignVCenter
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: popup.s(2)

                            Text {
                                Layout.fillWidth: true
                                text: popup.pluginName
                                color: ThemeBackend.text
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: popup.s(24)
                                font.weight: Font.DemiBold
                                horizontalAlignment: I18n.textAlignment
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }

                            Text {
                                Layout.fillWidth: true
                                visible: text !== ""
                                text: [popup.pluginVersion !== "" ? "v" + popup.pluginVersion : "", popup.pluginAuthors].filter(part => part !== "").join("  •  ")
                                color: ThemeBackend.subtext0
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: popup.s(12)
                                horizontalAlignment: I18n.textAlignment
                                elide: Text.ElideRight
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: text !== ""
                        text: popup.pluginDescription
                        textFormat: Text.PlainText
                        color: ThemeBackend.subtext1
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(12)
                        horizontalAlignment: I18n.textAlignment
                        wrapMode: Text.Wrap
                    }

                    Rectangle {
                        Layout.alignment: I18n.rtl ? Qt.AlignRight : Qt.AlignLeft
                        visible: popup.detail !== null
                        implicitWidth: checkedRow.implicitWidth + popup.s(20)
                        implicitHeight: popup.s(26)
                        radius: height / 2
                        color: Qt.alpha(ThemeBackend.green, 0.14)

                        RowLayout {
                            id: checkedRow
                            anchors.centerIn: parent
                            layoutDirection: I18n.layoutDirection
                            spacing: popup.s(6)

                            Text {
                                text: "󰄬"
                                color: ThemeBackend.green
                                font.family: ThemeBackend.iconFont
                                font.pixelSize: popup.s(13)
                            }

                            Text {
                                text: I18n.t("guide.plugins.popup.checked", "Checked by Serpantinum") + "  •  " + popup.shortCommit
                                color: ThemeBackend.green
                                font.family: ThemeBackend.fontFamily
                                font.pixelSize: popup.s(12)
                            }
                        }
                    }

                    SectionLabel {
                        visible: popup.additions.length > 0
                        text: I18n.t("guide.plugins.popup.adds", "What it adds")
                    }

                    Flow {
                        Layout.fillWidth: true
                        visible: popup.additions.length > 0
                        spacing: popup.s(6)

                        Repeater {
                            model: popup.additions

                            delegate: Rectangle {
                                id: addition
                                required property var modelData
                                implicitWidth: additionRow.implicitWidth + popup.s(16)
                                implicitHeight: popup.s(26)
                                radius: popup.s(7)
                                color: Qt.alpha(ThemeBackend.surface1, 0.55)

                                RowLayout {
                                    id: additionRow
                                    anchors.centerIn: parent
                                    layoutDirection: I18n.layoutDirection
                                    spacing: popup.s(5)

                                    Text {
                                        text: addition.modelData.icon
                                        color: ThemeBackend.mauve
                                        font.family: ThemeBackend.iconFont
                                        font.pixelSize: popup.s(12)
                                    }

                                    Text {
                                        text: addition.modelData.text
                                        color: ThemeBackend.text
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: popup.s(11)
                                    }
                                }
                            }
                        }
                    }

                    SectionLabel {
                        visible: popup.detail !== null
                        text: popup.permissions.length > 0
                            ? I18n.t("guide.plugins.install.permissions", "This plugin asks for access to")
                            : I18n.t("guide.plugins.install.no_permissions", "This plugin asks for no permissions")
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: popup.permissions.length > 0
                        spacing: popup.s(8)
                        enabled: popup.viewState === "ready" && !popup.sameCommit

                        Repeater {
                            model: popup.permissions

                            delegate: RowLayout {
                                id: permRow
                                required property string modelData
                                readonly property var known: Permissions.find(modelData)

                                Layout.fillWidth: true
                                layoutDirection: I18n.layoutDirection
                                spacing: popup.s(10)

                                Text {
                                    Layout.preferredWidth: popup.s(22)
                                    horizontalAlignment: Text.AlignHCenter
                                    text: permRow.known ? permRow.known.icon : "󰋗"
                                    color: ThemeBackend.mauve
                                    font.family: ThemeBackend.iconFont
                                    font.pixelSize: popup.s(15)
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: popup.s(1)

                                    Text {
                                        Layout.fillWidth: true
                                        text: permRow.known ? I18n.t(permRow.known.labelKey, permRow.known.label) : permRow.modelData
                                        textFormat: Text.PlainText
                                        color: ThemeBackend.text
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: popup.s(12)
                                        font.weight: Font.Medium
                                        horizontalAlignment: I18n.textAlignment
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: permRow.known ? I18n.t(permRow.known.descKey, permRow.known.desc) : I18n.t("guide.plugins.unknown_permission", "Unknown permission")
                                        color: ThemeBackend.subtext0
                                        font.family: ThemeBackend.fontFamily
                                        font.pixelSize: popup.s(10)
                                        horizontalAlignment: I18n.textAlignment
                                        wrapMode: Text.WordWrap
                                    }
                                }

                                Toggle {
                                    Layout.alignment: Qt.AlignVCenter
                                    accentColor: ThemeBackend.mauve
                                    baseColor: ThemeBackend.surface1
                                    handleColor: ThemeBackend.crust
                                    handleOffColor: ThemeBackend.text
                                    Binding on checked { value: popup.withheld[permRow.modelData] !== true }
                                    onToggled: function(value) { popup.setWithheld(permRow.modelData, !value); }
                                }
                            }
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: popup.detail !== null
                        text: I18n.t("guide.plugins.popup.no_sandbox", "Plugins are not sandboxed. They run with your full access, and switching a permission off only turns off the shell's helper for it.")
                        color: ThemeBackend.peach
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(11)
                        horizontalAlignment: I18n.textAlignment
                        wrapMode: Text.WordWrap
                    }

                    Text {
                        Layout.fillWidth: true
                        visible: popup.viewState === "error"
                        text: PluginInstaller.error
                        textFormat: Text.PlainText
                        color: ThemeBackend.red
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(12)
                        horizontalAlignment: I18n.textAlignment
                        wrapMode: Text.Wrap
                    }
                }
            }

            Item {
                id: footer
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: popup.s(36)

                RowLayout {
                    anchors.fill: parent
                    visible: !popup.working
                    layoutDirection: I18n.layoutDirection
                    spacing: popup.s(8)

                    PopupButton {
                        buttonText: popup.finished || popup.sameCommit || popup.viewState === "error"
                            ? I18n.t("guide.plugins.popup.close", "Close")
                            : I18n.t("guide.plugins.install.cancel", "Cancel")
                        onTriggered: popup.cancel()
                    }

                    Item { Layout.fillWidth: true }

                    PopupButton {
                        visible: popup.finished || (popup.viewState === "ready" && popup.sameCommit)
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
                        text: I18n.t("guide.plugins.install.installing", "Installing plugin...")
                        color: ThemeBackend.text
                        font.family: ThemeBackend.fontFamily
                        font.pixelSize: popup.s(14)
                        font.bold: true
                    }
                }
            }
        }
    }
}
