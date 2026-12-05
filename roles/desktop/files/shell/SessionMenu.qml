pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

FocusScope {
    id: menu
    property string uiFont: "DejaVu Sans"
    property color textColor: light ? "#3d2c32" : "#f9e2e8"
    property bool light: false
    property bool reducedMotion: false
    property bool canFirmwareSetup: false
    property int selectedIndex: 0
    property bool committed: false
    property point pointerPosition: Qt.point(-1, -1)
    readonly property string selectedAction: choices[selectedIndex].action
    readonly property bool compact: width < 470 || height < 300
    readonly property int columns: compact ? 2 : 4
    property color surface: light ? "#fff8f9" : "#21161c"
    property color raised: light ? "#ffe7eb" : "#35242c"
    property color muted: light ? "#6f535e" : "#d7b9c4"
    property color accent: light ? "#bd0056" : "#ffb1c8"
    property color accentText: light ? "#ffffff" : "#56122e"
    readonly property var choices: [
        {action: "lock", label: "Lock", enabled: true},
        {action: "suspend", label: "Suspend", enabled: true},
        {action: "logout", label: "Log out", enabled: true},
        {action: "task-manager", label: "Task manager", enabled: true},
        {action: "settings", label: "Settings", enabled: true},
        {action: "poweroff", label: "Shut down", enabled: true},
        {action: "reboot", label: "Restart", enabled: true},
        {action: "firmware-setup", label: "Restart to BIOS / UEFI", enabled: canFirmwareSetup}
    ]
    signal activated(string action)
    signal cancelled()

    function select(action) {
        const index = choices.findIndex(choice => choice.action === action && choice.enabled);
        selectedIndex = index >= 0 ? index : 0;
        committed = false;
    }
    function move(delta) {
        let index = selectedIndex;
        for (let count = 0; count < choices.length; count++) {
            index = (index + delta + choices.length) % choices.length;
            if (choices[index].enabled) { selectedIndex = index; return; }
        }
    }
    function activate(index) {
        if (!visible || committed || !choices[index].enabled) return;
        selectedIndex = index;
        committed = true;
        activated(choices[index].action);
    }
    function cancel() {
        if (!visible || committed) return;
        committed = true;
        cancelled();
    }
    function hoverAt(position) {
        // Showing the overlay generates hover events under a stationary pointer.
        // Keep the requested action until the pointer actually moves.
        if (pointerPosition.x >= 0 && !committed &&
                (position.x !== pointerPosition.x || position.y !== pointerPosition.y)) {
            for (let index = 0; index < tiles.count; index++) {
                const tile = tiles.itemAt(index);
                if (tile.enabled && tile.contains(tile.mapFromItem(menu, position.x, position.y))) {
                    selectedIndex = index;
                    break;
                }
            }
        }
        pointerPosition = position;
    }
    onCanFirmwareSetupChanged: if (!canFirmwareSetup && selectedAction === "firmware-setup") selectedIndex = 0
    onVisibleChanged: if (visible) {
        committed = false;
        pointerPosition = Qt.point(-1, -1);
        forceActiveFocus();
    }

    HoverHandler {
        onPointChanged: if (menu.visible) menu.hoverAt(point.position)
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Left) move(-1);
        else if (event.key === Qt.Key_Right) move(1);
        else if (event.key === Qt.Key_Up) move(-columns);
        else if (event.key === Qt.Key_Down) move(columns);
        else if (event.key === Qt.Key_Tab) move(event.modifiers & Qt.ShiftModifier ? -1 : 1);
        else if (event.key === Qt.Key_Backtab) move(-1);
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            if (!event.isAutoRepeat) activate(selectedIndex);
        } else if (event.key === Qt.Key_Escape) cancel();
        else return;
        event.accepted = true;
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: menu.cancel()
    }
    Item {
        width: Math.max(0, Math.min(menu.width - 24, 548))
        height: Math.max(0, Math.min(menu.height - 24, menu.compact ? 316 : 262))
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(12, Math.min(menu.height * 0.22, menu.height - height - 12))

        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        PaletteBackground {
            anchors.fill: parent
            surface: menu.surface
            ink: menu.textColor
            accent: menu.accent
            light: menu.light
        }
        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 9

            RowLayout {
                Layout.fillWidth: true
                Text {
                    Layout.fillWidth: true
                    text: "Session"
                    color: menu.textColor
                    font.family: menu.uiFont
                    font.pixelSize: 19
                    font.weight: Font.DemiBold
                }
                SettingsButton {
                    theme: menu
                    text: "Close"
                    padding: 6
                    implicitHeight: 30
                    focusPolicy: Qt.NoFocus
                    onClicked: menu.cancel()
                }
            }

            GridLayout {
                columns: menu.columns
                rowSpacing: 6
                columnSpacing: 6
                uniformCellWidths: true
                uniformCellHeights: true
                Layout.fillWidth: true
                Layout.fillHeight: true
                Repeater {
                    id: tiles
                    model: menu.choices
                    Button {
                        id: tile
                        required property var modelData
                        required property int index
                        readonly property bool selected: menu.selectedIndex === index
                        objectName: "session-" + modelData.action
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumWidth: 0
                        Layout.minimumHeight: 22
                        padding: menu.compact ? 4 : 7
                        enabled: modelData.enabled
                        opacity: enabled ? 1 : 0.58
                        focusPolicy: Qt.NoFocus
                        hoverEnabled: true
                        Accessible.name: modelData.label
                        Accessible.selected: selected
                        Accessible.description: enabled ? "" : "BIOS / UEFI access is unavailable on this machine"
                        onClicked: menu.activate(index)
                        background: Rectangle {
                            color: tile.selected ? Qt.alpha(menu.accent, 0.22)
                                : Qt.alpha(menu.raised, tile.hovered ? 0.8 : 0.55)
                            radius: 11
                            border.width: 1
                            border.color: tile.selected ? menu.accent : Qt.alpha(menu.textColor, 0.17)
                            Behavior on color {
                                enabled: !menu.reducedMotion
                                ColorAnimation { duration: 110 }
                            }
                        }
                        contentItem: GridLayout {
                            columns: menu.compact ? 2 : 1
                            columnSpacing: 6
                            rowSpacing: 5
                            Rectangle {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: menu.compact ? 24 : 34
                                Layout.preferredHeight: Layout.preferredWidth
                                radius: 8
                                color: tile.selected ? menu.accent : Qt.alpha(menu.raised, 0.7)
                                SessionIcon {
                                    objectName: "session-icon"
                                    anchors.centerIn: parent
                                    width: menu.compact ? 17 : 23
                                    height: width
                                    name: tile.modelData.action
                                    color: tile.selected ? menu.accentText : menu.textColor
                                }
                            }
                            Text {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                text: tile.modelData.label
                                color: tile.enabled ? menu.textColor : menu.muted
                                font.family: menu.uiFont
                                font.pixelSize: menu.compact ? 11 : 13
                                font.weight: Font.DemiBold
                                horizontalAlignment: menu.compact ? Text.AlignLeft : Text.AlignHCenter
                                wrapMode: Text.Wrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }
        }
    }
}
