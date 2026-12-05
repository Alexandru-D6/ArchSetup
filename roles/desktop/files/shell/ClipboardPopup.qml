//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root
    readonly property string directory: Quickshell.env("ARCHSETUP_CLIPBOARD_DIRECTORY")
    readonly property var configuration: JSON.parse(history.text())
    FileView {
        id: history
        path: root.directory + "/entries.json"
        blockLoading: true
    }
    FileView {
        id: selection
        path: root.directory + "/selection"
        preload: false
        onSaved: Qt.quit()
        onSaveFailed: Qt.exit(1)
    }
    PanelWindow {
        id: panel
        screen: Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name) || Quickshell.screens[0]
        anchors { left: true; right: true; top: true; bottom: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: Quickshell.env("ARCHSETUP_POPUP_NAMESPACE")
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        onVisibleChanged: if (visible) menu.focusSearch()
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: Qt.quit() }
        MouseArea {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(0, Math.min(menu.implicitWidth, panel.width - 24))
            height: Math.max(0, Math.min(menu.implicitHeight, panel.height - 24))
            y: Math.max(12, Math.min(panel.height * 0.22, panel.height - height - 12))
            acceptedButtons: Qt.AllButtons
            ClipboardMenu {
                id: menu
                anchors.fill: parent
                entries: root.configuration.entries
                theme: root.configuration.palette
                uiFont: root.configuration.font
                onSelected: entryId => selection.setText(entryId)
                onCancelled: Qt.quit()
            }
        }
    }
}
