pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: audio
    required property var theme
    property var source: null
    readonly property var audioState: source?.snapshot || ({})
    readonly property bool editable: source?.ready === true && !source.busy
    spacing: 12

    function change(action, kind, id, setting = null) {
        source?.change(action, {kind: kind, id: id, setting: setting});
    }

    component Label: Text {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        font.family: audio.theme.uiFont
        font.pixelSize: 13
        color: audio.theme.textColor
    }

    component Level: RowLayout {
        id: level
        required property string kind
        required property var device
        Layout.fillWidth: true
        visible: device !== null
        enabled: audio.editable && device !== null
        Slider {
            id: slider
            Layout.fillWidth: true
            Layout.preferredHeight: 32
            from: 0; to: 100; stepSize: 1
            value: level.device?.volume ?? 0
            Accessible.name: "Volume for " + (level.device?.name || "audio device")
            background: Rectangle {
                x: slider.leftPadding
                y: (slider.height - height) / 2
                width: slider.availableWidth
                height: 7
                radius: 4
                color: Qt.tint(audio.theme.raised, audio.theme.lineColor)
                Rectangle {
                    width: slider.visualPosition * parent.width
                    height: parent.height
                    radius: parent.radius
                    color: audio.theme.accent
                }
            }
            handle: Rectangle {
                x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                y: (slider.height - height) / 2
                width: 16; height: 16; radius: 8
                color: audio.theme.accent
                border.width: slider.visualFocus ? 2 : 1
                border.color: slider.visualFocus ? audio.theme.textColor : audio.theme.accentText
            }
            function commit() {
                const next = Math.round(value);
                if (level.device && next !== level.device.volume) audio.change("volume", level.kind, level.device.id, next);
            }
            onMoved: if (!pressed) commit()
            onPressedChanged: if (!pressed) commit()
        }
        Label { Layout.fillWidth: false; text: Math.round(slider.value) + "%" }
        SettingsButton {
            theme: audio.theme
            text: level.device?.muted ? "Unmute" : "Mute"
            Accessible.name: text + " " + (level.device?.name || "audio device")
            onClicked: audio.change("mute", level.kind, level.device.id, !level.device.muted)
        }
    }

    component DefaultDevice: SettingsRow {
        id: row
        required property string kind
        required property var devices
        readonly property string current: audio.audioState[kind] || ""
        readonly property var device: devices.find(item => item.id === current) || null
        Layout.fillWidth: true
        theme: audio.theme
        SettingsComboBox {
            objectName: "settings-audio-" + row.kind
            Layout.fillWidth: true
            theme: audio.theme
            model: row.devices
            currentIndex: model.findIndex(item => item.id === row.current)
            displayText: currentIndex < 0 ? (count ? "Choose a device" : "No device available") : currentText
            enabled: audio.editable && count > 0
            Accessible.name: row.metadata.label
            onActivated: audio.change("default", row.kind, currentValue)
        }
        Level { kind: row.kind; device: row.device }
    }

    Label {
        visible: text.length > 0
        text: audio.source?.error || (audio.source?.ready ? "" : "Loading audio devices…")
        color: audio.source?.error ? audio.theme.accent : audio.theme.muted
    }
    DefaultDevice {
        kind: "output"
        devices: audio.audioState.outputs || []
        metadata: ({label: "Output", description: "Choose the default speaker or headphones."})
    }
    DefaultDevice {
        kind: "input"
        devices: audio.audioState.inputs || []
        metadata: ({label: "Input", description: "Choose the default microphone and adjust its level."})
    }
    Label {
        text: "Application playback"
        font.pixelSize: 17
        font.weight: Font.DemiBold
    }
    Label {
        visible: audio.source?.ready === true && !(audio.audioState.playback || []).length
        text: "No applications are playing audio."
        color: audio.theme.muted
    }
    Repeater {
        model: audio.audioState.playback || []
        delegate: SettingsRow {
            id: playback
            required property var modelData
            Layout.fillWidth: true
            theme: audio.theme
            metadata: ({label: modelData.name, description: "Playback device and volume"})
            SettingsComboBox {
                Layout.fillWidth: true
                theme: audio.theme
                model: audio.audioState.outputs || []
                currentIndex: model.findIndex(item => item.id === playback.modelData.output)
                displayText: currentIndex < 0 ? "Choose an output" : currentText
                enabled: audio.editable && count > 0
                Accessible.name: "Output for " + playback.modelData.name
                onActivated: audio.change("route", "playback", playback.modelData.id, currentValue)
            }
            Level { kind: "playback"; device: playback.modelData }
        }
    }
    Label {
        visible: (audio.audioState.cards || []).length > 0
        text: "Hardware profiles"
        font.pixelSize: 17
        font.weight: Font.DemiBold
    }
    Repeater {
        model: audio.audioState.cards || []
        delegate: SettingsRow {
            id: card
            required property var modelData
            Layout.fillWidth: true
            inlineControl: true
            theme: audio.theme
            metadata: ({label: modelData.name, description: "Available input and output modes"})
            SettingsComboBox {
                Layout.fillWidth: true
                theme: audio.theme
                model: card.modelData.profiles
                currentIndex: model.findIndex(item => item.id === card.modelData.profile)
                enabled: audio.editable && count > 0
                Accessible.name: card.modelData.name + " profile"
                onActivated: audio.change("profile", "card", card.modelData.id, currentValue)
            }
        }
    }
}
