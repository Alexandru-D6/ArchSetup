//@ pragma UseQApplication
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import Quickshell.Services.UPower
import Quickshell.Services.Pipewire
import qs
import "shared"

ShellRoot {
    id: root
    property string page: ""
    onPageChanged: { if (page !== "") { controlCenterOpen = false; timeCenterOpen = false; } focusTimer.restart(); }
    Timer {
        id: focusTimer
        interval: 50
        onTriggered: {
            if (root.controlCenterOpen) controlCenter.forceActiveFocus();
            else if (root.timeCenterOpen) timeCenter.forceActiveFocus();
            else if (root.page === "overview") windowOverview.forceActiveFocus();
            else if (root.page === "session") sessionMenu.forceActiveFocus();
            else if (root.page === "search") searchPalette.focusSearch();
            else if (root.page === "emoji") emojiPicker.focusSearch();
            else if (root.page !== "") panelContent.forceActiveFocus();
            else if (root.configurationOpen) root.focusConfiguration();
        }
    }
    property bool controlCenterOpen: false
    property string controlCenterScreen: ""
    function toggleControlCenter(screenName) {
        const sameScreen = controlCenterScreen === screenName;
        controlCenterScreen = screenName;
        controlCenterOpen = !controlCenterOpen || !sameScreen;
        timeCenterOpen = false;
        page = "";
    }
    property bool timeCenterOpen: false
    property string timeCenterScreen: ""
    property bool zonesLoaded: false
    property string zoneError: ""
    property bool tasksLoaded: false
    property string taskError: ""
    property bool inhibitIdle: false
    property bool barVisible: true
    readonly property bool barBottom: preferences.taskbarPosition === "bottom"
    property bool desktopClockVisible: true
    property bool keyboardVisible: false
    property bool keyboardShift: false
    property bool keyboardControl: false
    property bool configurationOpen: false
    property string configurationScreenName: ""
    property var preferences: ({})
    property var userState: ({})
    property bool light: typeof userState.light === "boolean" ? userState.light : palette.light !== false
    property var palette: ({})
    property string uiFont: preferences.font || "DejaVu Sans"
    property color surface: palette.surface || (light ? "#fff8f9" : "#21161c")
    property color raised: palette.raised || (light ? "#ffe7eb" : "#35242c")
    property color ink: palette.ink || (light ? "#3d2c32" : "#f9e2e8")
    property color muted: palette.muted || (light ? "#6f535e" : "#d7b9c4")
    property color accent: palette.accent || (light ? "#bd0056" : "#ffb1c8")
    readonly property color accentText: root.palette.onAccent || (root.light ? "#ffffff" : "#56122e")
    Component.onCompleted: {
        // Load the initial theme before Quickshell creates the bar's windows.
        try { userState = JSON.parse(stateFile.text()); } catch (e) { console.warn(e); }
        try { palette = JSON.parse(paletteFile.text()); } catch (e) { console.warn(e); }
    }
    property string wallpaper: profile + "/theme/wallpaper.png"
    property int wallpaperRevision: 0
    property int clockRevision: 0
    property string profile: Quickshell.shellDir + "/.."
    property var status: ({volume: "—", network: "—", brightness: false})
    function action(name) { Quickshell.execDetached([profile + "/bin/desktop-action", name]); }
    function refreshClock() { if (palette.primaryContainer && !clockProcess.running) clockProcess.running = true; }
    function toggle(name) {
        if (name === "emoji") {
            if (page === name) {
                page = "";
            } else {
                emojiPicker.reset();
                emojiCatalog.path = Quickshell.shellDir + "/emoji-test.txt";
                page = name;
            }
            return;
        }
        if (name === "launcher" || name === "help") {
            const scope = name === "help" ? "Actions" : "All";
            if (page === "search" && (name === "launcher" || searchPalette.scope === scope)) {
                page = "";
            } else {
                searchPalette.open(scope);
                page = "search";
            }
            return;
        }
        if (name === "settings" || name === "notifications") {
            toggleControlCenter(Hyprland.focusedMonitor?.name || Quickshell.screens[0]?.name || "");
            return;
        }
        if (name === "configuration") { openConfiguration(); return; }
        if (name === "theme-select") { openConfiguration("general.colorTheme"); return; }
        if (name === "session") sessionMenu.select("lock");
        if (name === "overview" && page !== name) windowOverview.open(Hyprland.activeToplevel);
        if (name === "session" || name === "overview" || name === "media")
            page = page === name ? "" : name;
    }
    function openConfiguration(settingId = "") {
        controlCenterOpen = false;
        timeCenterOpen = false;
        if (!configurationOpen) {
            configurationScreenName = Hyprland.focusedMonitor?.name || Quickshell.screens[0]?.name || "";
            configurationOpen = true;
            settingsSource.refresh();
            configurationWindow.focusSearch();
        }
        page = "";
        if (settingId) Qt.callLater(() => {
            configurationWindow.query = "";
            configurationWindow.revealSetting(settingId);
        });
        focusTimer.restart();
    }
    function focusConfiguration() {
        if (settingsStore.busy && !settingsStore.screenTest) return;
        configurationWindow.focusForm();
        configurationFocus.active = true;
    }
    function shutdown() {
        sessionMenu.select("poweroff");
        page = "session";
        sessionMenu.forceActiveFocus();
    }
    function closeActiveSurface() {
        const monitor = Hyprland.focusedMonitor?.name || "";
        if (page !== "") { page = ""; return true; }
        if (controlCenterOpen && (!monitor || controlPanel.screen?.name === monitor)) {
            controlCenterOpen = false;
            return true;
        }
        if (timeCenterOpen && (!monitor || timePanel.screen?.name === monitor)) {
            timeCenter.closed();
            return true;
        }
        if (configurationOpen && (!monitor || configurationPanel.screen?.name === monitor)) {
            configurationWindow.requestClose();
            return true;
        }
        return false;
    }
    function workspace(number) { Hyprland.dispatch("hl.dsp.focus({workspace=" + number + "})"); }
    function control(name) {
        if (name === "dnd") notificationSource.dnd = !notificationSource.dnd;
        else if (name === "bar") barVisible = !barVisible;
        else if (name === "widgets") desktopClockVisible = !desktopClockVisible;
        else if (name === "keyboard") keyboardVisible = !keyboardVisible;
        else if (name === "keep-awake") inhibitIdle = !inhibitIdle;
    }
    function typeKey(key) {
        if (key === "Shift") { keyboardShift = !keyboardShift; return; }
        if (key === "Ctrl") { keyboardControl = !keyboardControl; return; }
        const mods = [keyboardShift ? "SHIFT" : "", keyboardControl ? "CTRL" : ""].filter(Boolean).join(" + ");
        Hyprland.dispatch("hl.dsp.send_shortcut({mods=" + JSON.stringify(mods) + ",key=" + JSON.stringify(key) + "})");
        keyboardShift = false;
    }
    ShortcutSource {
        id: shortcutSource
        path: root.profile + "/shortcuts.json"
    }
    SettingsSource {
        id: settingsSource
        profile: root.profile
        onPreferencesChanged: {
            const timezoneChanged = root.preferences.timezone !== preferences.timezone;
            root.preferences = preferences;
            if (timezoneChanged) root.refreshClock();
        }
        onSnapshotChanged: settingsStore.receive(snapshot)
        onErrorChanged: settingsStore.sourceError = error
        onErrorCodeChanged: settingsStore.recoveryNeeded = errorCode === "recovery"
    }
    SettingsStore {
        id: settingsStore
        onApplyRequested: request => { configurationFocus.active = false; settingsWriter.send(request); }
        onScreenDecisionRequested: (token, keep) => screenDecision.send({operation: "screen-decision", token: token, keep: keep})
        onScreenTestChanged: {
            const token = screenTest ? screenTest.token : "";
            if (token && token !== root.screenConfirmationToken) configurationFocus.active = true;
            root.screenConfirmationToken = token;
        }
        onPreviewRequested: zone => {
            root.previewZone = zone;
            if (!previewReader.busy) previewReader.send({operation: "preview", timezone: zone});
        }
    }
    property string previewZone: ""
    property string screenConfirmationToken: ""
    SettingsBackend {
        id: catalogReader
        profile: root.profile
        Component.onCompleted: send({operation: "catalog"})
        onFinished: response => {
            if (response.ok) { settingsStore.catalog = response.catalog; settingsStore.catalogError = ""; }
            else settingsStore.catalogError = response.message || "Unable to load the installed settings catalog.";
        }
    }
    SettingsBackend {
        id: previewReader
        profile: root.profile
        onFinished: response => {
            if (request.timezone !== root.previewZone) { Qt.callLater(() => send({operation: "preview", timezone: root.previewZone})); return; }
            if (response.ok) { settingsStore.clockPreview = response.clock; settingsStore.previewError = ""; }
            else settingsStore.previewError = response.message || "Unable to preview this timezone.";
        }
    }
    SettingsBackend {
        id: settingsWriter
        profile: root.profile
        onFinished: response => { settingsStore.finish(response, request.operation); settingsSource.refresh(); focusTimer.restart(); }
    }
    SettingsBackend {
        id: screenStatus
        profile: root.profile
        onFinished: response => { if (response.ok) settingsStore.screenTest = response.screenTest; }
    }
    SettingsBackend {
        id: screenDecision
        profile: root.profile
        onFinished: response => {
            if (!response.ok) settingsStore.error = response.message;
            if (!screenStatus.busy) screenStatus.send({operation: "screen-status"});
        }
    }
    Timer {
        interval: 500
        running: settingsStore.busy || settingsStore.screenTest !== null
        repeat: true
        onTriggered: if (!screenStatus.busy) screenStatus.send({operation: "screen-status"})
    }
    FileView {
        id: stateFile
        path: root.profile + "/state.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { root.userState = JSON.parse(text()); root.wallpaperRevision++; } catch (e) { console.warn(e); } }
    }
    FileView {
        id: paletteFile
        path: root.profile + "/theme/palette.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.palette = JSON.parse(text()); if (!clockProcess.running) clockProcess.running = true; }
            catch (e) { console.warn(e); }
        }
    }
    FileView {
        id: themeCatalog
        property var choices: []
        path: root.profile + "/themes.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const themes = JSON.parse(text());
                choices = Object.keys(themes).map(id => ({id: id, name: themes[id].name}));
            } catch (error) {
                choices = [];
                console.warn(error);
            }
        }
        onLoadFailed: choices = []
    }
    Process {
        id: themeWriter
        property string error: ""
        // qmllint disable signal-handler-parameters
        onExited: exitCode => {
            if (exitCode === 0) paletteFile.reload();
            else error = "Could not change the color theme.";
        }
        // qmllint enable signal-handler-parameters
    }
    Process {
        id: clockProcess
        command: [root.profile + "/bin/lock-visuals", "clock"]
        stdout: StdioCollector { onStreamFinished: root.clockRevision++ }
    }
    Timer { interval: 60000; running: true; repeat: true; onTriggered: if (!clockProcess.running) clockProcess.running = true }
    ClockSource { id: desktopTime; path: root.profile + "/theme/clock.json" }
    Process {
        id: statusProcess
        command: [root.profile + "/bin/desktop-action", "status"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.status = JSON.parse(text); } catch (e) { console.warn(e); } }
        }
    }
    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: statusProcess.running = true }
    SystemClock { id: clock; precision: SystemClock.Minutes; onDateChanged: Qt.callLater(root.refreshClock) }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activelayout") settingsStore.runtime = Object.assign({}, settingsStore.runtime, {activeLayout: event.data.slice(event.data.indexOf(",") + 1)});
            if (event.name === "activespecial") Hyprland.refreshMonitors();
        }
    }
    IpcHandler {
        target: "desktop"
        function toggle(name: string): void { root.toggle(name); }
        function control(name: string): void { root.control(name); }
        function key(key: string): void { root.typeKey(key); }
        function awake(active: bool): void { root.inhibitIdle = active; }
        function unlocked(): void { batteryMonitor.remind(); }
        function volumeChanged(percentage: int, muted: bool): void { notificationSource.notifyVolume(percentage, muted); }
        function changeVolume(amount: int): bool { return volumeSource.change(amount); }
        function shutdown(): void { root.shutdown(); }
        function closeActive(): bool { return root.closeActiveSurface(); }
        function status(): string {
            return JSON.stringify({page: root.page, windows: ToplevelManager.toplevels.values.length,
                searchScope: searchPalette.scope, searchFocus: searchPalette.activeFocus,
                configurationOpen: root.configurationOpen, configurationScreen: root.configurationScreenName,
                configurationDirty: settingsStore.dirty, configurationBusy: settingsStore.busy,
                configurationCanApply: settingsStore.canApply, configurationConflict: settingsStore.conflict,
                configurationFieldErrors: settingsStore.fieldErrors, configurationRecoveryNeeded: settingsStore.recoveryNeeded,
                configurationError: settingsStore.error || settingsStore.sourceError,
                configurationQuery: configurationWindow.query, configurationFocus: configurationWindow.activeFocus,
                configurationConfirmingClose: configurationWindow.confirmingClose,
                hyprlandWindows: Hyprland.toplevels.values.length, screens: Quickshell.screens.length,
                overviewFocus: windowOverview.activeFocus, selectedWindow: windowOverview.currentIndex,
                selectedSessionAction: sessionMenu.selectedAction,
                controlCenterOpen: root.controlCenterOpen, controlCenterScreen: root.controlCenterScreen,
                notificationCount: notificationSource.notifications.length, dnd: notificationSource.dnd,
                notificationSummary: notificationSource.toast?.summary || "",
                audio: {ready: volumeSource.audio !== null, level: volumeSource.audio?.volume || 0,
                    muted: volumeSource.audio?.muted || false},
                battery: {ready: batteryMonitor.ready, present: batteryMonitor.present, onBattery: batteryMonitor.onBattery,
                    charging: UPower.displayDevice.state === UPowerDeviceState.Charging, powerConnected: !UPower.onBattery,
                    percentage: batteryMonitor.percentage, settings: batteryMonitor.settings,
                    validSample: batteryMonitor.validSample, validSettings: batteryMonitor.validSettings,
                    stage: batteryMonitor.alertedStage, suspendPending: batteryMonitor.suspendPending,
                    suspendIssued: batteryMonitor.suspendIssued, notice: notificationSource.batteryNotice?.summary || "",
                    popupVisible: notificationPopup.visible, popupWidth: notificationPopup.width, popupHeight: notificationPopup.height},
                barVisible: root.barVisible, barBottom: root.barBottom,
                widgetsVisible: root.desktopClockVisible, keyboardVisible: root.keyboardVisible,
                idleInhibited: root.inhibitIdle});
        }
    }

    component Chip: Button {
        id: chip
        property bool selected: false
        padding: 0
        implicitHeight: 32
        implicitWidth: Math.max(34, contentItem.implicitWidth + 22)
        hoverEnabled: true
        background: Rectangle {
            radius: 9
            color: chip.selected ? Qt.alpha(root.accent, 0.25)
                : Qt.alpha(root.raised, chip.hovered || chip.down ? 0.8 : 0.55)
            border.width: chip.visualFocus ? 2 : 1
            border.color: chip.selected || chip.visualFocus ? root.accent : Qt.alpha(root.ink, 0.17)
        }
        contentItem: Text {
            text: chip.text; color: root.ink
            font.family: root.uiFont; font.pixelSize: 13
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
    }

    Variants {
        model: Quickshell.screens
        delegate: PanelWindow {
            id: desktopBackground
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Background
            IdleInhibitor { window: desktopBackground; enabled: root.inhibitIdle }
            color: root.surface
            Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; source: "file://" + root.wallpaper + "?v=" + root.wallpaperRevision; cache: false }
            PlacedClock {
                id: desktopClock
                objectName: "desktop-clock-group"
                visible: root.desktopClockVisible
                position: root.preferences.clockPlacement?.desktop || null
                safeTop: root.barVisible && !root.barBottom ? 56 : 16
                safeBottom: root.barVisible && root.barBottom ? 56 : 16
                readonly property real dialSize: Math.max(1, Math.min(230, desktopBackground.width - 32, desktopBackground.height - safeTop - safeBottom - dateBadge.height - 10))
                width: dialSize
                height: dialSize + 10 + dateBadge.height
                defaultY: desktopBackground.height - 70 - dialSize
                Image {
                    width: desktopClock.dialSize; height: width
                    source: root.clockRevision > 0 ? "file://" + root.profile + "/theme/clock.png?v=" + root.clockRevision : ""
                    cache: false
                    asynchronous: true
                    retainWhileLoading: true
                }
                Rectangle {
                    id: dateBadge
                    y: desktopClock.dialSize + 10
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(parent.width, dateCaption.implicitWidth + 24)
                    height: visible ? dateCaption.implicitHeight + 10 : 0
                    visible: dateCaption.text.length > 0
                    radius: 9
                    color: Qt.tint(root.surface, Qt.alpha(root.raised, 0.62))
                    border.width: 1
                    border.color: Qt.alpha(root.ink, 0.17)
                    Text {
                        id: dateCaption
                        objectName: "desktop-clock-date"
                        anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                        text: desktopTime.snapshot.date || ""
                        color: root.ink
                        font.family: root.uiFont
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }
    }
    Variants {
        model: Quickshell.screens
        delegate: PanelWindow {
            id: panel
            required property var modelData
            screen: modelData
            visible: root.barVisible
            anchors { top: !root.barBottom; bottom: root.barBottom; left: true; right: true }
            implicitHeight: taskbar.implicitHeight
            color: "transparent"
            WlrLayershell.namespace: "archsetup-panel"
            Connections {
                target: root
                function onBarBottomChanged() { taskbar.tooltipTarget = null; }
            }

            Taskbar {
                id: taskbar
                anchors.fill: parent
                readonly property var monitor: Hyprland.monitorFor(panel.screen)
                theme: root
                reducedMotion: root.preferences.reducedMotion === true
                workspaces: Hyprland.workspaces.values
                activeWorkspace: monitor?.activeWorkspace?.id || 1
                scratchActive: monitor?.lastIpcObject.specialWorkspace?.name === "special:scratch"
                time: desktopTime.snapshot.time || Qt.formatDateTime(clock.date, "HH:mm")
                shortDate: desktopTime.snapshot.shortDate || Qt.formatDateTime(clock.date, "d MMM")
                date: desktopTime.snapshot.date || Qt.formatDateTime(clock.date, "dddd, d MMMM")
                timeOpen: root.timeCenterOpen && root.timeCenterScreen === panel.screen.name
                controlsOpen: root.controlCenterOpen && root.controlCenterScreen === panel.screen.name
                notificationCount: notificationSource.notifications.length
                trayItems: panel.screen === Quickshell.screens[0] ? SystemTray.items : null

                batteryContent: BatteryIndicator {
                    id: barBattery
                    objectName: "desktop-battery"
                    readonly property string tooltipLabel: Accessible.name
                    barStyle: true
                    compact: taskbar.width < 700
                    showIcon: !taskbar.compact
                    present: UPower.displayDevice.ready && UPower.displayDevice.isPresent && UPower.displayDevice.isLaptopBattery
                    charging: UPower.displayDevice.state === UPowerDeviceState.Charging
                    pluggedIn: !UPower.onBattery
                    fullyCharged: UPower.displayDevice.state === UPowerDeviceState.FullyCharged
                    percentage: UPower.displayDevice.percentage * 100
                    uiFont: root.uiFont
                    surface: taskbar.groupColor
                    textColor: root.ink
                    accent: root.accent
                    accentText: root.accentText
                    HoverHandler { onHoveredChanged: taskbar.updateTooltip(barBattery, hovered) }
                }

                onWorkspaceRequested: workspace => root.workspace(workspace)
                onScratchRequested: Hyprland.dispatch("hl.dsp.workspace.toggle_special(\"scratch\")")
                onOverviewRequested: root.toggle("overview")
                onTimeRequested: {
                    root.controlCenterOpen = false;
                    root.timeCenterScreen = panel.screen.name;
                    root.timeCenterOpen = !root.timeCenterOpen;
                    if (root.timeCenterOpen) timeCenter.forceActiveFocus();
                }
                onControlsRequested: root.toggleControlCenter(panel.screen.name)
                onTrayMenuRequested: (item, position) => item.display(panel, position.x, position.y)
            }

            PopupWindow {
                id: tooltipPopup
                readonly property bool multiline: taskbar.tooltipText.includes("\n")
                color: "transparent"
                anchor.window: panel
                anchor.rect.x: {
                    const target = taskbar.tooltipTarget;
                    return target ? Math.round(target.mapToItem(taskbar, target.width / 2, 0).x) : 0;
                }
                anchor.rect.y: root.barBottom ? -4 : panel.height + 3
                anchor.rect.width: 1
                anchor.rect.height: 1
                anchor.edges: root.barBottom ? Edges.Top : Edges.Bottom
                anchor.gravity: root.barBottom ? Edges.Top : Edges.Bottom
                anchor.adjustment: PopupAdjustment.SlideX
                visible: panel.visible && taskbar.tooltipText !== "" && root.page === ""
                    && !root.controlCenterOpen && !root.timeCenterOpen && !root.configurationOpen
                implicitWidth: Math.max(1, Math.min(panel.width - 12, multiline ? 480 : panel.width,
                    Math.ceil(tooltipText.implicitWidth) + 22))
                implicitHeight: multiline ? Math.ceil(tooltipText.implicitHeight) + 12 : 28
                Rectangle {
                    anchors.fill: parent
                    radius: 8
                    color: taskbar.groupColor
                    border.width: 1
                    border.color: taskbar.lineColor
                    Text {
                        id: tooltipText
                        anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
                        text: taskbar.tooltipText
                        textFormat: Text.PlainText
                        verticalAlignment: Text.AlignVCenter
                        wrapMode: tooltipPopup.multiline ? Text.Wrap : Text.NoWrap
                        elide: tooltipPopup.multiline ? Text.ElideNone : Text.ElideRight
                        color: root.ink
                        font.family: root.uiFont
                        font.pixelSize: 12
                    }
                }
            }
        }
    }

    PwObjectTracker { objects: [Pipewire.defaultAudioSink] }
    VolumeSource {
        id: volumeSource
        audio: Pipewire.defaultAudioSink?.ready ? Pipewire.defaultAudioSink.audio : null
        onVolumeChanged: (percentage, muted) => notificationSource.notifyVolume(percentage, muted)
    }
    ControlSource { id: controls; profile: root.profile; active: root.controlCenterOpen }
    VpnSource { id: vpn; profile: root.profile; active: root.controlCenterOpen }
    BluetoothSource {
        id: bluetooth; profile: root.profile
        readonly property bool inConfiguration: root.configurationOpen && configurationWindow.deviceSection === "bluetooth"
        active: root.controlCenterOpen || inConfiguration
        discovery: (root.controlCenterOpen && controlCenter.bluetoothDetails) || inConfiguration
    }
    DeviceSettingsSource {
        id: printerSettings
        command: [root.profile + "/bin/desktop-printers"]
        active: root.configurationOpen && configurationWindow.deviceSection === "printers"
    }
    DeviceSettingsSource {
        id: audioSettings
        command: [root.profile + "/bin/desktop-controls", "--audio"]
        active: root.configurationOpen && configurationWindow.deviceSection === "audio"
    }
    NotificationSource { id: notificationSource; profile: root.profile; active: false; panelOpen: root.controlCenterOpen }
    BatteryMonitor {
        id: batteryMonitor
        ready: UPower.displayDevice.ready && UPower.displayDevice.state !== UPowerDeviceState.Unknown && settingsSource.snapshot !== null
        present: UPower.displayDevice.isPresent && UPower.displayDevice.isLaptopBattery
        onBattery: UPower.onBattery && UPower.displayDevice.state !== UPowerDeviceState.Charging
        percentage: UPower.displayDevice.percentage * 100
        settings: root.preferences.notifications || ({lowBatteryPercentage: 20, criticalBatteryPercentage: 10, suspendPercentage: 3})
        onAlertRequested: (level, percentage) => {
            console.info("Battery warning:", level, percentage);
            notificationSource.notifyBattery(level, percentage, batteryMonitor.settings.suspendPercentage);
        }
        onCleared: notificationSource.clearBattery()
        onSuspendRequested: if (!batterySuspend.running) batterySuspend.running = true
    }
    Process {
        id: batterySuspend
        command: [root.profile + "/bin/desktop-action", "suspend"]
        onExited: (exitCode, exitStatus) => { if (exitCode !== 0 || exitStatus !== 0) batteryMonitor.suspendFailed(); }
    }
    Process {
        command: [root.profile + "/bin/desktop-action", "retire-notifications"]
        running: true
        onExited: notificationSource.active = true
    }
    PanelWindow {
        id: controlPanel
        visible: root.controlCenterOpen
        screen: Quickshell.screens.find(s => s.name === root.controlCenterScreen) || Quickshell.screens[0]
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "archsetup-control-center"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        color: "transparent"
        onVisibleChanged: if (visible) Qt.callLater(() => controlCenter.forceActiveFocus())
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: root.controlCenterOpen = false }
        Rectangle {
            anchors { right: parent.right; top: parent.top; bottom: parent.bottom; rightMargin: 12; topMargin: root.barVisible && !root.barBottom ? 52 : 12; bottomMargin: root.barVisible && root.barBottom ? 52 : 12 }
            width: Math.max(0, Math.min(controlCenter.implicitWidth, parent.width - 24))
            color: "transparent"
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
            ControlCenter {
                id: controlCenter
                anchors.fill: parent
                surface: root.surface; raised: root.raised; textColor: root.ink; muted: root.muted
                accent: root.accent; accentText: root.accentText; uiFont: root.uiFont
                reducedMotion: root.preferences.reducedMotion === true
                snapshot: Object.assign({}, controls.snapshot, bluetooth.snapshot, vpn.snapshot); busy: controls.busy; error: controls.error || bluetooth.error || vpn.error; nightEnabled: controls.nightEnabled
                busyAction: controls.busyAction
                bluetoothReady: bluetooth.ready; bluetoothBusy: bluetooth.busy; bluetoothError: bluetooth.error
                bluetoothOperation: bluetooth.operation; bluetoothPrompt: bluetooth.prompt
                vpnBusy: vpn.busy; vpnOperation: vpn.operation; vpnError: vpn.error
                notifications: notificationSource.notifications; dnd: notificationSource.dnd
                onClosed: root.controlCenterOpen = false
                onSettingsRequested: root.openConfiguration()
                onPowerRequested: root.toggle("session")
                onControlRequested: (action, value) => { if (action === "bluetooth") bluetooth.change("power", value); else controls.change(action, value); }
                onBluetoothRequested: (action, value) => bluetooth.change(action, value)
                onVpnRequested: (action, value) => vpn.change(action, value)
                onVpnRefreshRequested: vpn.refresh()
                onWifiDeviceRequested: device => controls.selectWifi(device)
                onNightRequested: controls.toggleNight()
                onDndRequested: notificationSource.dnd = !notificationSource.dnd
                onClearRequested: notificationSource.clear()
                onLaunchRequested: action => { root.controlCenterOpen = false; Qt.callLater(() => root.action(action)); }
            }
        }
    }
    NotificationPopup {
        id: notificationPopup
        visible: notificationSource.toast !== null
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) || Quickshell.screens[0]
        theme: controlCenter
        light: root.light
        notification: notificationSource.toast
        position: root.preferences.notifications?.position || "top-right"
        barVisible: root.barVisible
        bottomBar: root.barBottom
    }

    FileView {
        id: taskFile
        path: root.profile + "/tasks.json"
        printErrors: false
        onLoaded: {
            try {
                const saved = JSON.parse(text());
                if (!Array.isArray(saved) || !saved.every(task => typeof task.text === "string" && typeof task.day === "string" && typeof task.done === "boolean")) throw new Error("Invalid task data");
                timeCenter.tasks = saved;
                root.tasksLoaded = true;
            } catch (error) { root.taskError = "Could not load saved tasks. Original file preserved."; }
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) root.tasksLoaded = true;
            else root.taskError = "Could not read saved tasks.";
        }
        onSaveFailed: root.taskError = "Could not save tasks."
    }
    WorldClockSource {
        id: worldClockSource
        active: timePanel.visible && timeCenter.currentPage === 2
    }
    FileView {
        id: zoneFile
        path: root.profile + "/world-clocks.json"
        printErrors: false
        onLoaded: {
            try {
                const saved = JSON.parse(text());
                if (!Array.isArray(saved) || !saved.every(zone => typeof zone === "string")) throw new Error("Invalid timezone data");
                timeCenter.zones = saved;
                root.zonesLoaded = true;
            } catch (error) { root.zoneError = "Could not load saved clocks. Original file preserved."; }
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) root.zonesLoaded = true;
            else root.zoneError = "Could not read saved clocks.";
        }
        onSaveFailed: root.zoneError = "Could not save clocks."
    }
    PanelWindow {
        id: timePanel
        visible: root.timeCenterOpen && root.barVisible
        onVisibleChanged: if (visible) Qt.callLater(() => timeCenter.forceActiveFocus())
        screen: Quickshell.screens.find(s => s.name === root.timeCenterScreen) || Quickshell.screens[0]
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "archsetup-time-center"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        color: "transparent"
        TimePopupSurface {
            anchors.fill: parent
            bottomBar: root.barBottom
            onDismissed: timeCenter.closed()
            TimeCenter {
                id: timeCenter
                anchors.fill: parent
                surface: root.surface; raised: root.raised; textColor: root.ink
                accent: root.accent; accentText: root.accentText; uiFont: root.uiFont
                reducedMotion: root.preferences.reducedMotion === true
                timezoneTimes: worldClockSource.times
                timezoneError: worldClockSource.error
                zonesEditable: root.zonesLoaded
                onZonesEdited: if (root.zonesLoaded) zoneFile.setText(JSON.stringify(zones))
                tasksEditable: root.tasksLoaded
                onClosed: root.timeCenterOpen = false
                onTasksEdited: if (root.tasksLoaded) taskFile.setText(JSON.stringify(tasks))
                onTimerCompleted: Quickshell.execDetached(["notify-send", "Timer", "Time is up!"])
            }
            Text {
                visible: root.taskError !== "" || root.zoneError !== ""
                anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter; bottomMargin: 6 }
                text: root.taskError || root.zoneError; color: root.accent; font.pixelSize: 11
            }
        }
    }

    // Dismiss on other monitors too, without moving the card or keyboard focus.
    Variants {
        model: Quickshell.screens
        delegate: PanelWindow {
            required property var modelData
            screen: modelData
            visible: (timePanel.visible && screen !== timePanel.screen) || (controlPanel.visible && screen !== controlPanel.screen)
                || (palettePanel.visible && screen !== palettePanel.screen)
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "archsetup-time-dismiss"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            color: "transparent"
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: {
                    if (palettePanel.visible) root.page = "";
                    timeCenter.closed();
                    root.controlCenterOpen = false;
                }
            }
        }
    }

    PanelWindow {
        id: configurationPanel
        readonly property bool authorizingPrinter: ["discover", "add", "pause", "resume", "accept", "reject", "default", "remove"].includes(printerSettings.operation)
        visible: root.configurationOpen
        screen: Quickshell.screens.find(s => s.name === root.configurationScreenName) || Quickshell.screens[0]
        onScreenChanged: if (screen && root.configurationOpen) root.configurationScreenName = screen.name
        implicitWidth: Math.min(1360, (screen?.width || 1360) - ((screen?.width || 1360) < 600 ? 16 : 48))
        implicitHeight: Math.min(840, (screen?.height || 840) - ((screen?.height || 840) < 400 ? 16 : 80))
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "archsetup-configuration"
        WlrLayershell.layer: authorizingPrinter || (settingsStore.busy && !settingsStore.screenTest) ? WlrLayer.Bottom : WlrLayer.Top
        WlrLayershell.keyboardFocus: root.page === "" && !root.controlCenterOpen && !root.timeCenterOpen
            && !authorizingPrinter && (!settingsStore.busy || settingsStore.screenTest) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        color: "transparent"
        ConfigurationWindow {
            id: configurationWindow
            anchors.fill: parent
            inset: false
            store: settingsStore
            uiFont: root.uiFont
            surface: root.surface
            raised: root.raised
            textColor: root.ink
            muted: root.muted
            accent: root.accent
            accentText: root.accentText
            colorThemes: themeCatalog.choices
            colorTheme: root.palette.theme || root.userState.theme || root.preferences.defaultTheme || "rose"
            colorThemeBusy: themeWriter.running
            colorThemeError: colorThemes.length ? themeWriter.error : "Color themes are unavailable."
            deviceSources: ({printers: printerSettings, bluetooth: bluetooth, audio: audioSettings})
            onColorThemeRequested: themeId => {
                if (themeWriter.running) return;
                themeWriter.error = "";
                themeWriter.command = [root.profile + "/bin/desktop-action", "theme-select:" + themeId];
                themeWriter.running = true;
            }
            onClosed: root.configurationOpen = false
        }
    }
    HyprlandFocusGrab {
        id: configurationFocus
        windows: [configurationPanel]
        // Request focus on opening/re-entry, then release the grab so other
        // applications and authorization dialogs can receive focus normally.
        onActiveChanged: if (active) releaseConfigurationFocus.restart()
    }
    Timer { id: releaseConfigurationFocus; interval: 50; onTriggered: configurationFocus.active = false }

    PanelWindow {
        id: palettePanel
        visible: root.page === "search" || root.page === "emoji" || root.page === "overview"
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) || Quickshell.screens[0]
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "archsetup-search"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        color: "transparent"
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: root.page = "" }
        Item {
            id: paletteSurface
            anchors.fill: parent
            SearchSource {
                id: searchSource
                profile: root.profile
                windows: Hyprland.toplevels.values
                query: searchPalette.query.trim()
                searchFiles: searchPalette.visible && home !== "" && (searchPalette.scope === "All" || searchPalette.scope === "Files")
                calculate: searchPalette.visible && searchPalette.scope === "All"
            }
            SearchPalette {
                id: searchPalette
                visible: root.page === "search"
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(0, Math.min(660, paletteSurface.width - 24))
                height: implicitHeight
                y: Math.max(12, Math.min(paletteSurface.height * 0.22, paletteSurface.height - height - 12))
                home: searchSource.home
                appItems: searchSource.appItems
                windowItems: searchSource.windowItems
                filePaths: searchSource.paths
                calculation: searchSource.value
                fileError: searchSource.fileError
                searchingFiles: searchSource.searching
                iconSource: name => Quickshell.iconPath(name, true)
                bindings: shortcutSource.bindings
                loadError: shortcutSource.loadError
                keyboardOptions: root.preferences.keyboardOptions || ""
                uiFont: root.uiFont
                surface: root.surface
                raised: root.raised
                ink: root.ink
                accent: root.accent
                light: root.light
                onDismissed: root.page = ""
                onActionRequested: name => Qt.callLater(() => root.action(name))
                // gtk-launch handles terminal entries and D-Bus activation.
                onAppRequested: id => Quickshell.execDetached(["gtk-launch", "--", id])
                onFileRequested: path => Quickshell.execDetached(["xdg-open", path])
                onCopyRequested: value => Quickshell.execDetached(["wl-copy", "--", value])
            }
            FileView {
                id: emojiCatalog
                onLoaded: emojiPicker.loadCatalog(text())
                onLoadFailed: emojiPicker.loadError = "Emoji catalog is unavailable"
            }
            EmojiPicker {
                id: emojiPicker
                visible: root.page === "emoji"
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(0, Math.min(implicitWidth, paletteSurface.width - 24))
                height: Math.max(0, Math.min(implicitHeight, paletteSurface.height - 24))
                y: Math.max(12, Math.min(paletteSurface.height * 0.22, paletteSurface.height - height - 12))
                uiFont: root.uiFont
                surface: root.surface
                raised: root.raised
                ink: root.ink
                accent: root.accent
                light: root.light
                onDismissed: root.page = ""
                onCopyRequested: value => Quickshell.execDetached(["wl-copy", "--", value])
            }
            WindowOverview {
                id: windowOverview
                visible: root.page === "overview"
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(0, Math.min(implicitWidth, paletteSurface.width - 24))
                height: Math.max(0, Math.min(implicitHeight, paletteSurface.height - 24))
                y: Math.max(12, Math.min(paletteSurface.height * 0.22, paletteSurface.height - height - 12))
                workspaces: Hyprland.workspaces.values
                currentWorkspace: {
                    const monitor = Hyprland.monitorFor(palettePanel.screen);
                    const specialId = monitor?.lastIpcObject.specialWorkspace?.id;
                    return workspaces.find(workspace => workspace.id === specialId) || monitor?.activeWorkspace || null;
                }
                uiFont: root.uiFont
                surface: root.surface
                raised: root.raised
                ink: root.ink
                muted: root.muted
                accent: root.accent
                light: root.light
                reducedMotion: root.preferences.reducedMotion === true
                onDismissed: root.page = ""
                onWindowRequested: window => {
                    root.page = "";
                    if (window.wayland) window.wayland.activate();
                    else if (window.lastIpcObject.address)
                        Hyprland.dispatch("hl.dsp.focus({window=" + JSON.stringify("address:" + window.lastIpcObject.address) + "})");
                }
                onWindowCloseRequested: window => {
                    if (window.wayland) window.wayland.close();
                    else if (window.lastIpcObject.address)
                        Hyprland.dispatch("hl.dsp.window.close({window=" + JSON.stringify("address:" + window.lastIpcObject.address) + "})");
                }
                onWorkspaceRequested: workspace => {
                    root.page = "";
                    if (workspace === currentWorkspace) return;
                    const name = workspace.name;
                    if (isSpecial(workspace)) {
                        Hyprland.dispatch("hl.dsp.workspace.toggle_special(" + JSON.stringify(name.slice(8)) + ")");
                    } else if (workspace.id > 0) {
                        root.workspace(workspace.id);
                    } else {
                        Hyprland.dispatch("hl.dsp.focus({workspace=" + JSON.stringify("name:" + name) + "})");
                    }
                }
            }
        }
    }

    PanelWindow {
        id: overlay
        visible: root.page === "session" || root.page === "media"
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) || Quickshell.screens[0]
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "archsetup-overlay"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        color: "transparent"
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: root.page = "" }
        SessionMenu {
            id: sessionMenu
            anchors.fill: parent
            visible: root.page === "session"
            uiFont: root.uiFont
            textColor: root.ink
            light: root.light
            surface: root.surface
            raised: root.raised
            muted: root.muted
            accent: root.accent
            accentText: root.accentText
            reducedMotion: root.preferences.reducedMotion === true
            canFirmwareSetup: root.status.canFirmwareSetup === true
            onCancelled: root.page = ""
            onActivated: action => {
                root.page = "";
                if (action === "settings") root.openConfiguration();
                else root.action(action === "poweroff" ? "poweroff-confirmed" : action);
            }
        }
        FocusScope {
            id: panelContent
            visible: root.page === "media"
            width: Math.max(0, Math.min(parent.width - 24, 460))
            height: Math.max(0, Math.min(parent.height - 24, mediaContent.implicitHeight + 28))
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.max(12, Math.min(parent.height * 0.22, parent.height - height - 12))
            Keys.onEscapePressed: root.page = ""
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
            PaletteBackground {
                anchors.fill: parent
                surface: root.surface
                ink: root.ink
                accent: root.accent
                light: root.light
            }
            ColumnLayout {
                id: mediaContent
                anchors.fill: parent; anchors.margins: 14; spacing: 9
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "Media"; color: root.ink; font.family: root.uiFont; font.pixelSize: 19; font.weight: Font.DemiBold; Layout.fillWidth: true }
                    Chip { text: "Close"; onClicked: root.page = "" }
                }
                Text {
                    Layout.fillWidth: true
                    leftPadding: 8; rightPadding: 8; topPadding: 7; bottomPadding: 7
                    text: root.status.media || "Nothing playing"
                    textFormat: Text.PlainText
                    color: root.status.media ? root.ink : root.muted
                    font.family: root.uiFont
                    font.pixelSize: 14
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: [
                            {label: "Previous", action: "previous"},
                            {label: "Play / pause", action: "play-pause"},
                            {label: "Next", action: "next"},
                            {label: "Audio devices", action: "audio"}
                        ]
                        Chip {
                            required property var modelData
                            text: modelData.label
                            onClicked: {
                                if (modelData.action === "audio") root.action("audio");
                                else Quickshell.execDetached(["playerctl", modelData.action]);
                            }
                        }
                    }
                }
            }
        }
    }

    PanelWindow {
        visible: root.keyboardVisible
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) || Quickshell.screens[0]
        anchors { bottom: true; left: true; right: true }
        implicitHeight: 250
        color: "transparent"
        WlrLayershell.namespace: "archsetup-keyboard"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        PaletteBackground {
            id: keyboardCard
            readonly property bool compact: width < 470
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 8 }
            width: Math.max(0, Math.min(960, parent.width - 24))
            height: parent.height - 12
            radius: 20
            surface: root.surface
            ink: root.ink
            accent: root.accent
            light: root.light
            ColumnLayout {
                anchors.fill: parent; anchors.margins: keyboardCard.compact ? 8 : 12; spacing: 5
                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "Keyboard"; color: root.ink; font.family: root.uiFont; font.pixelSize: 17; font.weight: Font.DemiBold; Layout.fillWidth: true }
                    Chip { text: "Close"; onClicked: root.keyboardVisible = false }
                }
                Repeater {
                    model: [
                        ["Escape", "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "minus", "equal", "BackSpace"],
                        ["Tab", "q", "w", "e", "r", "t", "y", "u", "i", "o", "p", "bracketleft", "bracketright"],
                        ["a", "s", "d", "f", "g", "h", "j", "k", "l", "semicolon", "apostrophe", "Return"],
                        ["Shift", "z", "x", "c", "v", "b", "n", "m", "comma", "period", "slash", "Ctrl"],
                        ["Left", "Down", "space", "Up", "Right"]
                    ]
                    RowLayout {
                        required property var modelData
                        Layout.fillWidth: true; spacing: keyboardCard.compact ? 3 : 5
                        Repeater {
                            model: parent.modelData
                            Chip {
                                required property string modelData
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.preferredWidth: modelData === "space" ? 108 : 32
                                text: ({Escape: keyboardCard.compact ? "Esc" : "Escape", minus: "−", equal: "=", bracketleft: "[", bracketright: "]", semicolon: ";", apostrophe: "'", comma: ",", period: ".", slash: "/", space: "Space", Return: keyboardCard.compact ? "↵" : "Enter", BackSpace: "⌫", Left: "←", Down: "↓", Up: "↑", Right: "→"})[modelData]
                                    || (root.keyboardShift && modelData.length === 1 ? modelData.toUpperCase() : modelData)
                                Accessible.name: modelData
                                Accessible.selected: selected
                                selected: modelData === "Shift" && root.keyboardShift || modelData === "Ctrl" && root.keyboardControl
                                onClicked: root.typeKey(modelData)
                            }
                        }
                    }
                }
            }
        }
    }
}
