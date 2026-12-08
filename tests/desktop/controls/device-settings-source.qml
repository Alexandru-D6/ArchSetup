import QtQuick
import Quickshell

ShellRoot {
    id: root
    property int step: 0
    DeviceSettingsSource {
        id: source
        active: true
        command: [Quickshell.shellDir + "/helper"]
        onCompletedChanged: {
            if (root.step === 1 && succeeded && snapshot.paused) {
                root.step = 2;
            } else if (root.step === 3 && succeeded && discovered && devices.length === 1) {
                console.log("ARCHSETUP_DEVICE_SOURCE_OK");
                Qt.quit();
            }
        }
    }
    Timer {
        interval: 30; repeat: true; running: true
        onTriggered: {
            if (root.step === 0) { root.step = 1; source.change("pause", {id: "test"}); }
            else if (root.step === 2) { root.step = 3; source.change("discover", null); }
        }
    }
    Timer { interval: 5000; running: true; onTriggered: Qt.quit() }
}
