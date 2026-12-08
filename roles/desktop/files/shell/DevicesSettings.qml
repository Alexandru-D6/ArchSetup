pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Flickable {
    id: page
    required property var store
    required property var registry
    required property var theme
    property string highlightedSetting: ""
    readonly property string keyboardField: "general.keyboard.layouts"
    readonly property var deviceSettings: registry.settings.filter(item => item.category === "devices" && item.id !== keyboardField)
    readonly property bool editable: store.loaded && !store.busy && !store.sourceError
    objectName: "settings-devices-scroll"
    contentWidth: width
    contentHeight: form.implicitHeight
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick
    ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

    function revealSetting(id) {
        const index = deviceSettings.findIndex(item => item.id === id);
        const entry = entries.itemAt(index);
        const row = id === keyboardField ? keyboardRow : entry;
        const control = id === keyboardField ? keyboardEditor : entry?.control;
        if (!row || !control) return false;
        contentY = Math.max(0, Math.min(row.y, contentHeight - height));
        highlightedSetting = id;
        highlightTimer.restart();
        if (control.focusPrimary) control.focusPrimary();
        else control.forceActiveFocus();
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
            delegate: ColumnLayout {
                id: entry
                required property var modelData
                required property int index
                readonly property Item control: editor.item
                Layout.fillWidth: true
                spacing: 8

                SectionHeading {
                    visible: !entry.modelData.action && (entry.index === 0 || page.deviceSettings[entry.index - 1].section !== text)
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
                        Layout.fillWidth: !!entry.modelData.action
                        Layout.alignment: row.horizontal ? Qt.AlignRight : Qt.AlignLeft
                        sourceComponent: entry.modelData.action ? manager : toggle

                        Component {
                            id: manager
                            SettingsButton {
                                objectName: "settings-manage-" + entry.modelData.action
                                theme: page.theme
                                text: "Manage"
                                Accessible.name: "Manage " + entry.modelData.label
                                enabled: !page.store.busy
                                onClicked: page.theme.deviceManagerRequested(entry.modelData.action)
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
        }
        Item { Layout.preferredHeight: 8 }
    }
}
