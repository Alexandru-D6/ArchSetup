pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io

Item {
    id: source
    required property list<string> command
    property bool active: false
    property bool ready: false
    property var snapshot: ({})
    property var devices: []
    property var drivers: []
    property bool discovered: false
    property string error: ""
    property string operation: ""
    property int completed: 0
    property bool succeeded: false
    property string request: ""
    property var pending: null
    readonly property bool busy: pending !== null || operation !== ""

    function change(action, value) {
        if (!active || busy) return;
        if (process.running) {
            if (action) pending = {action: action, value: value};
            return;
        }
        if (action) error = "";
        if (action === "discover") discovered = false;
        operation = action;
        request = JSON.stringify({action: action, value: value});
        process.stdinEnabled = true;
        process.running = true;
    }
    onActiveChanged: {
        if (active) change("", null);
        else pending = null;
    }
    Component.onCompleted: if (active) change("", null)

    Process {
        id: process
        command: source.command
        onStarted: { write(source.request + "\n"); stdinEnabled = false; }
        stdout: StdioCollector { id: reply }
        // qmllint disable signal-handler-parameters
        onExited: exitCode => {
            try {
                const result = JSON.parse(reply.text);
                if (exitCode !== 0 || !result.ok) throw new Error(result.error || "The device service did not respond.");
                if (result.state) {
                    if (JSON.stringify(source.snapshot) !== JSON.stringify(result.state)) source.snapshot = result.state;
                    if (!source.ready) source.error = "";
                    source.ready = true;
                }
                if (result.devices) { source.devices = result.devices; source.drivers = result.drivers; source.discovered = true; }
                source.succeeded = true;
            } catch (error) {
                source.error = error.message || "The device service did not respond.";
                source.succeeded = false;
                if (!source.operation) source.ready = false;
            }
            if (source.operation) source.completed++;
            source.operation = "";
            if (source.pending) Qt.callLater(() => {
                const next = source.pending;
                source.pending = null;
                if (next) source.change(next.action, next.value);
            });
        }
        // qmllint enable signal-handler-parameters
    }
    Timer { interval: 4000; running: source.active; repeat: true; onTriggered: source.change("", null) }
}
