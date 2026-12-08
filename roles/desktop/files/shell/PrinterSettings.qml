pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: printSettings
    required property var theme
    property var source: null
    property string selected: ""
    property bool adding: false
    property string confirmation: ""
    property bool submitting: false
    readonly property var queues: source?.snapshot?.printers || []
    readonly property var jobs: source?.snapshot?.jobs || []
    readonly property var queue: queues.find(item => item.id === selected) || queues.find(item => item.default) || queues[0] || null
    readonly property bool editable: source?.ready === true && !source.busy
    spacing: 12

    function change(action, id) { source?.change(action, {id: id}); }

    Connections {
        target: printSettings.source
        ignoreUnknownSignals: true
        function onCompletedChanged() {
            if (!printSettings.submitting) return;
            printSettings.submitting = false;
            if (printSettings.source.succeeded) {
                printSettings.selected = queueName.text.trim();
                printSettings.adding = false;
                queueName.clear();
                address.clear();
            }
        }
    }

    component Label: Text {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        font.family: printSettings.theme.uiFont
        font.pixelSize: 13
        color: printSettings.theme.textColor
    }
    component Action: SettingsButton {
        theme: printSettings.theme
        enabled: printSettings.editable
    }

    Label {
        visible: text.length > 0
        text: printSettings.source?.error || (printSettings.source?.ready ? "" : "Loading print queues…")
        color: printSettings.source?.error ? printSettings.theme.accent : printSettings.theme.muted
    }
    SettingsRow {
        Layout.fillWidth: true
        theme: printSettings.theme
        metadata: ({label: "Print queues", description: "Choose a printer to view its status or change its settings."})
        SettingsComboBox {
            objectName: "settings-printer-queue"
            Layout.fillWidth: true
            theme: printSettings.theme
            model: printSettings.queues
            currentIndex: model.findIndex(item => item.id === printSettings.queue?.id)
            displayText: count ? currentText : "No printers configured"
            enabled: printSettings.editable && count > 0
            Accessible.name: "Print queue"
            onActivated: { printSettings.selected = currentValue; printSettings.confirmation = ""; }
        }
        Label {
            visible: printSettings.queue !== null
            text: [printSettings.queue?.paused ? "Paused" : "Enabled", printSettings.queue?.default ? "Default printer" : "",
                   printSettings.queue?.accepting === false ? "Not accepting jobs" : "",
                   printSettings.queue?.model, printSettings.queue?.location, printSettings.queue?.reason].filter(Boolean).join(" · ")
        }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            visible: printSettings.queue !== null
            Action {
                objectName: "settings-printer-default"
                text: "Make default"
                enabled: printSettings.editable && !printSettings.queue?.default
                onClicked: printSettings.change("default", printSettings.queue.id)
            }
            Action {
                objectName: "settings-printer-pause"
                text: printSettings.queue?.paused ? "Resume" : "Pause"
                onClicked: printSettings.change(printSettings.queue.paused ? "resume" : "pause", printSettings.queue.id)
            }
            Action { text: "Print test page"; onClicked: printSettings.change("test", printSettings.queue.id) }
            Action {
                text: printSettings.queue?.accepting ? "Reject new jobs" : "Accept jobs"
                onClicked: printSettings.change(printSettings.queue.accepting ? "reject" : "accept", printSettings.queue.id)
            }
            Action { text: "Remove printer"; onClicked: printSettings.confirmation = printSettings.queue.id }
        }
        Label {
            visible: printSettings.confirmation !== ""
            text: "Remove the print queue “" + printSettings.confirmation + "”?"
        }
        Flow {
            Layout.fillWidth: true
            visible: printSettings.confirmation !== ""
            spacing: 6
            Action { text: "Keep printer"; onClicked: printSettings.confirmation = "" }
            Action {
                text: "Remove queue"
                onClicked: { printSettings.change("remove", printSettings.confirmation); printSettings.confirmation = ""; }
            }
        }
        Action {
            objectName: "settings-printer-add"
            visible: !printSettings.adding
            text: "Add printer"
            primary: true
            onClicked: { printSettings.adding = true; queueName.forceActiveFocus(); }
        }
    }

    SettingsRow {
        visible: printSettings.adding
        Layout.fillWidth: true
        theme: printSettings.theme
        metadata: ({label: "Add a printer", description: "Find a printer or enter its address. Use IPP Everywhere for a compatible network printer."})
        Action {
            objectName: "settings-printer-discover"
            text: printSettings.source?.operation === "discover" ? "Finding printers…" : "Find printers and drivers"
            onClicked: printSettings.source.change("discover", null)
        }
        Label {
            visible: printSettings.source?.discovered === true && !printSettings.source.devices.length
            text: "No printers found. You can enter a printer address below."
            color: printSettings.theme.muted
        }
        SettingsComboBox {
            visible: count > 0
            Layout.fillWidth: true
            theme: printSettings.theme
            model: printSettings.source?.devices || []
            currentIndex: model.findIndex(item => item.id === address.text)
            displayText: currentIndex < 0 ? "Choose a discovered printer" : currentText
            Accessible.name: "Discovered printer"
            enabled: printSettings.editable
            onActivated: address.text = currentValue
        }
        SettingsField {
            id: queueName
            objectName: "settings-printer-name"
            Layout.fillWidth: true
            theme: printSettings.theme
            placeholderText: "Print queue name"
            Accessible.name: placeholderText
            maximumLength: 127
            enabled: printSettings.editable
        }
        SettingsField {
            id: address
            objectName: "settings-printer-address"
            Layout.fillWidth: true
            theme: printSettings.theme
            placeholderText: "ipp://printer.local/ipp/print"
            Accessible.name: "Printer address"
            maximumLength: 1024
            enabled: printSettings.editable
        }
        SettingsPicker {
            id: driver
            objectName: "settings-printer-driver"
            Layout.fillWidth: true
            theme: printSettings.theme
            items: printSettings.source?.drivers?.length ? printSettings.source.drivers : [{id: "everywhere", name: "IPP Everywhere"}]
            value: "everywhere"
            placeholder: "Search installed printer drivers"
            choicePlaceholder: "Choose a printer driver"
            enabled: printSettings.editable
            onSelected: id => value = id
        }
        Flow {
            Layout.fillWidth: true
            spacing: 6
            Action { text: "Cancel"; onClicked: printSettings.adding = false }
            Action {
                objectName: "settings-printer-create"
                text: printSettings.submitting ? "Adding…" : "Create print queue"
                primary: true
                enabled: printSettings.editable && queueName.text.trim() !== "" && address.text.trim() !== ""
                onClicked: {
                    printSettings.submitting = true;
                    printSettings.source.change("add", {id: queueName.text.trim(), uri: address.text.trim(), driver: driver.value});
                }
            }
        }
    }

    Label { text: "Your print jobs"; font.pixelSize: 17; font.weight: Font.DemiBold }
    Label {
        visible: printSettings.source?.ready === true && !printSettings.jobs.length
        text: "No active print jobs."
        color: printSettings.theme.muted
    }
    Repeater {
        model: printSettings.jobs
        delegate: SettingsRow {
            id: job
            required property var modelData
            Layout.fillWidth: true
            theme: printSettings.theme
            metadata: ({label: modelData.name, description: modelData.printer + " · " + modelData.state})
            Flow {
                Layout.fillWidth: true
                spacing: 6
                Action {
                    text: job.modelData.held ? "Release" : "Hold"
                    onClicked: printSettings.change(job.modelData.held ? "release" : "hold", job.modelData.id)
                }
                Action { text: "Cancel job"; onClicked: printSettings.change("cancel", job.modelData.id) }
            }
        }
    }
}
