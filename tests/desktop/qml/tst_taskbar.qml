import QtQuick
import QtTest
import "../../../roles/desktop/files/shell"
import "../../../roles/desktop/files/shared"

Item {
    id: fixture
    width: 1280
    height: 80

    QtObject {
        id: theme
        property string uiFont: "DejaVu Sans"
        property color surface: "#fff8f9"
        property color raised: "#ffe7eb"
        property color ink: "#3d2c32"
        property color muted: "#6f535e"
        property color accent: "#bd0056"
    }

    QtObject {
        id: editorWindow
        property string title: ""
    }

    Taskbar {
        id: bar
        width: fixture.width
        theme: theme
        time: "14:20"
        shortDate: "15 Oct"
        reducedMotion: true
        batteryContent: BatteryIndicator {
            id: battery
            present: true
            charging: true
            percentage: 100
            barStyle: true
            compact: bar.width < 700
            showIcon: !bar.compact
        }
    }

    SignalSpy { id: workspace; target: bar; signalName: "workspaceRequested" }
    SignalSpy { id: overview; target: bar; signalName: "overviewRequested" }
    SignalSpy { id: scratch; target: bar; signalName: "scratchRequested" }
    SignalSpy { id: timeTools; target: bar; signalName: "timeRequested" }
    SignalSpy { id: controls; target: bar; signalName: "controlsRequested" }
    SignalSpy { id: menus; target: bar; signalName: "trayMenuRequested" }

    TestCase {
        name: "Taskbar"
        when: windowShown

        function init() {
            fixture.width = 1280;
            bar.activeWorkspace = 14;
            editorWindow.title = "Draft <notes>";
            bar.workspaces = [
                {id: 14, toplevels: {values: [editorWindow]}},
                {id: -99, name: "special:scratch", toplevels: {values: [{title: "Scratch terminal"}]}}
            ];
            bar.trayItems = Array.from({length: 12}, (_, index) => ({title: "Tray item " + index, icon: "", onlyMenu: true}));
            workspace.clear(); overview.clear(); scratch.clear(); timeTools.clear(); controls.clear(); menus.clear();
            waitForRendering(bar);
        }

        function test_workspace_range_and_controls() {
            compare(bar.firstWorkspace, 11);
            verify(findChild(bar, "taskbar-workspace-14").selected);
            compare(findChild(bar, "taskbar-workspace-14").windowCount, 1);
            mouseClick(findChild(bar, "taskbar-workspace-15"));
            compare(workspace.signalArguments[0][0], 15);
            mouseClick(findChild(bar, "taskbar-workspaces"), 10, 10, Qt.RightButton);
            compare(overview.count, 1);
            mouseClick(findChild(bar, "taskbar-scratch"));
            compare(scratch.count, 1);
            mouseClick(findChild(bar, "taskbar-clock"));
            compare(timeTools.count, 1);
            mouseClick(findChild(bar, "taskbar-controls"));
            compare(controls.count, 1);
        }

        function test_workspace_tooltips_follow_window_titles() {
            const occupied = findChild(bar, "taskbar-workspace-14");
            mouseMove(occupied, occupied.width / 2, occupied.height / 2);
            tryCompare(bar, "tooltipText", "Workspace 14, 1 window open\n• Draft <notes>");

            editorWindow.title = "Meeting notes";
            compare(bar.tooltipText, "Workspace 14, 1 window open\n• Meeting notes");
            bar.workspaces = [
                {id: 14, toplevels: {values: [editorWindow, {lastIpcObject: {class: "Terminal"}},
                    {title: "Browser\nProfile"}]}},
                bar.workspaces[1]
            ];
            compare(bar.tooltipText, "Workspace 14, 3 windows open\n• Meeting notes\n• Terminal\n• Browser Profile");

            const empty = findChild(bar, "taskbar-workspace-15");
            mouseMove(empty, empty.width / 2, empty.height / 2);
            tryCompare(bar, "tooltipText", "Workspace 15, empty");

            const scratchButton = findChild(bar, "taskbar-scratch");
            mouseMove(scratchButton, scratchButton.width / 2, scratchButton.height / 2);
            tryCompare(bar, "tooltipText", "Special workspace, 1 window open\n• Scratch terminal");
        }

        function test_narrow_bar_keeps_groups_separate_and_tray_reachable() {
            fixture.width = 320;
            const middle = findChild(bar, "taskbar-center");
            const right = findChild(bar, "taskbar-right");
            const tray = findChild(bar, "taskbar-tray");
            tryCompare(bar, "workspaceCount", 3);
            tryVerify(() => tray.width > 0 && tray.contentWidth > tray.width);
            verify(tray.width >= tray.itemAtIndex(0).width,
                "Tray " + tray.width + ", center " + middle.width + ", battery " + battery.width);
            compare(bar.firstWorkspace, 13);
            compare(battery.label, "100%");
            verify(middle.x >= battery.mapToItem(bar, battery.width, 0).x);
            verify(middle.x + middle.width <= right.x);
            mouseWheel(tray, tray.width / 2, tray.height / 2, 0, -120);
            verify(tray.contentX > 0);
            mouseClick(tray, tray.width / 2, tray.height / 2);
            compare(menus.count, 1);
            const position = menus.signalArguments[0][1];
            verify(position.x > middle.x + middle.width);
        }
    }
}
