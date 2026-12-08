pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

FocusScope {
    id: page
    required property var store
    required property var registry
    required property var theme
    property string highlightedSetting: ""
    property string deviceSection: ""
    readonly property string keyboardField: "general.keyboard.layouts"
    readonly property var deviceSettings: registry.settings.filter(item => item.category === "devices" && item.id !== keyboardField)
    readonly property bool editable: store.loaded && !store.busy && !store.sourceError

    function revealSetting(id, openPanel = true) {
        const index = deviceSettings.findIndex(item => item.id === id);
        const panel = deviceSettings[index]?.panel;
        if (panel && openPanel) {
            openManager(panel);
            return true;
        }
        const entry = entries.itemAt(index) as DeviceEntry;
        const row = id === keyboardField ? keyboardRow : entry;
        const control = id === keyboardField ? keyboardEditor : entry?.control;
        if (!row || !control) return false;
        deviceSection = "";
        overview.contentY = Math.max(0, Math.min(row.y, overview.contentHeight - overview.height));
        highlightedSetting = id;
        highlightTimer.restart();
        if (control.focusPrimary) control.focusPrimary();
        else control.forceActiveFocus();
        return true;
    }

    function openManager(section) {
        deviceSection = section;
        managerScroll.contentY = 0;
        Qt.callLater(focusManager);
    }

    function focusManager() {
        if (deviceSection === "bluetooth") (manager.item as BluetoothPanel)?.focusPrimary();
        else if (deviceSection) managerBack.forceActiveFocus();
    }

    function backToDevices() {
        if (!deviceSection) return false;
        const id = 'devices.' + deviceSection;
        deviceSection = "";
        Qt.callLater(() => revealSetting(id, false));
        return true;
    }

    Timer { id: highlightTimer; interval: 1800; onTriggered: page.highlightedSetting = "" }

    component SectionHeading: Text {
        Layout.fillWidth: true
        color: page.theme.textColor
        font.family: page.theme.uiFont
        font.pixelSize: 17
        font.weight: Font.DemiBold
    }
    Flickable {
        id: overview
        anchors.fill: parent
        visible: page.deviceSection === ""
        objectName: "settings-devices-scroll"
        contentWidth: width
        contentHeight: form.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        ColumnLayout {
            id: form
            width: page.width - 12
            spacing: 12

            SectionHeading { text: "Devices"; font.pixelSize: 20 }
            SectionHeading { text: keyboardRow.metadata.section }
            SettingsRow {
                id: keyboardRow
                objectName: "settings-row-" + page.keyboardField
                Layout.fillWidth: true
                metadata: page.registry.setting(page.keyboardField)
                theme: page.theme
                highlighted: page.highlightedSetting === metadata.id
                error: page.store.fieldErrors[metadata.id] || page.store.catalogError
                KeyboardLayoutEditor {
                    id: keyboardEditor
                    objectName: "settings-keyboard"
                    Layout.fillWidth: true
                    theme: page.theme
                    layouts: page.store.draft[page.keyboardField] || []
                    catalog: page.store.catalog.layouts
                    maximumLayouts: page.store.catalog.maxLayouts
                    activeLayout: page.store.runtime.activeLayout || ""
                    enabled: page.editable && catalog.length > 0
                    onEdited: layouts => page.store.edit(page.keyboardField, layouts)
                }
            }

            Repeater {
                id: entries
                model: page.deviceSettings
                delegate: DeviceEntry {}
            }
            Item { Layout.preferredHeight: 8 }
        }
    }

    component DeviceEntry: ColumnLayout {
        id: entry
        required property var modelData
        required property int index
        readonly property Item control: editor.item as Item
        Layout.fillWidth: true
        spacing: 8

        SectionHeading {
            visible: !entry.modelData.panel && (entry.index === 0 || page.deviceSettings[entry.index - 1].section !== text)
            text: entry.modelData.section
        }

        SettingsRow {
            id: row
            objectName: "settings-row-" + metadata.id
            Layout.fillWidth: true
            inlineControl: true
            metadata: entry.modelData
            theme: page.theme
            highlighted: page.highlightedSetting === metadata.id
            error: page.store.fieldErrors[metadata.id] || ""

            Loader {
                id: editor
                Layout.fillWidth: !!entry.modelData.panel
                Layout.alignment: row.horizontal ? Qt.AlignRight : Qt.AlignLeft
                sourceComponent: entry.modelData.panel ? managerButton : toggle

                Component {
                    id: managerButton
                    SettingsButton {
                        objectName: "settings-manage-" + entry.modelData.panel
                        theme: page.theme
                        text: "Manage"
                        Accessible.name: "Manage " + entry.modelData.label
                        enabled: !page.store.busy
                        onClicked: page.openManager(entry.modelData.panel)
                    }
                }

                Component {
                    id: toggle
                    Switch {
                        id: control
                        objectName: "settings-toggle-" + entry.modelData.id
                        enabled: page.editable
                        checked: page.store.draft[entry.modelData.id] === true
                        Accessible.name: entry.modelData.label
                        Accessible.description: entry.modelData.description
                        onToggled: page.store.edit(entry.modelData.id, checked)
                        padding: 4
                        opacity: enabled ? 1 : 0.5

                        indicator: Rectangle {
                            implicitWidth: 44
                            implicitHeight: 24
                            x: control.leftPadding
                            y: (control.height - height) / 2
                            radius: height / 2
                            color: control.checked ? page.theme.accent : page.theme.raised
                            border.width: control.activeFocus ? 2 : 1
                            border.color: control.activeFocus ? page.theme.textColor : page.theme.accent
                            Rectangle {
                                width: 16
                                height: width
                                x: control.checked ? parent.width - width - 4 : 4
                                anchors.verticalCenter: parent.verticalCenter
                                radius: width / 2
                                color: control.checked ? page.theme.accentText : page.theme.muted
                            }
                        }
                    }
                }
            }
        }
    }

    Flickable {
        id: managerScroll
        objectName: "settings-device-manager-scroll"
        anchors.fill: parent
        visible: page.deviceSection !== ""
        contentWidth: width
        contentHeight: managerForm.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

        ColumnLayout {
            id: managerForm
            width: managerScroll.width - 12
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                visible: page.deviceSection !== "bluetooth"
                SettingsButton {
                    id: managerBack
                    objectName: "settings-device-back"
                    theme: page.theme
                    text: "Back"
                    Accessible.name: "Back to devices"
                    onClicked: page.backToDevices()
                }
                SectionHeading {
                    text: page.registry.setting("devices." + page.deviceSection)?.label || ""
                    font.pixelSize: 20
                }
            }
            Loader {
                id: manager
                Layout.fillWidth: true
                active: managerScroll.visible
                sourceComponent: ({printers: printers, audio: audio, bluetooth: bluetooth})[page.deviceSection] || null
                onLoaded: Qt.callLater(page.focusManager)
            }
            Item { Layout.preferredHeight: 8 }
        }
    }

    Component {
        id: printers
        PrinterSettings { objectName: "settings-printers-panel"; theme: page.theme; source: page.theme.deviceSources.printers || null }
    }
    Component {
        id: audio
        AudioSettings { objectName: "settings-audio-panel"; theme: page.theme; source: page.theme.deviceSources.audio || null }
    }
    Component {
        id: bluetooth
        BluetoothPanel {
            objectName: "settings-bluetooth-panel"
            readonly property var source: page.theme.deviceSources.bluetooth || null
            theme: page.theme
            advanced: true
            snapshot: source?.snapshot || ({})
            ready: source?.ready ?? false
            busy: source?.busy ?? false
            operation: source?.operation || ""
            error: source?.error || ""
            prompt: source?.prompt || null
            onBackRequested: page.backToDevices()
            onControlRequested: (action, value) => source?.change(action, value)
        }
    }
}
