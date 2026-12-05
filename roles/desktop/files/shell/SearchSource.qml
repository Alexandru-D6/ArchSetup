pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: source
    required property string profile
    property string home: Quickshell.env("HOME") || ""
    property var windows: []
    readonly property var appItems: DesktopEntries.applications.values.filter(app => !app.noDisplay).map(app => ({
        id: "app:" + app.id, kind: "app", title: app.name, detail: app.genericName || "Application",
        icon: app.icon, target: app.id, searchTerms: [app.id, app.comment, ...app.keywords].join(" ")
    })).sort((a, b) => a.title.localeCompare(b.title))
    readonly property var windowItems: windows.filter(window => window.wayland).map(window => ({
        id: "window:" + window.address, kind: "window", title: window.title || window.wayland.appId || "Window",
        detail: "Open window", icon: DesktopEntries.heuristicLookup(window.wayland.appId)?.icon,
        searchTerms: window.wayland.appId, target: window.wayland
    }))
    property string query
    property bool searchFiles: false
    property bool calculate: false
    readonly property string fileQuery: searchFiles && query.length >= 2 && query.length <= 256 ? query : ""
    readonly property string expression: {
        const value = query.replace(/^=\s*/, "");
        return calculate && value.length <= 200 && /^[\d.eE+*/%()\s-]+$/.test(value)
            && /\d/.test(value) && (query.startsWith("=") || /[+*/%()\-]/.test(value)) ? value : "";
    }
    property var paths: []
    property string value: ""
    property string fileError: ""
    readonly property bool searching: fileQuery !== "" && (fileDelay.running || files.running)

    onFileQueryChanged: {
        paths = [];
        fileError = "";
        files.running = false;
        if (fileQuery) fileDelay.restart();
        else fileDelay.stop();
    }
    onExpressionChanged: {
        value = "";
        calculator.running = false;
        if (expression) calculationDelay.restart();
        else calculationDelay.stop();
    }

    Timer {
        id: fileDelay
        interval: 130
        onTriggered: {
            const terms = source.fileQuery.split(/\s+/);
            const command = ["fd", "--absolute-path", "--color=never", "--print0",
                "--ignore-case", "--fixed-strings", "--threads=2", "--max-results=60",
                "--type=file", "--type=directory"];
            for (const term of terms.slice(1)) command.push("--and=" + term);
            files.request = source.fileQuery;
            files.command = command.concat(["--", terms[0], source.home]);
            files.running = true;
        }
    }

    Process {
        id: files
        property string request
        stdout: StdioCollector { id: fileOutput }
        onExited: exitCode => {
            if (request !== source.fileQuery) return;
            if (exitCode === 0) source.paths = fileOutput.text.split("\0").filter(Boolean);
            else source.fileError = "File search unavailable";
        }
    }

    Timer {
        id: calculationDelay
        interval: 85
        onTriggered: {
            calculator.request = source.expression;
            calculator.command = [source.profile + "/bin/desktop-action", "search-calculate:" + source.expression];
            calculator.running = true;
        }
    }

    Process {
        id: calculator
        property string request
        stdout: StdioCollector { id: calculationOutput }
        onExited: exitCode => {
            if (exitCode === 0 && request === source.expression) source.value = calculationOutput.text.trim();
        }
    }
}
