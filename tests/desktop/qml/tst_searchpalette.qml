import QtQuick
import QtTest
import "../../../roles/desktop/files/shell"

Item {
    id: fixture
    width: 800
    height: 600

    SearchPalette {
        id: search
        width: Math.min(660, parent.width - 24)
        height: implicitHeight
        appItems: [{id: "app:sample", kind: "app", title: "Sample Browser",
            detail: "Web browser", target: "sample-browser", searchTerms: "internet"}]
        bindings: [
            {key: "SUPER + Return", description: "Terminal", category: "Applications", action: "terminal"},
            {key: "SUPER + W", description: "Browser", category: "Applications", action: "browser"},
            {key: "SUPER + SHIFT + S", description: "Screen snip", category: "Utilities", action: "screenshot"},
            {key: "CTRL + SUPER + SHIFT + S", description: "Screen snip", category: "Utilities", action: "screenshot"},
            {key: "SUPER + Left", description: "Focus left", category: "Windows"},
            {key: "SUPER + ALT + R", description: "Start / stop region recording", category: "Utilities", action: "record-region"}
        ]
    }

    SignalSpy { id: actions; target: search; signalName: "actionRequested" }
    SignalSpy { id: apps; target: search; signalName: "appRequested" }
    SignalSpy { id: dismissal; target: search; signalName: "dismissed" }

    TestCase {
        name: "DesktopSearch"
        when: windowShown

        function init() {
            actions.clear();
            apps.clear();
            dismissal.clear();
            fixture.width = 800;
            fixture.height = 600;
            search.open("All");
            tryCompare(findChild(search, "desktop-search-input"), "activeFocus", true);
        }

        function test_actions_show_every_binding_and_filter_keys() {
            keyClick(Qt.Key_3, Qt.ControlModifier);
            compare(search.scope, "Actions");
            compare(search.results.filter(item => item.keys).length, search.bindings.length);
            search.query = "sUpEr + shift + s";
            compare(search.results.length, 2);
            compare(search.results[0].keys, ["Super", "Shift", "S"]);
            compare(search.results[1].keys, ["Ctrl", "Super", "Shift", "S"]);
            search.query = "return";
            compare(search.results[0].keys, ["Super", "Enter"]);
            search.query = "windows";
            compare(search.results[0].title, "Focus left");
        }

        function test_keyboard_runs_selected_action() {
            search.open("Actions");
            keyClick(Qt.Key_Down);
            keyClick(Qt.Key_Return);
            compare(actions.count, 1);
            compare(actions.signalArguments[0][0], "browser");
            compare(dismissal.count, 1);
        }

        function test_actions_group_by_category_and_navigate_across_headings() {
            search.open("Actions");
            const list = findChild(search, "desktop-search-results");
            compare(search.results.map(item => item.detail), [
                "Applications", "Applications", "Applications", "Applications",
                "Utilities", "Utilities", "Utilities", "Windows", "Appearance"
            ]);
            tryCompare(list, "currentSection", "Applications");
            tryVerify(() => list.itemAtIndex(0) && list.itemAtIndex(0).y > 0);
            search.moveSelection(3);
            keyClick(Qt.Key_Down);
            compare(search.selected.title, "Screen snip");
            search.query = "windows";
            tryCompare(list, "currentSection", "Windows");
            compare(list.count, 1);
            verify(list.height >= list.itemAtIndex(0).height + list.headingHeight);
            search.setScope("All");
            tryCompare(list, "currentSection", "");
        }

        function test_utility_commands_remain_available() {
            search.open("Actions");
            search.query = "color theme";
            compare(search.results.length, 1);
            compare(search.results[0].keys, undefined);
            keyClick(Qt.Key_Return);
            compare(actions.signalArguments[0][0], "theme-select");
            search.query = "region recording";
            keyClick(Qt.Key_Return);
            compare(actions.signalArguments[1][0], "record-region");
        }

        function test_reference_shortcuts_remain_visible() {
            search.open("Actions");
            search.query = "focus left";
            compare(search.results.length, 1);
            keyClick(Qt.Key_Return);
            compare(actions.count, 0);
            compare(dismissal.count, 0);
            keyClick(Qt.Key_Escape);
            compare(dismissal.count, 1);
        }

        function test_apps_scope_searches_keywords_and_opens_app() {
            keyClick(Qt.Key_1, Qt.ControlModifier);
            search.query = "internet";
            compare(search.results.length, 1);
            keyClick(Qt.Key_Return);
            compare(apps.count, 1);
            compare(apps.signalArguments[0][0], "sample-browser");
        }

        function test_scopes_and_reopen() {
            keyClick(Qt.Key_Tab);
            compare(search.scope, "Apps");
            keyClick(Qt.Key_Tab, Qt.ShiftModifier);
            compare(search.scope, "All");
            search.query = "terminal";
            keyClick(Qt.Key_3, Qt.ControlModifier);
            compare(search.results[0].title, "Terminal");
            search.open("All");
            compare(search.query, "");
            compare(search.scope, "All");
        }

        function test_small_viewport() {
            fixture.width = 320;
            fixture.height = 240;
            search.open("Actions");
            waitForRendering(search);
            const list = findChild(search, "desktop-search-results");
            verify(search.width < fixture.width);
            verify(search.height <= fixture.height);
            verify(list.height < list.contentHeight);
        }
    }
}
