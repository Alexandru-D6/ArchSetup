pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: bar
    required property var theme
    property bool reducedMotion: false
    property string time: ""
    property string shortDate: ""
    property string date: ""
    property int activeWorkspace: 1
    property var workspaces: []
    readonly property var scratchWindows: workspaces.find(workspace => workspace.name === "special:scratch")?.toplevels.values || []
    property bool scratchActive: false
    property bool timeOpen: false
    property bool controlsOpen: false
    property int notificationCount: 0
    property var trayItems: null
    property alias batteryContent: batterySlot.data
    property var tooltipTarget: null
    readonly property string tooltipText: hoverDelay.running ? "" : tooltipTarget?.tooltipLabel || ""

    signal workspaceRequested(int workspace)
    signal scratchRequested()
    signal overviewRequested()
    signal timeRequested()
    signal controlsRequested()
    signal trayMenuRequested(var item, point position)

    implicitHeight: 40
    readonly property bool compact: width < 410
    readonly property int edgeInset: compact ? 6 : 12
    readonly property int gap: compact ? 4 : 7
    readonly property int workspaceCount: width > 1100 ? 10 : width >= 410 ? 5 : width >= 320 ? 3 : 1
    readonly property int firstWorkspace: Math.floor((Math.max(1, activeWorkspace) - 1) / workspaceCount) * workspaceCount + 1
    readonly property color groupColor: Qt.tint(theme.surface, Qt.alpha(theme.accent, 0.07))
    readonly property color lineColor: Qt.alpha(theme.ink, 0.27)
    readonly property color selectionColor: Qt.tint(theme.raised, Qt.alpha(theme.accent, 0.18))
    readonly property real centerStart: edgeInset + (batterySlot.width ? batterySlot.width + gap : 0)
    readonly property real centerEnd: rightControls.x - gap
    readonly property real traySpace: Math.max(0, Math.min(width * 0.26,
        width - edgeInset - centerStart - middle.width - controlButton.width - 2 * gap))
    readonly property int trayButtonWidth: compact ? 24 : 28
    readonly property int trayCapacity: Math.max(0, Math.floor((traySpace - 5) / (trayButtonWidth + 1)))

    function windowCountLabel(count) {
        return count ? count + (count === 1 ? " window open" : " windows open") : "empty";
    }

    function workspaceTooltip(summary, windows) {
        const titles = windows.map(window => {
            const title = window.title?.trim() || window.wayland?.appId || window.lastIpcObject?.class || "Window";
            return "• " + title.replace(/[\r\n\u2028\u2029]+/g, " ");
        });
        return [summary, ...titles].join("\n");
    }

    function updateTooltip(item, hovered) {
        if (hovered) tooltipTarget = item;
        else if (tooltipTarget === item) tooltipTarget = null;
    }

    onTooltipTargetChanged: {
        if (tooltipTarget) hoverDelay.restart();
        else hoverDelay.stop();
    }
    onWidthChanged: tooltipTarget = null
    Timer { id: hoverDelay; interval: 500 }

    component BarGroup: Rectangle {
        implicitHeight: 32
        radius: 11
        color: bar.groupColor
        border.width: 1
        border.color: bar.lineColor
    }

    component BarButton: Button {
        id: button
        property bool selected: false
        property bool filled: false
        property string tooltipLabel: ""
        padding: 0
        implicitHeight: filled ? 32 : 26
        hoverEnabled: true
        background: Rectangle {
            radius: button.filled ? 11 : 8
            color: button.selected ? bar.selectionColor : button.hovered || button.down ? bar.theme.raised
                : button.filled ? bar.groupColor : "transparent"
            border.width: button.visualFocus ? 2 : button.selected || button.filled ? 1 : 0
            border.color: button.visualFocus ? bar.theme.accent
                : button.selected ? Qt.alpha(bar.theme.accent, 0.55) : bar.lineColor
            Behavior on color {
                enabled: bar.visible && !bar.reducedMotion
                ColorAnimation { duration: 110 }
            }
        }
        onHoveredChanged: bar.updateTooltip(button, hovered)
        onPressed: bar.updateTooltip(button, false)
    }

    Row {
        id: batterySlot
        anchors { left: parent.left; leftMargin: bar.edgeInset; verticalCenter: parent.verticalCenter }
    }

    Row {
        id: middle
        objectName: "taskbar-center"
        x: Math.max(bar.centerStart, Math.min((bar.width - width) / 2, bar.centerEnd - width))
        anchors.verticalCenter: parent.verticalCenter
        spacing: bar.gap

        BarGroup {
            objectName: "taskbar-workspaces"
            width: workspaceButtons.implicitWidth + 6
            Row {
                id: workspaceButtons
                anchors.centerIn: parent
                spacing: 1

                BarButton {
                    objectName: "taskbar-scratch"
                    visible: bar.scratchWindows.length > 0
                    width: bar.compact ? 24 : 28
                    selected: bar.scratchActive
                    Accessible.name: "Special workspace, " + bar.windowCountLabel(bar.scratchWindows.length)
                    Accessible.selected: selected
                    tooltipLabel: bar.workspaceTooltip(Accessible.name, bar.scratchWindows)
                    contentItem: Item {
                        SessionIcon {
                            anchors.centerIn: parent
                            width: 17
                            height: 17
                            name: "scratch"
                            color: bar.scratchActive ? bar.theme.accent : bar.theme.ink
                        }
                    }
                    onClicked: bar.scratchRequested()
                }
                Rectangle {
                    visible: bar.scratchWindows.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 14
                    color: bar.lineColor
                }
                Repeater {
                    model: bar.workspaceCount
                    delegate: BarButton {
                        id: workspaceButton
                        required property int index
                        readonly property int workspaceId: bar.firstWorkspace + index
                        readonly property var windows: bar.workspaces.find(item => item.id === workspaceId)?.toplevels.values || []
                        readonly property int windowCount: windows.length
                        objectName: "taskbar-workspace-" + workspaceId
                        width: Math.max(bar.compact ? 24 : 28, number.implicitWidth + 10)
                        selected: bar.activeWorkspace === workspaceId
                        text: String(workspaceId)
                        Accessible.name: "Workspace " + workspaceId + ", " + bar.windowCountLabel(windowCount)
                        Accessible.selected: selected
                        tooltipLabel: bar.workspaceTooltip(Accessible.name, windows)
                        onClicked: bar.workspaceRequested(workspaceId)
                        contentItem: Item {
                            Text {
                                id: number
                                anchors { centerIn: parent; verticalCenterOffset: workspaceButton.windowCount ? -2 : 0 }
                                text: workspaceButton.text
                                color: workspaceButton.selected || workspaceButton.windowCount ? bar.theme.ink : bar.theme.muted
                                font.family: bar.theme.uiFont
                                font.pixelSize: 13
                                font.weight: workspaceButton.selected ? Font.DemiBold : Font.Normal
                            }
                            Rectangle {
                                visible: workspaceButton.windowCount > 0
                                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 3 }
                                width: 4
                                height: 3
                                radius: 2
                                color: bar.theme.accent
                            }
                        }
                    }
                }
            }
            TapHandler { acceptedButtons: Qt.RightButton; onTapped: bar.overviewRequested() }
        }

        BarButton {
            id: timeButton
            objectName: "taskbar-clock"
            filled: true
            selected: bar.timeOpen
            horizontalPadding: bar.compact ? 6 : 9
            Accessible.name: "Calendar and time tools, " + bar.time
            tooltipLabel: bar.date || "Calendar and time tools"
            contentItem: RowLayout {
                spacing: 6
                SessionIcon {
                    visible: bar.width >= 520
                    name: "calendar"
                    implicitWidth: 17
                    implicitHeight: 17
                    color: timeButton.selected ? bar.theme.accent : bar.theme.muted
                }
                Text {
                    text: bar.time
                    color: bar.theme.ink
                    font.family: bar.theme.uiFont
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                }
                Text {
                    visible: bar.width > 1100 && bar.shortDate !== ""
                    text: bar.shortDate
                    color: bar.theme.muted
                    font.family: bar.theme.uiFont
                    font.pixelSize: 12
                }
            }
            onClicked: bar.timeRequested()
        }
    }

    Row {
        id: rightControls
        objectName: "taskbar-right"
        anchors { right: parent.right; rightMargin: bar.edgeInset; verticalCenter: parent.verticalCenter }
        spacing: bar.gap

        BarGroup {
            width: Math.min(tray.count, bar.trayCapacity) * (bar.trayButtonWidth + 1) + 5
            visible: tray.count > 0 && bar.trayCapacity > 0
            ListView {
                id: tray
                objectName: "taskbar-tray"
                anchors { fill: parent; margins: 3 }
                clip: true
                spacing: 1
                orientation: ListView.Horizontal
                snapMode: ListView.SnapToItem
                boundsBehavior: Flickable.StopAtBounds
                model: bar.trayItems
                keyNavigationEnabled: false
                WheelHandler {
                    target: null
                    enabled: tray.contentWidth > tray.width
                    onWheel: event => {
                        const delta = event.pixelDelta.x || event.pixelDelta.y
                            || (event.angleDelta.x || event.angleDelta.y) * (bar.trayButtonWidth + 1) / 120;
                        bar.tooltipTarget = null;
                        tray.contentX = Math.max(0, Math.min(tray.contentX - delta, tray.contentWidth - tray.width));
                    }
                }
                delegate: BarButton {
                    id: trayButton
                    required property var modelData
                    required property int index
                    width: bar.trayButtonWidth
                    height: tray.height
                    Accessible.name: modelData.title || "Tray item"
                    tooltipLabel: bar.trayCapacity < tray.count ? Accessible.name + " · Scroll for more" : Accessible.name
                    contentItem: Item {
                        Image {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            fillMode: Image.PreserveAspectFit
                            source: trayButton.modelData.icon
                        }
                    }
                    function showMenu() {
                        bar.updateTooltip(trayButton, false);
                        bar.trayMenuRequested(modelData, mapToItem(bar, 0, 0));
                    }
                    onActiveFocusChanged: if (activeFocus) tray.positionViewAtIndex(index, ListView.Contain)
                    onClicked: modelData.onlyMenu ? showMenu() : modelData.activate()
                    TapHandler { acceptedButtons: Qt.RightButton; onTapped: trayButton.showMenu() }
                }
            }
        }

        BarButton {
            id: controlButton
            objectName: "taskbar-controls"
            filled: true
            implicitWidth: bar.compact ? 34 : 40
            selected: bar.controlsOpen
            Accessible.name: bar.notificationCount ? "Control center, " + bar.notificationCount + (bar.notificationCount === 1 ? " notification" : " notifications")
                : "Control center"
            tooltipLabel: Accessible.name
            contentItem: Item {
                SessionIcon {
                    anchors.centerIn: parent
                    name: "controls"
                    width: 20
                    height: 20
                    color: controlButton.selected ? bar.theme.accent : bar.theme.ink
                }
                Rectangle {
                    visible: bar.notificationCount > 0
                    anchors { right: parent.right; top: parent.top; margins: 5 }
                    width: 5
                    height: 5
                    radius: 3
                    color: bar.theme.accent
                }
            }
            onClicked: bar.controlsRequested()
        }
    }
}
