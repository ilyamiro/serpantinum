pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../"
import "../../reusables"

ColumnLayout {
    id: form

    property var rootObj: null
    property var context: null
    property var schema: []
    property string searchPrefix: ""

    readonly property var fields: {
        let map = {};
        for (let i = 0; i < schema.length; i++) map[schema[i].key] = schema[i];
        return map;
    }

    spacing: s(6)

    function s(val) {
        return rootObj ? rootObj.s(val) : Math.round(Scaler.s(val));
    }

    function shown(field) {
        let rules = field.showIf || {};
        return Object.keys(rules).every(key => form.context.setting(key) === rules[key]);
    }

    function decimalsOf(step) {
        let parts = String(step).split(".");
        return parts.length > 1 ? parts[1].length : 0;
    }

    Repeater {
        model: ScriptModel {
            values: form.context ? form.schema.map(field => field.key) : []
        }

        delegate: SettingsRow {
            id: row
            required property string modelData
            readonly property var field: form.fields[modelData] || ({})
            readonly property var value: form.context ? form.context.setting(modelData) : undefined

            Layout.fillWidth: true
            visible: form.context !== null && form.shown(field)
            rootObj: form.rootObj
            searchable: form.searchPrefix !== ""
            settingId: searchable ? form.searchPrefix + modelData : ""
            wrapText: true
            baseColor: Qt.alpha(ThemeBackend.surface1, 0.35)
            title: field.label || modelData
            description: field.description || ""

            function save(next) {
                if (form.context && next !== row.value) form.context.setSetting(row.modelData, next);
            }

            Loader {
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                sourceComponent: {
                    if (row.field.type === "switch") return switchControl;
                    if (row.field.type === "number") return numberControl;
                    if (row.field.swatches) return swatchesControl;
                    if (row.field.type === "select") return selectControl;
                    if (row.field.type === "text") return textControl;
                    return null;
                }
            }

            Component {
                id: switchControl

                Toggle {
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface1
                    handleColor: ThemeBackend.crust
                    handleOffColor: ThemeBackend.text
                    Binding on checked { value: row.value === true }
                    onToggled: function(next) { row.save(next); }
                }
            }

            Component {
                id: numberControl

                NumberSelector {
                    implicitWidth: form.s(150)
                    implicitHeight: form.s(32)
                    from: row.field.min !== undefined ? row.field.min : -999999
                    to: row.field.max !== undefined ? row.field.max : 999999
                    stepSize: row.field.step || 1
                    decimals: row.field.decimals !== undefined ? row.field.decimals : form.decimalsOf(row.field.step || 1)
                    suffix: row.field.suffix || ""
                    baseColor: ThemeBackend.surface1
                    accentColor: ThemeBackend.mauve
                    buttonColor: ThemeBackend.surface2
                    buttonTextColor: ThemeBackend.text
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    cornerRadius: ThemeBackend.borderRadius
                    fontPixelSize: form.s(11)
                    Binding on value { value: Number(row.value) || 0 }
                    onValueChanged: {
                        if (value !== (Number(row.value) || 0)) row.save(value);
                    }
                }
            }

            Component {
                id: selectControl

                Dropdown {
                    readonly property var choices: row.field.options || []

                    implicitWidth: form.s(180)
                    implicitHeight: form.s(32)
                    options: choices.map(choice => String(choice.label !== undefined ? choice.label : choice.value))
                    fontPixelSize: form.s(11)
                    cornerRadius: ThemeBackend.borderRadius
                    accentColor: ThemeBackend.mauve
                    baseColor: ThemeBackend.surface1
                    hoverColor: ThemeBackend.surface2
                    dropdownColor: ThemeBackend.surface0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)
                    textColor: ThemeBackend.text
                    activeTextColor: ThemeBackend.crust
                    Binding on currentIndex { value: choices.findIndex(choice => choice.value === row.value) }
                    onValueChanged: function(index) { row.save(choices[index].value); }
                }
            }

            Component {
                id: swatchesControl

                Item {
                    implicitWidth: Math.min(swatches.singleRowWidth, form.s(280))
                    implicitHeight: swatches.implicitHeight

                    AccentSelector {
                        id: swatches
                        width: parent.width
                        scaleFunc: (v) => form.s(v)
                        names: (row.field.options || []).map(choice => choice.value)
                        value: String(row.value ?? "")
                        onSelected: (next) => row.save(next)
                    }
                }
            }

            Component {
                id: textControl

                Input {
                    id: textInput
                    property bool edited: false

                    function commit() {
                        if (!edited) return;
                        row.save(text);
                        edited = false;
                    }

                    implicitWidth: form.s(220)
                    implicitHeight: form.s(32)
                    fontPixelSize: form.s(12)
                    cornerRadius: ThemeBackend.borderRadius
                    showClearButton: true
                    restAtStart: true
                    baseColor: ThemeBackend.surface1
                    accentColor: ThemeBackend.mauve
                    textColor: ThemeBackend.text
                    subTextColor: ThemeBackend.subtext0
                    borderColor: Qt.alpha(ThemeBackend.surface2, 0.6)

                    Binding {
                        target: textInput
                        property: "text"
                        value: row.value === undefined ? "" : String(row.value)
                        when: !textInput.edited
                        restoreMode: Binding.RestoreNone
                    }

                    onTextEdited: edited = true
                    onCleared: {
                        edited = true;
                        commit();
                    }
                    onAccepted: commit()
                    onHasFocusChanged: {
                        if (!hasFocus) commit();
                    }
                    Component.onDestruction: commit()
                }
            }
        }
    }
}
