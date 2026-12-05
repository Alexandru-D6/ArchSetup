pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root
    property int stage: 0
    property bool failed: false
    function check(condition, description) {
        if (!condition) {
            failed = true;
            console.error("Shortcut fixture failed: " + description);
            Qt.quit();
        }
        return condition;
    }
    Component.onCompleted: Quickshell.watchFiles = false
    ShortcutSource { id: source; path: Quickshell.shellDir + "/../shortcuts.json" }
    FileView { id: writer; path: source.path }
    SearchSource {
        id: providers
        profile: Quickshell.shellDir + "/.."
        home: Quickshell.shellDir + "/test-home"
        query: search.query
        searchFiles: search.scope === "Files"
        calculate: search.scope === "All"
    }
    Item {
        width: 1280; height: 800
        SearchPalette {
            id: search
            width: 660
            height: implicitHeight
            home: providers.home
            filePaths: providers.paths
            calculation: providers.value
            bindings: source.bindings
            loadError: source.loadError
            scope: "Actions"
        }
    }
    Timer {
        interval: 50
        repeat: true
        running: true
        onTriggered: {
            if (root.failed) return;
            if (root.stage === 0 && source.bindings.length > 200) {
                search.query = "Super + Period";
                if (!root.check(search.results.length === 1 && search.results[0].target === "emoji",
                                "production emoji shortcut search")) return;
                search.query = "Super + Shift + S";
                root.stage = 1;
                writer.setText(JSON.stringify([
                    {key: "SUPER + SHIFT + S", description: "Updated screen snip", category: "Capture"},
                    {key: "SUPER + W", description: "Browser", category: "Applications"}
                ]));
            } else if (root.stage === 1 && source.bindings.length === 2) {
                if (!root.check(search.results.length === 1 && search.results[0].detail === "Capture", "map reload reapplies search")) return;
                root.stage = 2;
                writer.setText("[null]");
            } else if (root.stage === 2 && source.loadError.length > 0) {
                if (!root.check(source.bindings.length === 0 && search.results.length === 0, "invalid map clears stale results")) return;
                root.stage = 3;
                writer.setText("not JSON");
                source.loadError = "";
            } else if (root.stage === 3 && source.loadError.length > 0) {
                if (!root.check(search.results.length === 0, "malformed JSON is handled")) return;
                root.stage = 4;
                writer.setText(JSON.stringify([{key: "SUPER + SHIFT + S", description: "Recovered screen snip", category: "Capture"}]));
            } else if (root.stage === 4 && source.bindings.length === 1 && !source.loadError) {
                if (!root.check(search.results.length === 1 && search.results[0].title === "Recovered screen snip", "valid file recovers")) return;
                root.stage = 5;
                search.scope = "Files";
                search.query = "travel 2026";
            } else if (root.stage === 5 && search.results.length > 0) {
                if (!root.check(search.results.length === 2 && search.results.some(item => item.target.endsWith("travel notes\n2026.txt")),
                                "file search preserves names and finds files and folders by multiple terms")) return;
                root.stage = 6;
                search.scope = "All";
                search.query = "5 * (3 + 1)";
            } else if (root.stage === 6 && search.results.length > 0) {
                if (!root.check(search.results[0].kind === "calculation" && search.results[0].title === "20",
                                "calculation reuses the bounded calculator")) return;
                console.log("ARCHSETUP_SHORTCUT_FIXTURES_PASSED");
                Qt.quit();
            }
        }
    }
    Timer { interval: 5000; running: true; onTriggered: root.check(false, "timed out at stage " + root.stage) }
}
