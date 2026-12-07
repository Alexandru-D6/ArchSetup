# ArchSetup desktop style guide

Use this guide for new desktop surfaces and managed app themes. Spotlight and
the emoji picker are the references for centered palettes. The calendar is the
reference for a compact taskbar popup. The control center and Configuration
window show how the same palette and typography scale to larger surfaces.

## Color and typography

Rose is the default theme. Its light variant pairs warm white surfaces with
blush controls, raspberry accents and rose-brown text. Its dark variant pairs
deep plum surfaces with pale pink accents. Material is an alternate theme with
an optional wallpaper-derived accent. New surfaces use the active theme and
light or dark mode.

| Token | Use | Rose light | Rose dark |
| --- | --- | --- | --- |
| `surface` | Main panel or window background | `#fff8f9` | `#21161c` |
| `raised` | Controls, inset groups and quiet hover fills | `#ffe7eb` | `#35242c` |
| `ink` | Primary text and icons | `#3d2c32` | `#f9e2e8` |
| `muted` | Secondary labels and status text | `#6f535e` | `#d7b9c4` |
| `outline` | Borders and separators in managed app themes | `#ae7083` | `#a57d8b` |
| `accent` | Selection, focus and primary actions | `#bd0056` | `#ffb1c8` |
| `onAccent` | Text and icons on a solid accent fill | `#ffffff` | `#56122e` |

Bind shell components to the live palette exposed by `shell.qml`. Components
that take `textColor` and `accentText` receive `ink` and `onAccent` respectively.
For a tinted selection, keep the label in `ink`. The table records the Rose
reference colors. The theme definitions supply the values used at runtime.
[Theme definitions](../roles/desktop/files/themes.json) · [Shell palette bindings](../roles/desktop/files/shell/shell.qml)

Use the configured `uiFont` for shell text. It defaults to DejaVu Sans. Use
22 px for a palette search field, 17–19 px for compact headings, 13–14 px for
items and 11–12 px for supporting text. Use demi-bold for titles and primary
labels. The emoji picker uses Noto Color Emoji for the glyphs and `uiFont` for
names and controls.
[Search palette](../roles/desktop/files/shell/SearchPalette.qml) · [Emoji picker](../roles/desktop/files/shell/EmojiPicker.qml)

## Surface patterns

| Surface | Reference geometry and treatment | Reuse |
| --- | --- | --- |
| Centered palette | Align horizontally near the upper center. Use a 22 px radius, a 1 px outline and a lightly accent-tinted gradient. Spotlight caps width at 660 px. The emoji picker uses 570 × 432 px. Both fit within a 12 px viewport margin. | [PaletteBackground.qml](../roles/desktop/files/shell/PaletteBackground.qml) · [Placement in shell.qml](../roles/desktop/files/shell/shell.qml) |
| Taskbar popup | Place the card beside the bar and respect top or bottom placement. The calendar uses a 20 px radius and a more opaque tinted surface for reading. Its card caps at 344 × 600 px. | [TimePopupSurface.qml](../roles/desktop/files/shell/TimePopupSurface.qml) · [TimeCenter.qml](../roles/desktop/files/shell/TimeCenter.qml) |
| Side panel | Anchor to the screen edge with a 12 px margin and clear the taskbar. The control center uses an opaque, lightly tinted surface with a 26 px radius. Content insets are 18 px and reduce to 12 px on narrow screens. | [ControlCenter.qml](../roles/desktop/files/shell/ControlCenter.qml) |
| Settings window | Use an opaque, lightly tinted frame with a 24 px radius and 16–24 px content insets. Keep search in the header and form actions in the footer. On wide forms, place simple controls beside their descriptions and stack them on narrow forms. | [CenteredWindowFrame.qml](../roles/desktop/files/shell/CenteredWindowFrame.qml) · [ConfigurationWindow.qml](../roles/desktop/files/shell/ConfigurationWindow.qml) · [SettingsRow.qml](../roles/desktop/files/shell/SettingsRow.qml) |
| Taskbar and client windows | Use lightly tinted, outlined groups 32 px high within a 40 px taskbar. Tint the active workspace and mark occupied workspaces with a dot. Keep the groups apart as space gets tight. Hyprland uses 18 px client corners, a 1 px border and 4 px inner and 5 px outer gaps. | [Taskbar.qml](../roles/desktop/files/shell/Taskbar.qml) · [Hyprland template](../roles/desktop/templates/hyprland.lua.j2) |

Spotlight and the emoji picker use 14 px content insets, 9 px between sections
and 9–10 px radii on category tabs and result highlights. Keep the search field
and category controls stable while results scroll. Size the palette to the
available monitor space and adapt columns to the usable width.
[Search palette](../roles/desktop/files/shell/SearchPalette.qml) · [Emoji picker](../roles/desktop/files/shell/EmojiPicker.qml)

Use Spotlight's translucent backdrop and compositor blur for the session menu,
clipboard history, media controls, on-screen keyboard, and notification popups.
Fuzzel uses a single translucent fill with the same compositor blur.
[Palette background](../roles/desktop/files/shell/PaletteBackground.qml) · [Hyprland layer rules](../roles/desktop/templates/hyprland.lua.j2)

The existing previews show the palette over the desktop wallpaper and in a
solid settings window.
[Spotlight](images/desktop-shortcuts-search.png) · [Rose session menu](images/desktop-session.png) · [Dark settings](images/desktop-configuration-dark.png)

## Controls and interaction

- Reuse `SettingsButton` for form actions, `QuickTile` for stateful quick
  settings and `NotificationCard` for notification content. Use a raised fill
  for hover, a tinted accent for the current result or active tile, and a solid
  accent for primary actions and active tile icons.
  [SettingsButton.qml](../roles/desktop/files/shell/SettingsButton.qml) · [QuickTile.qml](../roles/desktop/files/shell/QuickTile.qml) · [NotificationCard.qml](../roles/desktop/files/shell/NotificationCard.qml)
- Prioritize labels that help someone navigate or act. Give icon-only buttons
  an accessible name and a tooltip where the icon needs a label. Keep disabled,
  loading, empty and error states legible in both modes.
- Focus the search field when a palette opens. Use arrows to move through
  results, Enter to activate and Escape to dismiss. Keep hover and keyboard
  selection visible and preserve text-editing modifiers. For category palettes,
  use Tab and Shift+Tab to switch categories. A press outside a transient card
  dismisses the card and consumes the press.
  [Emoji picker](../roles/desktop/files/shell/EmojiPicker.qml) · [Calendar popup](../roles/desktop/files/shell/TimePopupSurface.qml)
- Use short transitions for a change of view or focus. Honor the reduced-motion
  preference by applying the new state immediately, as calendar tab changes do.
  [Calendar transitions](../roles/desktop/files/shell/TimeCenter.qml)

## Apply the style across the desktop

Use the same palette roles wherever a managed application supports theming. The
theme refresh writes `theme/palette.json` for the shell and generates theme files
for Fuzzel, Kitty, Thunar, Hyprland window borders and Hyprlock. Extend the managed
templates and theme generation when adding a supported app. Keep the user's
theme, mode and wallpaper choices in the existing settings flow.
[Theme generation](../roles/desktop/files/desktop-action) · [Managed templates](../roles/desktop/templates/) · [Desktop configuration guide](hyprland-desktop.md#configuration-and-controls)

Review a new surface beside its closest reference in light and dark mode and on
a narrow display. For an overlay, check focus, scrolling, dismissal and
readability over the wallpaper on a running Wayland session. Use the existing
component tests for keyboard behavior.
[Developer validation](hyprland-desktop.md#developer-validation)
