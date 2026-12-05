pragma ComponentBehavior: Bound
import QtQml

QtObject {
    id: registry
    property var categories: [
        {id: "general", title: "General", icon: "controls", page: Qt.resolvedUrl("GeneralSettings.qml")},
        {id: "screen", title: "Screen", icon: "display", page: Qt.resolvedUrl("ScreenSettings.qml")},
        {id: "notifications", title: "Notifications", icon: "bell", page: Qt.resolvedUrl("NotificationSettings.qml")}
    ]
    // Register settings only when their controls and backend are implemented.
    // Forms and search share the same IDs, labels, descriptions and aliases.
    property var settings: [
        {id: "notifications.position", category: "notifications", section: "Screen edge", label: "Notification position",
            description: "Choose the edge and corner for notification boxes on the focused screen.", keywords: "notification toast popup box border corner top bottom left right center"},
        {id: "notifications.lowBatteryPercentage", category: "notifications", section: "Battery", label: "Low battery warning (%)",
            description: "Warn at or below this percentage while running on battery.", keywords: "battery charge energy low warning threshold percentage"},
        {id: "notifications.criticalBatteryPercentage", category: "notifications", section: "Battery", label: "Critical battery warning (%)",
            description: "Show a persistent, emphasized warning, even with Do Not Disturb enabled.", keywords: "battery charge energy critical urgent warning threshold percentage"},
        {id: "notifications.suspendPercentage", category: "notifications", section: "Battery", label: "Suspend below (%)",
            description: "Suspend below this percentage after a five-second warning. Connecting power cancels the pending suspend.", keywords: "battery charge energy automatic suspend sleep threshold percentage"},
        {id: "screen.monitors", category: "screen", section: "Displays", label: "Connected display",
            description: "Choose the monitor to configure.", keywords: "screen monitor output display external laptop"},
        {id: "screen.resolution", category: "screen", section: "Display mode", label: "Resolution",
            description: "Choose a resolution supported by this display.", keywords: "screen display monitor size pixels mode"},
        {id: "screen.refreshRate", category: "screen", section: "Display mode", label: "Refresh rate",
            description: "Choose how often the display updates each second.", keywords: "screen display monitor refresh frequency hz hertz fps"},
        {id: "screen.scale", category: "screen", section: "Display mode", label: "Scale",
            description: "Adjust the size of text and interface elements.", keywords: "screen display monitor scaling zoom hidpi dpi text size"},
        {id: "screen.rotation", category: "screen", section: "Arrangement", label: "Rotation",
            description: "Rotate or flip this display.", keywords: "screen display monitor orientation portrait landscape transform"},
        {id: "screen.position", category: "screen", section: "Arrangement", label: "Position",
            description: "Place this display in the desktop layout, in logical pixels. Displays must not overlap.", keywords: "screen display monitor arrangement layout position left right above below coordinates"},
        {id: "general.colorTheme", category: "general", section: "Appearance", label: "Color theme",
            description: "Choose a desktop color palette. The theme changes immediately.", keywords: "colour theme colors rose material"},
        {id: "general.timezone", category: "general", section: "Date and time", label: "Timezone",
            description: "Choose the system timezone. Authorization may be required when applying.", keywords: "time zone city region country clock daylight saving"},
        {id: "general.utcOffset", category: "general", section: "Date and time", label: "UTC offset",
            description: "Current offset for the selected timezone, including daylight-saving time.", keywords: "utc gmt offset dst summer time"},
        {id: "general.taskbarPosition", category: "general", section: "Taskbar", label: "Taskbar position",
            description: "Place the taskbar at the top or bottom of the screen.", keywords: "taskbar bar panel placement move top bottom edge"},
        {id: "general.clockPlacement.desktop", category: "general", section: "Clock placement", label: "Desktop clock position",
            description: "Position the desktop clock and date together. Choose Default, a preset, percentages or Randomize.", keywords: "desktop clock position placement random default move location"},
        {id: "general.clockPlacement.lockScreen", category: "general", section: "Clock placement", label: "Lock-screen clock position",
            description: "Position the lock-screen clock, Locked label and date together, clear of the password controls.", keywords: "lock screen clock position placement random default move location"},
        {id: "general.keyboard.layouts", category: "general", section: "Keyboard layouts", label: "Available keyboard layouts",
            description: "Add, remove and reorder layouts and their variants. Alt+Shift switches between applied layouts.", keywords: "keyboard input language layout variant typing test switch xkb"},
        {id: "general.lockPowerRequiresAuth", category: "general", section: "Lock-screen power",
            label: "Require unlock before shutdown or reboot",
            description: "Hide power controls on the lock screen. Unlock and use the desktop session menu to shut down or restart.",
            keywords: "power shutdown reboot restart login password authentication security lock"}
    ]
    function setting(id) { return settings.find(item => item.id === id); }
    function category(id) { return categories.find(item => item.id === id); }
    function normalize(value) { return value.toLowerCase().replace(/\s+/g, " ").trim(); }
    function search(query) {
        const terms = normalize(query).split(" ").filter(Boolean);
        if (!terms.length) return [];
        const result = [];
        for (const group of categories) {
            for (const item of settings.filter(item => item.category === group.id)) {
                const text = normalize([group.title, item.section, item.label, item.description, item.keywords].join(" "));
                if (terms.every(term => text.includes(term))) result.push(Object.assign({}, item, {categoryTitle: group.title}));
            }
        }
        return result;
    }
}
