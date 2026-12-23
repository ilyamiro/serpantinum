import QtQuick
import Quickshell
import "../"

Scope {
    id: dockRoot

    property int configRevision: 0

    Connections {
        target: Config
        function onDataReadyChanged() { dockRoot.configRevision++; }
        function onRawSettingsChanged() { dockRoot.configRevision++; }
    }

    readonly property bool dockEnabled: {
        let dummy = configRevision;
        if (Config.dataReady === false) return false;
        if (Config.rawSettings && Config.rawSettings.dock && Config.rawSettings.dock.enabled !== undefined) {
            return Boolean(Config.rawSettings.dock.enabled);
        }
        return true;
    }

    Variants {
        model: Quickshell.screens

        delegate: Component {
            Scope {
                id: dockScope
                required property var modelData

                LazyLoader {
                    active: dockRoot.dockEnabled

                    Scope {
                        LazyLoader {
                            active: dockPanel.dockExclusive

                            DockExclusionWindow {
                                modelData: dockScope.modelData
                                dockWindow: dockPanel
                            }
                        }

                        DockWindow {
                            id: dockPanel
                            modelData: dockScope.modelData
                        }
                    }
                }
            }
        }
    }
}
