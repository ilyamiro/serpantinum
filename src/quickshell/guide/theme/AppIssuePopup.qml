import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../"
import "../../reusables"

GuideModal {
    id: issuePopup

    preferredWidth: s(520)
    padding: 0
    cornerRadius: ThemeBackend.clampedBorderRadius
    contentSpacing: 0
    showHeader: false

    property var app: null
    property int copiedIndex: -1

    readonly property var manualCodes: ["missing_config", "system_config", "read_only", "manual"]

    readonly property var entries: {
        let out = [];
        if (!app) return out;
        if (app.error !== "") {
            out.push({ text: I18n.t("guide.theme.apps.status.error", { detail: "" }), code: app.error, file: "" });
        }
        for (let i = 0; i < app.issues.length; i++) {
            let issue = app.issues[i];
            let manual = manualCodes.indexOf(issue.code) >= 0;
            out.push({
                text: I18n.t("guide.theme.apps.issue." + issue.code, { file: issue.display || issue.file, line: manual ? "" : issue.line }),
                code: manual ? issue.line : "",
                file: manual ? issue.file : ""
            });
        }
        return out;
    }

    function openFor(appData) {
        app = appData;
        copiedIndex = -1;
        open();
    }

    Connections {
        target: AppTheming

        function onAppsChanged() {
            if (!issuePopup.app) return;
            let fresh = AppTheming.apps.find(a => a.id === issuePopup.app.id);
            if (!fresh || !fresh.enabled || (fresh.error === "" && fresh.issues.length === 0)) {
                issuePopup.close();
                return;
            }
            issuePopup.app = fresh;
        }
    }

    Item {
        Layout.fillWidth: true
        implicitHeight: heroRow.implicitHeight + issuePopup.s(20) * 2

        Rectangle {
            anchors.fill: parent
            topLeftRadius: issuePopup.cornerRadius
            topRightRadius: issuePopup.cornerRadius
            color: Qt.alpha(ThemeBackend.red, 0.12)
        }

        RowLayout {
            id: heroRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: I18n.rtl ? issuePopup.s(16) : issuePopup.s(28)
            anchors.rightMargin: I18n.rtl ? issuePopup.s(28) : issuePopup.s(16)
            layoutDirection: I18n.layoutDirection
            spacing: issuePopup.s(18)

            Item {
                Layout.preferredWidth: issuePopup.s(40)
                Layout.preferredHeight: issuePopup.s(40)

                LoaderIcon {
                    anchors.centerIn: parent
                    width: parent.width / 0.72
                    height: width
                    accentColor: ThemeBackend.red
                    running: issuePopup.visible
                    morphSpeed: 0.3
                }

                Text {
                    anchors.centerIn: parent
                    text: "󰀦"
                    color: ThemeBackend.crust
                    font.family: ThemeBackend.iconFont
                    font.pixelSize: issuePopup.s(18)
                }
            }

            Text {
                Layout.fillWidth: true
                text: issuePopup.app ? issuePopup.app.name : ""
                color: ThemeBackend.text
                font.family: ThemeBackend.fontFamily
                font.pixelSize: issuePopup.s(20)
                font.weight: Font.DemiBold
                horizontalAlignment: I18n.textAlignment
                elide: Text.ElideRight
            }

            CloseButton {
                size: issuePopup.s(30)
                cornerRadius: issuePopup.s(8)
                iconFontSize: issuePopup.s(14)
                onClicked: issuePopup.close()
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.margins: issuePopup.s(20)
        Layout.topMargin: issuePopup.s(18)
        spacing: issuePopup.s(18)

        Repeater {
            model: issuePopup.entries

            delegate: ColumnLayout {
                id: entryCol
                required property var modelData
                required property int index
                Layout.fillWidth: true
                spacing: issuePopup.s(10)

                Text {
                    Layout.fillWidth: true
                    text: entryCol.modelData.text
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: ThemeBackend.subtext1
                    font.family: ThemeBackend.fontFamily
                    font.pixelSize: issuePopup.s(13)
                    horizontalAlignment: I18n.textAlignment
                }

                Rectangle {
                    Layout.fillWidth: true
                    visible: entryCol.modelData.code !== ""
                    implicitHeight: codeCol.implicitHeight + issuePopup.s(14) + issuePopup.s(10)
                    radius: ThemeBackend.borderRadius
                    color: Qt.alpha(ThemeBackend.surface0, 0.6)

                    ColumnLayout {
                        id: codeCol
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.leftMargin: issuePopup.s(14)
                        anchors.rightMargin: issuePopup.s(10)
                        anchors.topMargin: issuePopup.s(14)
                        spacing: issuePopup.s(6)

                        Text {
                            Layout.fillWidth: true
                            Layout.rightMargin: issuePopup.s(4)
                            text: entryCol.modelData.code
                            textFormat: Text.PlainText
                            wrapMode: Text.WrapAnywhere
                            color: ThemeBackend.mauve
                            font.family: ThemeBackend.fontFamily
                            font.pixelSize: issuePopup.s(11)
                        }

                        RowLayout {
                            Layout.alignment: I18n.rtl ? Qt.AlignLeft : Qt.AlignRight
                            layoutDirection: I18n.layoutDirection
                            spacing: issuePopup.s(6)

                            IconButton {
                                visible: entryCol.modelData.file !== ""
                                size: issuePopup.s(30)
                                cornerRadius: issuePopup.s(8)
                                buttonIcon: "󰉋"
                                iconFontSize: issuePopup.s(14)
                                accentColor: ThemeBackend.surface1
                                textColor: ThemeBackend.text
                                onClicked: AppTheming.openFolder(entryCol.modelData.file.replace(/\/[^\/]*$/, ""))
                            }

                            IconButton {
                                size: issuePopup.s(30)
                                cornerRadius: issuePopup.s(8)
                                buttonIcon: issuePopup.copiedIndex === entryCol.index ? "󰄬" : "󰆏"
                                iconFontSize: issuePopup.s(14)
                                accentColor: issuePopup.copiedIndex === entryCol.index ? Qt.alpha(ThemeBackend.green, 0.25) : ThemeBackend.mauve
                                textColor: issuePopup.copiedIndex === entryCol.index ? ThemeBackend.green : ThemeBackend.crust
                                onClicked: {
                                    Quickshell.execDetached(["wl-copy", "--", entryCol.modelData.code]);
                                    issuePopup.copiedIndex = entryCol.index;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
