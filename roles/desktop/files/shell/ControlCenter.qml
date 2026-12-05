pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

FocusScope {
    id: center
    property color surface: "#fff8f9"
    property color raised: "#ffe7eb"
    property color textColor: "#3d2c32"
    property color muted: Qt.tint(textColor, Qt.alpha(surface, 0.24))
    property color accent: "#bd0056"
    property color accentText: "white"
    property string uiFont: "DejaVu Sans"
    property bool reducedMotion: false
    property var snapshot: ({})
    property bool busy: false
    property string busyAction: ""
    property string error: ""
    property bool nightEnabled: false
    property bool dnd: false
    property var notifications: []
    property bool audioDetails: false
    property bool vpnDetails: false
    property bool wifiDetails: false
    property bool bluetoothDetails: false
    property bool bluetoothReady: false
    property bool bluetoothBusy: false
    property string bluetoothOperation: ""
    property string bluetoothError: ""
    property var bluetoothPrompt: null
    property bool vpnBusy: false
    property string vpnOperation: ""
    property string vpnError: ""
    readonly property string vpnProviderName: snapshot.vpnProviderName || "Proton VPN"
    readonly property var output: (snapshot.outputs || []).find(device => device.id === snapshot.output)
    readonly property var input: (snapshot.inputs || []).find(device => device.id === snapshot.input)
    readonly property bool showingDetails: wifiDetails || bluetoothDetails || vpnDetails
    readonly property int inset: width < 360 ? 12 : 18
    readonly property int sectionGap: 12
    readonly property color insetColor: Qt.tint(surface, Qt.alpha(raised, 0.52))
    readonly property color lineColor: Qt.alpha(textColor, 0.16)
    signal closed()
    signal settingsRequested()
    signal powerRequested()
    signal controlRequested(string action, var value)
    signal wifiDeviceRequested(string device)
    signal bluetoothRequested(string action, var value)
    signal vpnRequested(string action, var value)
    signal vpnRefreshRequested()
    signal launchRequested(string action)
    signal nightRequested()
    signal dndRequested()
    signal clearRequested()
    implicitWidth: 420
    implicitHeight: 900
    Keys.onEscapePressed: { if (wifiDetails) wifiDetails = false; else if (bluetoothDetails) bluetoothDetails = false; else if (vpnDetails) vpnDetails = false; else closed(); }
    onVisibleChanged: if (!visible) { wifiDetails = false; bluetoothDetails = false; vpnDetails = false; }
    onWifiDetailsChanged: Qt.callLater(scrollToTop)
    onBluetoothDetailsChanged: Qt.callLater(scrollToTop)
    onVpnDetailsChanged: Qt.callLater(scrollToTop)
    function scrollToTop() {
        const view = actionScroll.contentItem as Flickable;
        if (view) view.contentY = 0;
    }
    function openWifi() {
        vpnDetails = false;
        bluetoothDetails = false;
        wifiDetails = true;
        if (snapshot.wifiEnabled && !snapshot.wifiScanning && !busy)
            controlRequested("wifi-scan", {device: snapshot.wifiDevice});
    }
    function openBluetooth() { wifiDetails = false; vpnDetails = false; bluetoothDetails = true; }
    function openVpn() { wifiDetails = false; bluetoothDetails = false; vpnDetails = true; vpnRefreshRequested(); }
    function uptime(seconds) {
        const minutes = Math.floor((seconds || 0) / 60);
        const hours = Math.floor(minutes / 60);
        return "Up " + (hours >= 24 ? Math.floor(hours / 24) + "d " : "") + (hours % 24) + "h " + (minutes % 60) + "m";
    }
    component IconButton: Button {
        id: button
        required property string symbol
        property bool selected: false
        implicitWidth: 32
        implicitHeight: 32
        padding: 6
        hoverEnabled: true
        opacity: enabled ? 1 : 0.58
        background: Rectangle {
            radius: 9
            color: button.selected ? center.accent
                : button.hovered || button.down ? center.raised : "transparent"
            border.width: button.visualFocus ? 2 : 0
            border.color: button.selected ? center.accentText : center.accent
        }
        contentItem: SessionIcon {
            name: button.symbol
            implicitWidth: 20
            implicitHeight: 20
            color: button.selected ? center.accentText : center.textColor
        }
        ToolTip.visible: hovered
        ToolTip.text: Accessible.name
        ToolTip.delay: 500
    }

    component PanelScrollBar: ScrollBar {
        id: bar
        implicitWidth: 7
        padding: 1
        contentItem: Rectangle {
            implicitWidth: 5
            implicitHeight: 28
            radius: width / 2
            color: Qt.alpha(center.textColor, 0.42)
            opacity: bar.active ? 1 : 0
        }
    }

    component AudioDevicePicker: SettingsComboBox {
        id: picker
        theme: center
        Layout.fillWidth: true
        implicitHeight: 34
        rightPadding: indicator.width + 16
        indicator: SessionIcon {
            x: picker.width - width - 9
            y: (picker.height - height) / 2
            width: 18
            height: 18
            name: "chevron"
            rotation: 90
            color: picker.activeFocus ? center.accent : center.muted
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: 26
        border.width: 1
        border.color: Qt.alpha(center.textColor, 0.27)
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.tint(center.surface, Qt.alpha(center.accent, 0.055)) }
            GradientStop { position: 0.5; color: center.surface }
            GradientStop { position: 1; color: center.surface }
        }
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: center.inset
        spacing: center.sectionGap

        RowLayout {
            id: sessionHeader
            Layout.fillWidth: true
            spacing: 8
            ColumnLayout {
                Layout.fillWidth: true; spacing: 2
                Text { text: "Control center"; font.family: center.uiFont; font.pixelSize: 19; font.weight: Font.DemiBold; color: center.textColor; Layout.fillWidth: true; elide: Text.ElideRight }
                Text { objectName: "uptime"; text: center.uptime(center.snapshot.uptime); font.family: center.uiFont; font.pixelSize: 12; color: center.muted; Layout.fillWidth: true; elide: Text.ElideRight }
            }
            Pane {
                padding: 3
                background: Rectangle { radius: 12; color: center.insetColor; border.width: 1; border.color: center.lineColor }
                contentItem: RowLayout {
                    spacing: 1
                    IconButton { objectName: "settings"; symbol: "settings"; Accessible.name: "Settings"; onClicked: center.settingsRequested() }
                    IconButton { objectName: "power"; symbol: "poweroff"; Accessible.name: "Power and session"; onClicked: center.powerRequested() }
                    IconButton { objectName: "close"; symbol: "close"; Accessible.name: "Close control center"; onClicked: center.closed() }
                }
            }
        }

        ScrollView {
            id: actionScroll
            objectName: "quick-settings-scroll"
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(actions.implicitHeight, Math.max(0,
                center.height - 2 * center.inset - 3 * center.sectionGap - sessionHeader.implicitHeight
                - notificationHeader.implicitHeight - Math.max(68, center.height * 0.24)))
            contentWidth: availableWidth
            clip: true
            // Constrain the transformed tile icons to the scroll viewport.
            layer.enabled: contentHeight > availableHeight
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            ScrollBar.vertical: PanelScrollBar {}
            ColumnLayout {
                id: actions
                width: actionScroll.availableWidth
                WifiPanel {
                    objectName: "wifi-panel"; theme: center; Layout.fillWidth: true; visible: center.wifiDetails
                    snapshot: center.snapshot; busy: center.busy; busyAction: center.busyAction; error: center.error
                    onBackRequested: center.wifiDetails = false
                    onControlRequested: (action, value) => center.controlRequested(action, value)
                    onDeviceRequested: device => center.wifiDeviceRequested(device)
                    onSelectedChanged: if (selected) Qt.callLater(center.scrollToTop)
                }
                BluetoothPanel {
                    objectName: "bluetooth-panel"; theme: center; Layout.fillWidth: true; visible: center.bluetoothDetails
                    snapshot: center.snapshot; ready: center.bluetoothReady; busy: center.bluetoothBusy
                    operation: center.bluetoothOperation; error: center.bluetoothError; prompt: center.bluetoothPrompt
                    onBackRequested: center.bluetoothDetails = false
                    onControlRequested: (action, value) => center.bluetoothRequested(action, value)
                    onSelectedIdChanged: if (selectedId) Qt.callLater(center.scrollToTop)
                    onPromptChanged: if (prompt) Qt.callLater(center.scrollToTop)
                }
                VpnPanel {
                    objectName: "vpn-panel"; theme: center; Layout.fillWidth: true; visible: center.vpnDetails
                    snapshot: center.snapshot; busy: center.vpnBusy; operation: center.vpnOperation; error: center.vpnError
                    onBackRequested: center.vpnDetails = false
                    onProviderRequested: provider => center.vpnRequested("select-provider", provider)
                    onControlRequested: (action, value) => center.vpnRequested(action, value)
                    onSigninRequested: center.launchRequested("vpn-signin")
                    onRefreshRequested: center.vpnRefreshRequested()
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: !center.showingDetails
                    spacing: 10
                    GridLayout {
                        Layout.fillWidth: true
                        columns: center.width < 340 ? 1 : 2
                        uniformCellWidths: true
                        rowSpacing: 8
                        columnSpacing: 8
                        QuickTile {
                            objectName: "wifi"; theme: center; symbol: "wifi"; text: "Wi-Fi"; Layout.fillWidth: true
                            selected: center.snapshot.wifiEnabled === true && available
                            available: center.snapshot.wifiAvailable === true
                            subtitle: !available ? "No adapter" : selected ? center.snapshot.wifiName || "Not connected" : "Off"
                            hasDetails: true; enabled: !center.busy
                            onClicked: if (available) center.controlRequested("wifi-power", {device: center.snapshot.wifiDevice, enabled: !selected})
                            onDetailsRequested: center.openWifi()
                        }
                        QuickTile {
                            objectName: "bluetooth"; theme: center; symbol: "bluetooth"; text: "Bluetooth"; Layout.fillWidth: true
                            selected: center.snapshot.bluetoothEnabled === true && available
                            available: center.snapshot.bluetoothAvailable === true
                            subtitle: !available ? "No adapter" : selected ? "On" : "Off"
                            hasDetails: true; enabled: !center.busy && !center.bluetoothBusy
                            onClicked: if (available && center.bluetoothReady) center.controlRequested("bluetooth", !selected)
                            onDetailsRequested: center.openBluetooth()
                        }
                        QuickTile {
                            objectName: "mic"; theme: center; symbol: "mic"; text: "Microphone"; Layout.fillWidth: true
                            available: !!center.input; selected: available && !center.input.muted
                            subtitle: !available ? "No input" : selected ? "Enabled" : "Muted"
                            hasDetails: true; enabled: !center.busy
                            onClicked: if (available) center.controlRequested("mic", selected)
                            onDetailsRequested: center.audioDetails = !center.audioDetails
                        }
                        QuickTile {
                            objectName: "night"; theme: center; symbol: "suspend"; text: "Night light"; Layout.fillWidth: true
                            available: center.snapshot.nightAvailable === true; selected: center.nightEnabled
                            subtitle: !available ? "Needs hyprsunset" : selected ? "Warm · 4000 K" : "Off"
                            onClicked: if (available) center.nightRequested()
                        }
                        QuickTile {
                            objectName: "vpn"; theme: center; symbol: "vpn"; text: center.vpnProviderName; Layout.fillWidth: true
                            available: center.snapshot.vpnReady === true; selected: center.snapshot.vpnConnected === true
                            subtitle: center.vpnBusy ? ({disconnect: "Disconnecting…", "select-provider": "Switching provider…", "set-location": "Updating exit node…"}[center.vpnOperation] || "Connecting…")
                                : selected ? center.snapshot.vpnServer || center.vpnProviderName : available ? "Off · " + center.vpnProviderName
                                : ({signin: "Sign in · " + center.vpnProviderName, install: "Install " + center.vpnProviderName,
                                    network: "Setup " + center.vpnProviderName, service: "Start " + center.vpnProviderName,
                                    approval: "Device approval required", connecting: "Connecting…", unknown: "Status unavailable"}[center.snapshot.vpnStatus] || "Checking " + center.vpnProviderName + "…")
                            hasDetails: true; enabled: !center.busy && !center.vpnBusy
                            onClicked: { if (available) center.vpnRequested(selected ? "disconnect" : "connect", selected ? null : center.snapshot.vpnLocationKind === "exit-node" ? center.snapshot.vpnLocation || "" : ""); else center.openVpn(); }
                            onDetailsRequested: center.openVpn()
                        }
                        QuickTile {
                            objectName: "color"; theme: center; symbol: "color"; text: "Color picker"; Layout.fillWidth: true
                            onClicked: center.launchRequested("color")
                        }
                    }
                    Pane {
                        Layout.fillWidth: true
                        padding: 9
                        background: Rectangle {
                            radius: 14
                            color: center.insetColor
                            border.width: 1
                            border.color: center.lineColor
                        }
                        contentItem: ColumnLayout {
                            spacing: 7
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                IconButton {
                                    objectName: "audio-mute"
                                    symbol: center.output?.muted ? "muted" : "volume"
                                    selected: center.output?.muted === true
                                    enabled: !!center.output && !center.busy
                                    Accessible.name: center.output?.muted ? "Unmute audio" : "Mute audio"
                                    onClicked: center.controlRequested("mute", !center.output.muted)
                                }
                                Slider {
                                    id: volume
                                    objectName: "volume"
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 32
                                    from: 0
                                    to: 100
                                    stepSize: 1
                                    enabled: !!center.output && !center.busy
                                    value: center.output?.volume || 0
                                    opacity: enabled ? 1 : 0.55
                                    Accessible.name: "Volume"
                                    background: Rectangle {
                                        x: volume.leftPadding
                                        y: volume.topPadding + (volume.availableHeight - height) / 2
                                        width: volume.availableWidth
                                        height: 7
                                        radius: height / 2
                                        color: Qt.tint(center.raised, center.lineColor)
                                        Rectangle {
                                            width: volume.visualPosition * parent.width
                                            height: parent.height
                                            radius: parent.radius
                                            color: center.accent
                                        }
                                    }
                                    handle: Rectangle {
                                        x: volume.leftPadding + volume.visualPosition * (volume.availableWidth - width)
                                        y: volume.topPadding + (volume.availableHeight - height) / 2
                                        width: 16
                                        height: 16
                                        radius: width / 2
                                        color: center.accent
                                        border.width: volume.visualFocus ? 2 : 1
                                        border.color: volume.visualFocus ? center.textColor : center.accentText
                                    }
                                    // Commit once on release; keyboard changes are immediate.
                                    onMoved: if (!pressed) center.controlRequested("volume", value)
                                    onPressedChanged: if (!pressed) center.controlRequested("volume", value)
                                }
                                Text {
                                    Layout.preferredWidth: 38
                                    text: center.output ? Math.round(volume.value) + "%" : "—"
                                    font.family: center.uiFont
                                    font.pixelSize: 12
                                    color: center.muted
                                    horizontalAlignment: Text.AlignRight
                                }
                            }
                            AudioDevicePicker {
                                objectName: "audio-output"
                                model: center.snapshot.outputs || []; currentIndex: (center.snapshot.outputs || []).findIndex(item => item.id === center.snapshot.output)
                                displayText: center.output?.name || "No audio output"; enabled: !!center.output && !center.busy
                                Accessible.name: "Audio output"
                                onActivated: center.controlRequested("output", currentValue)
                            }
                            AudioDevicePicker {
                                objectName: "audio-input"
                                visible: center.audioDetails
                                model: center.snapshot.inputs || []; currentIndex: (center.snapshot.inputs || []).findIndex(item => item.id === center.snapshot.input)
                                displayText: center.input?.name || "No microphone input"; enabled: !!center.input && !center.busy
                                Accessible.name: "Microphone input"
                                onActivated: center.controlRequested("input", currentValue)
                            }
                            SettingsButton {
                                theme: center
                                text: "Audio mixer"
                                visible: center.audioDetails
                                onClicked: center.launchRequested("audio")
                            }
                        }
                    }
                    Text {
                        text: center.error || (center.busy ? "Applying…" : ""); visible: text !== ""; textFormat: Text.PlainText
                        font.family: center.uiFont; font.pixelSize: 12; color: center.error ? center.accent : center.muted
                        wrapMode: Text.Wrap; Layout.fillWidth: true
                    }
                }
            }
        }
        ColumnLayout {
            id: notificationHeader
            Layout.fillWidth: true
            spacing: 9
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: center.lineColor }
            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Text {
                    Layout.fillWidth: true
                    text: "Notifications" + (center.notifications.length ? " · " + center.notifications.length : "")
                    font.family: center.uiFont
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                    color: center.textColor
                    elide: Text.ElideRight
                }
                SettingsButton {
                    objectName: "dnd"
                    theme: center
                    text: center.width < 380 ? "DND" : "Do not disturb"
                    primary: center.dnd
                    implicitHeight: 32
                    padding: 7
                    Accessible.name: "Do not disturb"
                    Accessible.checkable: true
                    Accessible.checked: center.dnd
                    onClicked: center.dndRequested()
                }
                SettingsButton {
                    objectName: "clear"
                    theme: center
                    text: "Clear"
                    implicitHeight: 32
                    padding: 7
                    enabled: center.notifications.length > 0
                    Accessible.name: "Clear notifications"
                    onClicked: center.clearRequested()
                }
            }
        }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 52
            Pane {
                visible: center.notifications.length === 0
                anchors { left: parent.left; right: parent.right; top: parent.top }
                padding: 10
                background: Rectangle { radius: 13; color: center.insetColor; border.width: 1; border.color: center.lineColor }
                contentItem: RowLayout {
                    spacing: 8
                    SessionIcon { name: "bell"; color: center.muted; implicitWidth: 20; implicitHeight: 20 }
                    Text {
                        Layout.fillWidth: true
                        text: "No notifications"
                        font.family: center.uiFont
                        font.pixelSize: 13
                        color: center.muted
                        elide: Text.ElideRight
                    }
                }
            }
            ListView {
                id: notificationList
                objectName: "notifications"; anchors.fill: parent; clip: true; spacing: 8
                model: center.notifications
                ScrollBar.vertical: PanelScrollBar {}
                delegate: NotificationCard {
                    required property var modelData
                    width: notificationList.width; theme: center; notification: modelData
                    onDefaultActionInvoked: center.closed()
                }
            }
        }
    }
}
