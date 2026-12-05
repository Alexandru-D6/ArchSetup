pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland

FocusScope {
    id: panel

    required property string uiFont
    required property color surface
    required property color raised
    required property color ink
    required property color muted
    required property color accent
    required property bool light
    property bool reducedMotion: false
    property var workspaces: []
    property var currentWorkspace: null
    property string selectedAddress: ""

    signal dismissed()
    signal windowRequested(var window)
    signal windowCloseRequested(var window)
    signal workspaceRequested(var workspace)

    readonly property int inset: 14
    readonly property int gap: 9
    readonly property int headingHeight: 32
    readonly property real gridWidth: Math.max(0, width - 2 * inset - gap)
    readonly property int columns: Math.max(1, Math.min(3, Math.floor((gridWidth + gap) / 210)))
    readonly property real cardWidth: Math.max(0, (gridWidth - (columns - 1) * gap) / columns)
    readonly property int cardHeight: Math.round(Math.min(152, Math.max(86, cardWidth * 0.56))) + 36
    readonly property var groups: workspaces
        .filter(workspace => workspace.toplevels.values.length > 0)
        .sort((a, b) => Number(isSpecial(a)) - Number(isSpecial(b)) || a.id - b.id)
    readonly property var rows: {
        const result = [];
        for (const workspace of groups) {
            const windows = workspace.toplevels.values;
            for (let offset = 0; offset < windows.length; offset += columns) {
                result.push({workspace: workspace, first: offset === 0, windows: windows.slice(offset, offset + columns)});
            }
        }
        return result;
    }
    readonly property var windows: {
        const result = [];
        for (const row of rows) result.push(...row.windows);
        return result;
    }
    readonly property int currentIndex: windows.length
        ? Math.max(0, windows.findIndex(window => window.address === selectedAddress)) : -1
    readonly property var selectedWindow: windows[currentIndex] || null

    implicitWidth: 860
    implicitHeight: 2 * inset + header.implicitHeight + gap + (rows.length
        ? rows.length * (cardHeight + gap) + groups.length * headingHeight - gap : 54)

    function isSpecial(workspace) {
        return workspace.name === "special" || workspace.name.startsWith("special:");
    }

    function open(activeWindow) {
        selectedAddress = activeWindow?.address || "";
        Qt.callLater(panel.revealSelection);
    }

    function revealSelection() {
        if (visible && list.currentIndex >= 0)
            list.positionViewAtIndex(list.currentIndex, ListView.Contain);
    }

    function moveSelection(horizontal, vertical) {
        if (!selectedWindow) return;
        if (horizontal) {
            const index = Math.max(0, Math.min(windows.length - 1, currentIndex + horizontal));
            selectedAddress = windows[index].address;
        } else {
            const row = list.currentIndex;
            const next = row + vertical;
            if (next < 0 || next >= rows.length) return;
            const column = rows[row].windows.indexOf(selectedWindow);
            const targets = rows[next].windows;
            selectedAddress = targets[Math.min(column, targets.length - 1)].address;
        }
        revealSelection();
    }

    Keys.onPressed: event => {
        switch (event.key) {
        case Qt.Key_Left: panel.moveSelection(-1, 0); break;
        case Qt.Key_Right: panel.moveSelection(1, 0); break;
        case Qt.Key_Up: panel.moveSelection(0, -1); break;
        case Qt.Key_Down: panel.moveSelection(0, 1); break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            if (panel.selectedWindow && !event.isAutoRepeat) panel.windowRequested(panel.selectedWindow);
            break;
        case Qt.Key_Delete:
            if (panel.selectedWindow && !event.isAutoRepeat) panel.windowCloseRequested(panel.selectedWindow);
            break;
        case Qt.Key_Escape: panel.dismissed(); break;
        default: return;
        }
        event.accepted = true;
    }

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

    PaletteBackground {
        anchors.fill: parent
        surface: panel.surface
        ink: panel.ink
        accent: panel.accent
        light: panel.light
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: panel.inset
        spacing: panel.gap

        RowLayout {
            id: header
            Layout.fillWidth: true

            Text {
                Layout.fillWidth: true
                text: "Window overview"
                color: panel.ink
                font.family: panel.uiFont
                font.pixelSize: 19
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Button {
                id: closeButton
                text: "Close"
                focusPolicy: Qt.NoFocus
                hoverEnabled: true
                padding: 6
                leftPadding: 12
                rightPadding: 12
                onClicked: panel.dismissed()
                background: Rectangle { radius: 9; color: closeButton.hovered ? panel.raised : "transparent" }
                contentItem: Text { text: closeButton.text; color: panel.ink; font.family: panel.uiFont; font.pixelSize: 13 }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            ListView {
                id: list

                anchors.fill: parent
                anchors.rightMargin: panel.gap
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                keyNavigationEnabled: false
                spacing: panel.gap
                model: panel.rows
                currentIndex: panel.rows.findIndex(row => row.windows.includes(panel.selectedWindow))
                ScrollBar.vertical: ScrollBar {
                    parent: list.parent
                    anchors { top: list.top; bottom: list.bottom; right: parent.right }
                    width: 7
                    policy: list.contentHeight > list.height + 1 ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                    contentItem: Rectangle {
                        implicitWidth: 5
                        radius: width / 2
                        color: Qt.alpha(panel.ink, 0.4)
                    }
                }

                delegate: Column {
                    id: windowRow
                    required property var modelData
                    readonly property var workspace: modelData.workspace
                    readonly property bool current: workspace === panel.currentWorkspace
                    width: list.width

                    RowLayout {
                        visible: windowRow.modelData.first
                        width: parent.width
                        height: panel.headingHeight
                        spacing: panel.gap

                        Button {
                            id: workspaceButton
                            readonly property string name: windowRow.workspace.name
                            text: name === String(windowRow.workspace.id) ? "Workspace " + name
                                : name === "special" ? "Special workspace"
                                : name.startsWith("special:") ? "Special workspace · " + name.slice(8) : name
                            Layout.maximumWidth: parent.width
                            Layout.alignment: Qt.AlignTop
                            focusPolicy: Qt.NoFocus
                            hoverEnabled: true
                            padding: 5
                            leftPadding: 8
                            rightPadding: 8
                            Accessible.name: text + (windowRow.current ? ", current workspace" : "")
                            onClicked: panel.workspaceRequested(windowRow.workspace)
                            background: Rectangle {
                                radius: 9
                                color: windowRow.current ? Qt.tint(panel.raised, Qt.alpha(panel.accent, workspaceButton.hovered ? 0.26 : 0.18))
                                    : workspaceButton.hovered ? panel.raised : "transparent"
                            }
                            contentItem: Text {
                                text: workspaceButton.text
                                textFormat: Text.PlainText
                                color: panel.ink
                                font.family: panel.uiFont
                                font.pixelSize: 13
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            Layout.alignment: Qt.AlignVCenter
                            Layout.bottomMargin: 5
                            color: Qt.alpha(panel.ink, 0.18)
                        }
                    }

                    Row {
                        spacing: panel.gap
                        Repeater {
                            model: windowRow.modelData.windows
                            ItemDelegate {
                                id: windowButton
                                required property var modelData
                                readonly property string appId: modelData.wayland?.appId || modelData.lastIpcObject?.class || ""
                                readonly property url appIcon: Quickshell.iconPath(DesktopEntries.heuristicLookup(appId)?.icon || appId,
                                    "application-x-executable")
                                readonly property bool selected: modelData === panel.selectedWindow
                                text: modelData.title || appId || "Window"
                                width: panel.cardWidth
                                height: panel.cardHeight
                                padding: 5
                                focusPolicy: Qt.NoFocus
                                hoverEnabled: true
                                Accessible.name: text
                                Accessible.selected: selected
                                ToolTip.visible: hovered && !closeWindowButton.hovered && title.truncated
                                ToolTip.text: text
                                ToolTip.delay: 500
                                onClicked: panel.windowRequested(modelData)

                                background: Rectangle {
                                    radius: 10
                                    color: windowButton.selected ? Qt.tint(panel.raised, Qt.alpha(panel.accent, 0.22))
                                        : windowButton.hovered ? panel.raised : Qt.tint(panel.surface, Qt.alpha(panel.raised, 0.72))
                                    border.width: 1
                                    border.color: windowButton.selected ? panel.accent : Qt.alpha(panel.ink, 0.15)
                                    Behavior on color {
                                        enabled: panel.visible && !panel.reducedMotion
                                        ColorAnimation { duration: 110 }
                                    }
                                }
                                contentItem: ColumnLayout {
                                    spacing: 0
                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: 6
                                        color: panel.surface
                                        Image {
                                            anchors.centerIn: parent
                                            width: 32
                                            height: 32
                                            source: windowButton.appIcon
                                            visible: !preview.hasContent
                                        }
                                        ScreencopyView {
                                            id: preview
                                            anchors.fill: parent
                                            anchors.margins: 4
                                            captureSource: panel.visible ? windowButton.modelData.wayland : null
                                            // A pending live capture can outlast a closing Hyprland toplevel.
                                            live: false
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 26
                                        Layout.leftMargin: 4
                                        Layout.rightMargin: 4
                                        spacing: 6
                                        Image {
                                            Layout.preferredWidth: 16
                                            Layout.preferredHeight: 16
                                            source: windowButton.appIcon
                                        }
                                        Text {
                                            id: title
                                            Layout.fillWidth: true
                                            text: windowButton.text
                                            textFormat: Text.PlainText
                                            color: panel.ink
                                            font.family: panel.uiFont
                                            font.pixelSize: 13
                                            font.weight: Font.DemiBold
                                            elide: Text.ElideRight
                                        }
                                        Button {
                                            id: closeWindowButton
                                            Layout.preferredWidth: 26
                                            Layout.preferredHeight: 26
                                            padding: 5
                                            focusPolicy: Qt.NoFocus
                                            hoverEnabled: true
                                            Accessible.name: "Close " + windowButton.text
                                            ToolTip.visible: hovered
                                            ToolTip.text: Accessible.name
                                            ToolTip.delay: 500
                                            onClicked: panel.windowCloseRequested(windowButton.modelData)
                                            background: Rectangle {
                                                radius: 8
                                                color: closeWindowButton.hovered || closeWindowButton.down
                                                    ? Qt.tint(panel.raised, Qt.alpha(panel.accent, 0.24)) : "transparent"
                                            }
                                            contentItem: SessionIcon {
                                                name: "close"
                                                implicitWidth: 16
                                                implicitHeight: 16
                                                color: panel.ink
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Text {
                visible: !panel.windows.length
                anchors.centerIn: parent
                width: parent.width
                text: "No open windows"
                color: panel.muted
                font.family: panel.uiFont
                font.pixelSize: 14
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
}
