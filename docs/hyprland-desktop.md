# Hyprland desktop

ArchSetup installs Hyprland and a Material-inspired Quickshell configuration.
It uses native Hyprland Lua (0.56.x and 0.57.x), a top taskbar,
window previews, quick settings, notification history, Fuzzel, clipboard history,
screenshots, Greetd, an animated Quickshell lock screen and a Hyprlock fallback. No upstream AI source or provider integration is
included. The source reference is recorded in `desktop-source.json`.

For visual and interaction patterns across the shell and managed app themes,
see the [desktop style guide](desktop-style.md).
See [validation results and remaining hardware checks](desktop-validation.md).
The VM suspend/resume check did not pass: the display remained black after wake.
Validate that path on the target machine before relying on this as its daily session.

## Install and preview

Run bootstrap first. Selecting `brave-browser.desktop` automatically installs
missing Brave using the reviewed AUR `brave-bin` revision pinned in role defaults.
Packaging runs as the regular desktop user with makepkg source checksum checks;
pacman installs the resulting package. No AUR helper or passwordless sudo is needed.
Check mode previews the build. Existing Brave installations are retained.
Other selected browsers must already be installed. Set
`archsetup_desktop_install_brave=false` to require manual Brave installation.
The pinned package is Brave 1.100.62 (AUR revision
`85f42e8d0b36cbc242438ca7d8f193b419d38fde`). The upgrade command applies the reviewed
revision when the installed `brave-bin` version is older and automatic Brave management
is enabled. Arch packaging is linked from
[Brave's Linux installation guide](https://brave.com/linux/#arch).
The supplied personal profile uses `brave-browser.desktop`, the existing
Quickshell provider, your input settings and DP-2/HDMI-A-1 configuration.
For a fresh machine, use the official `quickshell` package default instead of
that host-specific provider override.

The default code editor is VSCodium (`archsetup_desktop_code_editor=codium.desktop`).
Super+C, the Code editor action in desktop search, and the shortcut configuration editor use this selection.
Missing VSCodium is installed from the reviewed AUR `vscodium-bin` revision
`cb216480bfa3052df6abece2c8637ff5c1d1c18b` (1.143.17232), using the same
unprivileged makepkg and pacman workflow as Brave. Check mode previews installation;
verification requires the selected editor to be installed. The upgrade command applies
newer reviewed revisions to installed `vscodium-bin` packages. To use an existing editor,
override `archsetup_desktop_code_editor` with its desktop entry. Set
`archsetup_desktop_install_vscodium=false` to require manual VSCodium installation.
See [VSCodium's Arch installation guide](https://vscodium.com/#install-on-arch-linux).

`./setup.sh upgrade` upgrades official packages first, then compares installed
`brave-bin` and `vscodium-bin` versions with the pinned recipes using Arch's version
ordering. Upgrade check mode reads the recipe metadata and previews newer builds.
Set `archsetup_desktop_install_brave` or `archsetup_desktop_install_vscodium` to
`false` to opt out of provisioning and upgrades for that app.

When VSCodium is selected, the role sets `--password-store=gnome-libsecret` in
`~/.config/codium-flags.conf`, which the Arch `vscodium-bin` launcher reads.
This explicitly selects GNOME Keyring on Hyprland for encrypted GitHub credentials,
following [VS Code's keyring guidance](https://code.visualstudio.com/docs/configure/settings-sync#_configure-a-keyring-backend).
GNOME Keyring and `libsecret` are desktop dependencies. Other launcher flag lines
and `~/.vscode-oss/argv.json` are preserved; changed flag files receive timestamped
backups. Fully quit and reopen VSCodium after applying the setting.

```bash
./setup.sh check --ask-become-pass
./setup.sh install --ask-become-pass
./setup.sh verify --ask-become-pass
```

The commands use your regular account by default. Pass
`-e @inventory/profiles/alex-desktop.yml` to apply that profile's settings.

An existing unmanaged Greetd configuration or profile requires explicit adoption:
add `-e archsetup_desktop_adopt=true` to the reviewed check/apply invocation.
This creates backups. By default, Greetd starts the selected user's desktop once
at boot using Hyprland's `--locked-cmd` startup lock. The lock screen is the first password
screen; the user must have a working account password. Greetd's login screen is
the fallback after logout or session failure. Set
`archsetup_desktop_autologin_locked=false` to require Greetd authentication at boot.
Both lockers use `/etc/pam.d/archsetup-hyprlock`, which retains the existing Hyprlock
authentication policy and unlocks GNOME Keyring during password authentication.
The optional keyring hook starts its daemon if necessary; no password is saved
by ArchSetup. This follows [GNOME's PAM implementation](https://github.com/GNOME/gnome-keyring/blob/main/pam/gkr-pam-module.c).
Your **Login** keyring must have the same password as your account. If it differs,
change its password using Passwords and Keys (Seahorse); existing secrets are not
reset or deleted by provisioning. Fingerprint-only unlock cannot supply the
password needed to decrypt that keyring. Keyring failure does not prevent screen
unlock. Automatic login itself leaves the keyring locked until password unlock.
A competing display manager causes a preflight failure; stop it only during a
planned session transition, then disable its boot enablement before proceeding.
The role never restarts Greetd during an apply. Reboot deliberately after review,
or select **ArchSetup Hyprland** from an existing session selector.

For configuration-only deployment with an existing login manager, set
`archsetup_desktop_manage_login=false`. Start `/usr/local/bin/archsetup-session`
from a TTY after logging out of the current graphical session.

NetworkManager manages Wi-Fi, Ethernet and Proton VPN by default. With
`archsetup_desktop_manage_network=true`, Ansible detects installed competing
managers and their systemd units: iwd, ConnMan, dhcpcd, netctl, Wicd,
standalone per-interface wpa_supplicant instances and systemd-networkd (including
its socket and wait-online service). It disables and masks those units, including
installed inactive services and templates, so they cannot reclaim interfaces.
NetworkManager uses wpa_supplicant as its Wi-Fi backend; its D-Bus service remains
available. systemd-resolved continues to provide DNS under NetworkManager. See
the [NetworkManager backend and DNS reference](https://www.networkmanager.dev/docs/api/latest/NetworkManager.conf.html).

The migration installs dependencies before stopping any service, imports saved
iwd personal/open networks into private NetworkManager keyfiles, and removes the
old ArchSetup VPN-only restriction. If iwd removes its station interface on exit,
the migration recreates it and follows any interface rename before reconnecting.
Existing NetworkManager profiles are retained.
Encrypted, enterprise and static-IP iwd profiles need a NetworkManager profile
prepared separately; an unsupported active connection stops migration before
services change. Unmanaged static IPv4 uplinks also stop migration for manual
conversion. Other managers' Wi-Fi credentials are not automatically converted.
Their packages and original profiles stay installed for recovery, with their
services disabled. A brief Wi-Fi interruption is expected during the handover.

The migration checks that the previous physical default-route interfaces reconnect.
If activation fails, it restores the previous configuration, DNS link and service
states. Private recovery copies are kept under `/var/lib/archsetup/network-backups`.
Repeating the playbook does not restart networking when it is already configured.
Check mode reports the planned migration without changing services or profiles.
Set `archsetup_desktop_manage_network=false` to leave system networking untouched;
the panel then works only if Wi-Fi is already managed by NetworkManager.

To migrate just networking and update the installed Wi-Fi controls:

```bash
sudo ansible-playbook playbooks/desktop-network.yml -e @inventory/profiles/LittleArchy.yml --check
sudo ansible-playbook playbooks/desktop-network.yml -e @inventory/profiles/LittleArchy.yml
```

For another account, supply `-e archsetup_desktop_user=ACCOUNT`.
Defaults use automatic monitor discovery.
Browser choice is `archsetup_desktop_browser=ID.desktop`. The account must already
exist and have a working login password before graphical login is tested.
The role does not create users, reset passwords or install graphics drivers.

Configuration-only reapplication can proceed while updates are pending when all
required packages and selected applications are already installed. If official
packages are missing, or Brave/VSCodium needs
to be built, pending upgrades stop installation with the command
`./setup.sh upgrade --ask-become-pass`. Package updates remain explicit.
Never use `pacman -Sy` alone. Test a full upgrade before advancing beyond the
validated Hyprland API series.

## Configuration and controls

The right end of the bar has one **Control center** button. Its side panel has
three sections: uptime with Settings and Power, quick actions, and notifications.
On narrow screens the quick actions stack in one column. Quick actions and
notifications scroll independently when the panel is short.
See the [control center preview](images/desktop-control-center.png).
Super+Comma and Super+N both toggle this panel on the focused monitor. Escape or
clicking outside dismisses it. Power opens the existing session menu.

Quick actions include Wi-Fi, Bluetooth power, microphone mute, warm night
light, Proton VPN, and a color picker that
copies the selected color. The volume slider and output selector control audio;
the microphone arrow reveals input selection and the audio mixer. The main Wi-Fi
tile toggles adapter power; its arrow opens a network list in the same panel,
using NetworkManager through `nmcli`. Opening the Wi-Fi page requests a scan;
**Scanning…** remains visible until fresh results arrive, which can take several
seconds. Scan, choose an adapter or network,
enter a password, connect, disconnect, or switch the adapter off from there. Saved networks reuse their
stored credentials when the password field is empty. Passwords are cleared after
submission and when leaving the Wi-Fi page, and are sent over stdin rather than
command arguments. Enterprise networks require an existing NetworkManager profile;
WEP is unsupported. Escape returns to quick actions before closing the panel.
The power switch affects all Wi-Fi adapters. Scanning, connection and disconnection
use the selected adapter. NetworkManager must be running and own that adapter.

The main Bluetooth tile toggles power; its arrow opens Bluetooth connections in
the same panel. Select an adapter, scan for devices, pair and connect, disconnect,
or forget a saved device. Pairing confirmations, PIN/passkey entry and keyboard
pairing codes appear inline. Connected devices and battery levels are shown when
available. Leaving the submenu stops its discovery session and cancels pending
pairing or connection attempts. The helper uses BlueZ with `python-gobject`,
installed by the desktop role, and registers an agent only for its own requests.
The system's Bluetooth discoverability and default pairing agent are unchanged.

The VPN tile controls the selected provider. Its arrow opens an inline panel
with a **VPN provider** selector, connection status, location choices and refresh.
**Proton VPN** and **Tailscale** are available. The choice is saved in the
user-owned `~/.config/archsetup/vpn.json`; Proton remains the initial default.
Changing the selection or closing the panel leaves existing connections running.

For Proton, choose **Fastest available** or search countries by name or code.
Click a result, or use Up/Down and Enter, then **Connect**. Fastest-server
selection works with free accounts; country selection requires a paid plan.
**Sign in** opens Proton's native password and two-factor prompts in a terminal.
The Proton GUI must be closed while using its CLI. Proton continues to manage
its own kill-switch, DNS and account settings. See its
[CLI usage guide](https://protonvpn.com/support/use-linux-cli) and
[Arch installation guide](https://protonvpn.com/support/linux-vpn-arch).

For Tailscale, **Sign in** asks for your sudo password in its terminal, then opens
the native browser authorization flow. It runs `sudo tailscale login --operator=<desktop-user>`
so the new account profile retains your desktop user's connection controls. This
handles the upstream [operator reset during login](https://github.com/tailscale/tailscale/issues/18294).
The panel shows the tailnet and local Tailscale addresses. Choose **Tailnet only** to reach
your Tailscale devices, or select an online **exit node** to route internet traffic
through it. Exit nodes can be changed while connected using **Apply exit node**.
Changes use `tailscale set` and preserve unrelated DNS, route and SSH settings.
Missing packages, a stopped daemon, required device approval and failed commands
are shown in the panel. See the [Tailscale CLI reference](https://tailscale.com/docs/reference/tailscale-cli)
and [exit-node guide](https://tailscale.com/docs/features/exit-nodes).

The desktop role installs `proton-vpn-cli` and `tailscale`. By default it enables
`tailscaled.service` and assigns the desktop account as the Tailscale operator,
so connection controls work without background password prompts. Set
`archsetup_desktop_manage_tailscale: false` to manage that service and operator
yourself. Authentication remains with each provider's native CLI; the shell
does not store passwords or auth keys. Package installation follows the existing
full-system-maintenance requirement.

Install or reapply it through the normal desktop playbook, using your machine profile:

```bash
./setup.sh install -e @inventory/profiles/LittleArchy.yml --ask-become-pass
```

The package, daemon and operator configuration are managed by Ansible. The native
sign-in flow is the only account-specific step left after provisioning.

The shared `desktop-vpn` JSON interface uses the provider registry in
`bin/desktop_vpn.py`. A provider supplies display/location metadata, a
`request({action, value})` operation returning `{ok, state, error}`, and native
`signin()`. Provider-specific CLI logic stays in its adapter. The old Proton
helper and QML names remain available for existing callers.

Controls display unavailable hardware and report failed operations. Night light runs `hyprsunset` at 4000 K
while enabled and restores normal color when switched off or the shell exits;
the desktop role installs this dependency.

Quickshell now serves notifications directly using its
[notification service](https://quickshell.org/docs/v0.3.2/types/Quickshell.Services.Notifications/NotificationServer/).
The panel supports notification actions, dismissal, Clear, and Do Not Disturb.

The battery badge highlights external power with a lightning icon and an explicit
**Charging**, **Plugged in** or **Charged** label beside the percentage. The lock
screen uses the same badge and updates through UPower without interrupting typing;
the native Hyprlock fallback displays the corresponding text status.

Open **Configuration → Notifications** to place notification boxes at the top or
bottom, aligned left, center or right on the focused screen. The placement takes
effect when you Apply, and boxes leave room for the taskbar.

The same page controls battery thresholds: low at **20%**, critical at **10%**,
and automatic suspend **below 3%** by default. Use whole percentages with
**suspend < critical < low**. Low alerts disappear after ten seconds; critical
alerts use an emphasized card and remain until dismissed or the battery recovers.
Battery alerts bypass Do Not Disturb and remain visible with Quick
settings open. Connecting power clears battery alerts.
Every successful unlock checks the current battery level and shows the warning
again if it is still low, including when the earlier warning was dismissed.

Below the suspend threshold, a five-second warning appears before the normal
system suspend action. Connecting power or recovering above the threshold during
that warning cancels it. The shell requests suspend once until power returns or
the charge recovers by at least two percentage points above the suspend threshold;
resuming on the same depleted battery does not immediately suspend again. Failed
suspend requests produce a persistent error notification. The existing Hypridle
sleep inhibitor handles locking before sleep. Monitoring runs in the desktop
shell and ignores absent batteries or invalid readings. Thresholds and placement
are saved in user-owned `settings.json` and survive installation runs.

Normal pop-ups disappear after their requested timeout but stay in the panel;
transient notifications skip history. The latest 100 notifications are retained
for the current shell session; restarting the process clears this history.
Do Not Disturb is saved in `notifications.json`. On first startup, the shell stops
only this profile's former SwayNC daemon and its supervisor so they cannot compete
for notification delivery. Existing SwayNC theme templates remain for compatibility.
The warm-display control follows [hyprsunset's CLI](https://wiki.hypr.land/hypr-ecosystem/user/hyprsunset/).

The default **Rose** color theme follows the supplied reference with warm white
surfaces, blush and peach-pink controls, raspberry accents and dark rose-brown text.
It uses the supplied sunset wallpaper, installed system typography and a
40-pixel top bar with grouped workspace/clock controls, thin window borders,
5-pixel outer gaps and 18-pixel window corners. The scalloped desktop clock
updates once per minute and shows the date on an outlined badge. Existing
user-selected wallpapers and light/dark choices remain
in `state.json`; selecting the default background restores the supplied image.
The [session preview](images/desktop-session.png) shows the default Rose palette.

The lock screen uses its own supplied wallpaper. Personal desktop wallpaper
choices leave the lock background unchanged. Its scalloped
clock uses the active palette for its face, hands and day/month badges. A rounded
card beneath the clock shows the date and lock status. A background helper
updates the clock once a second and caches font lookups. Quickshell reloads
that image asynchronously once per second and keeps
the current frame visible until its replacement is ready. Password input never
waits for image generation.
Super+L starts the locker using cached visuals, with fresh images generated
afterward. Recording cleanup starts after the locker in a separate worker with
a two-second timeout. A pending recording selection, recorder failure or missing
helper cannot block locker startup or the launcher's fallback path.
The configured background color covers the screen while wallpaper
resources load. The independent Quickshell process uses
[Wayland session-lock surfaces](https://quickshell.org/docs/v0.2.1/types/Quickshell.Wayland/WlSessionLock/)
on every monitor. A crash leaves the compositor locked; the launcher starts native
Hyprlock if the animated UI exits before a successful unlock. Authentication uses
[Quickshell's PAM context](https://quickshell.org/docs/v0.2.1/types/Quickshell.Services.Pam/PamContext/)
with the same PAM/keyring policy. Passwords are cleared on submission and completion;
no passwords are written to the visual helper, files, command arguments or logs.
The helper and private control state are removed when the lock closes.

The keyboard badge receives Hyprland layout events directly. An initial keyboard
query and XKB mapping provide the short US Euro/AltGr names; switching never polls
the compositor or regenerates an image. The old label scrolls up and its replacement
scrolls in over 180 ms. Rapid switches finish on the latest layout; reduced motion
replaces the label immediately. The badge measures both labels during the scroll,
then fits the current one. Long usernames/layout names are elided at the shared
font size when they exceed the available screen width.
Image updates never send refresh signals. The Hyprlock fallback keeps its native
layout labels and image timer, with SIGUSR2 blocked in all its threads to avoid
that version's unsafe refresh handler.

The bottom toolbar has a compact user and keyboard layout badge and an outlined
password field.
By default, `archsetup_desktop_lock_require_auth_for_power: true` hides **Power off**
and **Reboot** on both the animated lock and native Hyprlock fallback. Unlock first,
then use the desktop session menu. To permit power actions while locked, set that
variable to `false` in your Ansible profile and reapply, or change **Require unlock
before shutdown or reboot** in Configuration → General. Interactive choices take
precedence over the Ansible default and apply to the next lock session. The lock helper also checks
the policy before accepting requests and before executing an action; stale buttons
or direct control-socket requests cannot bypass it. Missing or invalid preferences
require unlocking.

When power actions are allowed, the toolbar includes clickable, text-only buttons.
Layouts such as US Euro and US AltGr use short names. Password feedback uses randomly selected circles,
diamonds, triangles, hexagons, clovers and stars. Shapes depend only on the number
of characters and fresh randomness; existing shapes stay stable while editing.
The identity badge fits its current content. The password field stays at 15% of
each screen's width; press Enter to submit, with no separate submit button.
Power off and Reboot stay 136 and 120 pixels wide, including their Confirm/Cancel
states. The controls keep 16 pixels of horizontal padding and at least 10 pixels
vertically. Long passwords scroll within the field; the toolbar wraps on narrow
screens. Caps Lock and battery status remain visible. The toolbar is centered,
20 pixels above the bottom edge;
the clock occupies the screen's center. Both the lock screen and session menu
use `archsetup_desktop_control_font_size` for ordinary text (12 points by default,
equivalent to 16 pixels at 96 dpi). Labels, status, layout names, password prompts
and buttons share that size; long names are shortened instead of using a smaller
font. Clock digits remain larger, and the day/month badges both use 28-pixel text.
When enabled, clicking **Power off** or **Reboot** changes that button to **Confirm**
and the other to **Cancel**. Confirm runs the selected action; Cancel restores both
original buttons. File-change notifications update captions immediately;
the Hyprlock fallback reads those same private labels every 100 ms asynchronously.
Confirmation and cancellation are available immediately, with no timed click
guard. Confirmed lock-screen actions call `systemctl poweroff` or `systemctl reboot`
directly. Each new lock starts with the original labels. Each button has one click
handler, so its caption cannot send a duplicate click.

The profile uses [software cursor rendering](https://wiki.hypr.land/configuring/core/config-options/#cursor)
by default to avoid hardware cursor wake issues after the display blanks while
locked. Set `archsetup_desktop_software_cursor: false` to use Hyprland's automatic
hardware cursor selection instead.

No upstream AI modules or font files are bundled. The wallpaper's
[source provenance](desktop-source.json) records the user-provided image.

Animations are enabled by default (`archsetup_desktop_reduced_motion: false`),
including the LittleArchy profile. Window opening takes 120 ms, closing and fades
80 ms, moving/resizing 100 ms, and workspace switching 140 ms. A sharp ease-out
curve avoids bounce; windows scale from 98% and workspace slides travel only 12%
of the screen. Shell surfaces use the compositor's 80–100 ms layer fades.
The lock layout label scrolls for 180 ms with immediate password feedback;
the Hyprlock fallback uses 100 ms fades/color effects. Set `archsetup_desktop_reduced_motion: true` to disable them.
Compositor timing follows the [Hyprland animation configuration](https://wiki.hypr.land/Configuring/Advanced-and-Cool/Animations/).
Fallback lock timing follows the [Hyprlock animation configuration](https://wiki.hypr.land/Hypr-Ecosystem/hyprlock/#animations).

`~/.config/archsetup` contains the managed profile. The existing `~/.config/hypr`
is not changed. Account paths are discovered through the passwd database.
The personal profile preserves flat pointer acceleration, sensitivity zero,
keyboard layout switching on Alt+Shift, and the current Lua touchpad scroll
factor 0.7. Adjust `archsetup_desktop_input` if the old 0.5 value was intended.

Three-finger horizontal touchpad swipes slide between numbered workspaces,
including empty ones, so swiping can continue from 2 to 3, 4 and beyond. Three-finger
vertical swipes raise the volume when moving up and lower it when moving down,
in 5% steps, capped at 100%. Each change updates a short volume popup through
the shell's notification system, showing the actual percentage and mute state.
The shell updates the value immediately through its native PipeWire connection,
so popup updates do not wait for separate audio helpers or queued volume queries.
Volume feedback appears during Do Not Disturb and does not add notification history;
battery warnings retain priority. These use Hyprland's
[native gestures](https://wiki.hypr.land/0.56.0/Configuring/Advanced-and-Cool/Gestures/).

Super+Space opens desktop search, where **Actions** shows the managed shortcuts.
Super+Tab shows windows/workspaces, Super+Comma and Super+N open the control
center, and Super+L locks. The [complete shortcut reference](desktop-shortcuts.md) lists
application aliases, relative/keypad workspace controls, window actions, zoom,
local OCR, recording, shell toggles and VM passthrough. Super+Shift+S saves and
copies a selected region. Super+W launches the configured browser without passing a
URL. Moving a window to another workspace also switches to that workspace and
keeps the window focused. This applies to numbered/keypad, relative and scratch
workspace shortcuts, including the Super+Alt variants. Workspace buttons focus
workspaces and follow the active workspace's range on each monitor. Wide displays
show ten numbered buttons. Narrower displays show fewer buttons and shorten the
clock and battery labels. Right-click the workspace group to open the overview.
The taskbar groups workspaces and clock in the center, with the tray and Control
Center button on the right. Scroll over the tray to reach icons that exceed the
available width. Battery status appears on the left on laptops.
The overview groups open windows by workspace across monitors and hides empty
workspaces. Click a workspace heading to switch to it. Click a window or use
the arrow keys and Enter to activate it. Click a window's × button or press
Delete with that window selected to close it and keep the overview open.
Escape closes the overview.

After a successful apply changes shell files or preferences, Ansible refreshes
the running managed Quickshell profile once and waits for it to respond again.
The bar and panels briefly restart; application windows and the login session
stay open. Unchanged applies, check mode, and users without a running shell do
not restart it. The refresh works when applying from a terminal, TTY or SSH.
An unexpected restart/startup error is reported by Ansible.

The manual recovery command is
`~/.config/archsetup/bin/desktop-action restart-shell`. Reloading Hyprland alone
does not restart the shell.

Press Super+Space to toggle desktop search. Its Actions scope contains desktop
commands and their keyboard shortcuts. Repeat the opening shortcut to dismiss
other desktop panels and menus, including clipboard, emoji and wallpaper selection.

New Kitty terminals open as normal tiles and ignore client requests to maximize
or enter fullscreen. Opening another tile clears an existing maximized/fullscreen
state so the windows can share the desktop. Super+Alt+D still maximizes explicitly,
and Super+F toggles fullscreen. A single tile uses the available desktop space;
additional terminals split that space.

Resize tiles by left-dragging their borders or shared gaps, or hold Super and
right-drag inside a window. Super+Alt+Left/Right shrinks/grows the focused window's
width, and Super+Alt+Up/Down shrinks/grows its height in 40-pixel steps. Hold the
arrow key to repeat. These controls also resize floating windows. Tiled neighbours
share the remaining space; a single tile continues to fill its workspace.

Kitty uses the managed desktop theme from terminal shortcuts, the application
launcher and ordinary `kitty` commands. `~/.config/kitty/kitty.conf` links to
`~/.config/archsetup/theme/kitty.conf`, which is refreshed during installation and
theme changes. An existing default Kitty configuration is backed up once to
`~/.config/kitty/kitty.conf.pre-archsetup`. Window and tab close confirmation is
disabled (`confirm_os_window_close 0`). Open a new terminal after applying changes
to load the new settings.

The Wi-Fi and Bluetooth arrows open connections inside the side panel. Audio
mixer opens its native configuration application. Brightness remains
available through the brightness keyboard shortcuts.
Screenshot actions copy PNG data to the clipboard. Ctrl+Print captures the focused
monitor. Super+Shift+S and Ctrl+Shift+Print capture a selected region. These shortcuts
save the PNG in the `Screenshots` subfolder of your Pictures directory. Click the
screenshot notification or its **Open preview** button to open the image in `imv`
from the popup or notification history.
Open clipboard history with Super+V. Its search and selected rows use the same
styling as desktop search. Text entries use compact rows, and consecutive
image thumbnails sit side by side, wrapping when the row fills. Use Left and Right
to move within an image row. Select a thumbnail to copy the original image back to
the clipboard. Clipboard history also offers an explicit clear action.

Open the emoji picker with Super+Period or from desktop search. Browse the
Unicode Emoji 18.0 catalog by category or search by name or emoji. Tab switches
categories, and the arrow keys move through the grid while the search field is
focused. Use Shift+Left or Shift+Right to select text in the search field. Click
an emoji or press Enter to copy the selection to the clipboard.
The Power button, Ctrl+Alt+Delete and Super+Shift+Escape open the centered
**Session** menu. Its labeled tiles offer Lock, Suspend, Log out, Task manager,
Settings, Shut down, Restart and BIOS / UEFI. The grid switches from four columns
to two on narrow screens. Hover or use the arrow and Tab keys to change the
highlight, then click a tile or press Enter or Space to run it. Close, Escape
and background clicks dismiss the menu. BIOS / UEFI is disabled
when logind reports firmware setup unavailable. Its action uses
`systemctl reboot --firmware-setup`, as documented in
[systemd's command reference](https://github.com/systemd/systemd/blob/main/man/systemctl.xml).
The shutdown shortcut and `desktop-action poweroff` open this overlay with
Shut down selected, and wait for selection before executing the shutdown.
Keep-awake inhibits idle locking/blanking, but does not disable the before-suspend
lock path.

Settings and Super+I open the persistent **Configuration** window. Super+Comma
opens the control center. Configuration keeps search in the header and the
category or result list in an independently scrolling sidebar. Ctrl+F focuses
search, Up/Down selects a result, and Enter scrolls to and focuses its control.
Search matches category names, labels, descriptions and aliases, with every query term
required. Clearing search retains the current form and its draft.

General includes a searchable system timezone selector with current-time and UTC
offset preview, separate desktop and lock-screen clock positions, taskbar position,
and the lock-screen power policy.
Choose **Top** or **Bottom** in **Taskbar position** and select **Apply** to move
the taskbar and save its position. Timezone Apply uses the normal system authorization prompt.

Devices groups keyboard layouts and their typing test, mouse button and wheel
settings, and touchpad scrolling, tapping, and typing behavior. Keyboard changes
apply immediately and retain the active layout if it is still available.
Alt+Shift switches layouts.
Up to four installed layout/variant pairs are supported. Personal or device-specific
input overrides are reported if they prevent the selected layouts from taking effect.
Turn off **Disable touchpad while typing** and select **Apply** to keep the
touchpad responsive during typing. LittleArchy starts with this option off.
Use **Manage** beside **Printers**, **Bluetooth**, or **Audio devices** to open
its panel inside Configuration. **Back** returns to Devices. Changes in these
panels take effect as you make them. **Apply** saves pending keyboard, mouse, and
touchpad changes.

- **Printers** can discover printers, add a queue by address, pause or resume a
  queue, select the default, print a test page, and manage your jobs. Queue
  changes can prompt for system authorization. Legacy printers need an installed
  CUPS driver.
- **Bluetooth** includes scanning, pairing, connection controls, and battery
  status. Select a paired device to rename it or change its trust setting.
- **Audio devices** controls default outputs and microphones, volume and mute,
  per-app playback routing, and hardware profiles.

Screen configures each active, independent display: resolution, refresh rate,
scale, rotation/flip and position in logical pixels. Its layout preview selects
displays; position shortcuts place one to the right of or below another. Modes
come from the connected display, and scale choices produce whole logical pixels.
Overlapping layouts are rejected. Apply tests the configuration for 20 seconds;
choose Keep changes to save it or Restore previous to undo it. Timeout restores
the previous layout, and a detached recovery helper also handles a shell/helper
exit during the test. Existing disabled and mirrored outputs retain their rules.
Saved overrides for disconnected displays are retained for their next connection.

Clock controls offer Default, nine presets, horizontal/vertical percentages and
Randomize. Randomize chooses a point now and Apply saves it. The complete clock
and date group stays within each monitor's usable area, reserving the panel and
password controls. Desktop placement updates immediately; both lock implementations
use the new placement on the next lock. Default restores the original placement.
The lock clock appears after its saved position is ready, avoiding a brief centered
frame; the password controls remain available while those settings load.
All clock images and date captions use the system timezone, including after a change.

Apply saves changes and keeps the form open; Revert restores saved values. Close and Escape offer Apply,
Discard or Stay when edits are unsaved. Escape first closes a dialog or clears
search. Outside clicks, focus changes and other shell overlays retain the form
and its drafts. Reopening focuses the existing window on its original monitor;
disconnecting that monitor recenters it on an available screen.

Interactive overrides live in versioned, user-owned `settings.json`; Ansible only
initializes it when absent. `preferences.json` remains managed defaults and
`state.json` retains appearance choices. A revision conflict preserves edits and
requires Revert to load the external values. Invalid or unreadable settings
disable Apply until repaired and require unlocking for lock-screen power requests.
Failed system changes roll back without discarding your edits. If Apply is
interrupted or rollback cannot finish, Recover reconciles the saved and system
state before another Apply. Ansible rebuilds generated input and display rules from saved overrides.
See the [window preview](images/desktop-configuration.png) and
[settings architecture and remaining date-format presets](desktop-settings-plan.md).

Put images in `~/Pictures/Wallpapers`, then use Wallpaper in quick settings.
Choose **Rose** or **Material** under **Configuration → General → Color theme**.
The change takes effect immediately. The **Color theme** action in desktop search
opens this setting. Rose starts in light mode and includes a matching dark variant.
The **Light / dark** control switches modes. Set `archsetup_desktop_theme: material`
in inventory to change the managed default. Explicit theme, light/dark and wallpaper
choices are stored in user-owned `state.json` and survive Ansible reruns.
Rose keeps its pink accents with any wallpaper; Material derives an accent from
the wallpaper. Palettes update the shell, Fuzzel, Kitty (new windows), Thunar,
the SwayNC fallback, window borders and both lock screens. Thunar picks up the
updated colors when its process starts. The console login uses rose-toned
accents from the terminal palette. Generated files live in
`theme/`; they are rebuilt from managed base templates and user-owned state. Lua `overrides.lua` beside `hyprland.lua` is also user-owned and loaded last.
Changing defaults should normally happen in inventory rather than managed files.

Desktop search evaluates local arithmetic and copies the result with Enter.
The window overview captures window previews when opened and displays an app
icon while a preview is unavailable.
Launch apps through Super+Space, switch windows through Super+Tab and close
them with Super+Q.

## Ownership and recovery

Managed paths:

- `~/.config/archsetup/`: templates, shell, helpers and shortcut map, except
  `settings.json`, `state.json` and `overrides.lua` which remain user-owned.
- `~/.config/kitty/kitty.conf`: link to the generated managed Kitty theme; the
  previous configuration is retained as `kitty.conf.pre-archsetup`.
- The Thunar theme import in `~/.config/gtk-3.0/gtk.css`.
- The password-store flag in `~/.config/codium-flags.conf` when VSCodium is selected.
- HTTP, HTTPS and HTML keys in `~/.config/mimeapps.list`; other entries are kept.
- `/usr/local/bin/archsetup-session` and
  `/usr/share/wayland-sessions/archsetup.desktop`.
- `/etc/pam.d/archsetup-hyprlock`, a separate PAM service; the existing `hyprlock`
  and `login` PAM files are retained.
- `/etc/greetd/config.toml` and ownership marker when login management is enabled.

Explicit adoption backs up an existing profile to `archsetup.pre-archsetup` once.
Ansible retains timestamped backups of changed Greetd, MIME and template files.
Save the original Greetd backup filename from apply output before rebooting.
To recover, log in on a TTY, restore that backup to `/etc/greetd/config.toml`, and
reboot deliberately. Your original Hyprland files remain available. If Greetd was
newly enabled and TTY login is preferred, use `sudo systemctl disable greetd`
from the recovery TTY before rebooting. Do not stop a display manager from inside
an unsaved desktop session. File backups do not undo a package upgrade; use a
system snapshot for stack rollback.

Lua candidates are parsed before replacing the managed compositor file; invalid
candidates leave the existing file intact.

`verify` performs read-only desktop checks for package presence, required files,
the selected VSCodium keyring backend, compositor parsing and login-manager
enablement. It does not authenticate on your behalf or prove suspend/resume
behavior. Session processes are launched once per
Hyprland instance and cleaned up when the compositor exits. Child services restart after failure with a short delay; errors remain visible
in process logs.

## Preview

![Default desktop](images/desktop-preview.png)

![Animated lock controls (dark preview)](images/desktop-lock-controls.png)

![Hyprlock fallback](images/desktop-lock.png)

![Session menu](images/desktop-session.png)

## Developer validation

The role's [profile file list](../roles/desktop/vars/main.yml) records which files
the installer deploys and which paths verification expects. The preview
renderer uses the same list for the user profile.

With Python, Jinja2, PyYAML and Hyprland available:

```bash
python tests/desktop/test_desktop.py
python tests/desktop/test_settings.py
python tests/desktop/render.py /tmp/archsetup-preview
Hyprland --verify-config --config /tmp/archsetup-preview/hyprland.lua
ansible-playbook playbooks/site.yml --syntax-check
ansible-playbook playbooks/verify.yml --syntax-check
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_QUICK_CONTROLS_STYLE=Basic QML_XHR_ALLOW_FILE_READ=1 \
  /usr/lib/qt6/bin/qmltestrunner -input tests/desktop/qml -o -,txt
```

Use the actual Qt tool `/usr/lib/qt6/bin/qmllint` on Arch. Quickshell supplies the
PanelWindow platform implementation dynamically, so the static linter's
uncreatable-type warning needs a real Wayland runtime check. Offscreen Qt cannot
load PanelWindow and is not a substitute for a compositor test.

In a disposable graphical Arch VM: install the test browser, apply, verify, then
apply again and require `changed=0`. Modify/delete managed files, reapply, and
check repair and another unchanged run. Confirm a subsequent check-mode run has
no changes. Boot through Greetd, test password rejection/acceptance, all shell
surfaces and shortcuts, window previews, hotplug/scaling, portal screen sharing,
manual/idle lock and suspend/resume. Hardware acceptance must cover the real
mouse, DP-2 at 144 Hz and audio devices. Keep validation results distinct from
checks that still require an interactive user.

The bar places the laptop battery percentage at the left edge. Click the date/time
button to open the calendar and time tools below the bar (above it when the bar is
at the bottom). Select Calendar, Todo, Clock, Timer, or Stopwatch using the top
buttons, swipe horizontally across the pages, or scroll horizontally anywhere
in the popup to slide between them. Vertical gestures scroll longer task, clock,
and lap views without changing pages.
The popup holds keyboard focus while open; Escape dismisses it even when the
pointer is outside the popup. Pressing outside the card on any monitor dismisses
it immediately; the transparent backdrop consumes that press.
Click the calendar month/year heading to select a year and then a month;
double-click the heading to return to today. Calendar supports date selection and
daily task checklists. Todo shows pending undated tasks by default; its Completed
button opens the separate completed-task view. Tasks are stored in `tasks.json`
in the desktop profile.

The clock shows the machine's local time/date and UTC+0 side by side in matching
formats, with Unix seconds below them.
Search by city or IANA timezone name; a dropdown below the field updates as you
type. Click a match or use Up/Down and Enter to add an analog clock with hour and
minute hands. Search ignores case and accepts spaces in city names. These use
the system timezone database for daylight-saving and fractional
offsets; selections are saved in `world-clocks.json`. More conversions expands
Unix milliseconds and a selectable Unix timestamp converter.

The centered timer has quiet, borderless arrows above and below each number; click
a number once to type hours, minutes, or seconds, or scroll over that unit to
increase/decrease it. Editing and hover feedback are disabled during a countdown;
pause it to change the remaining duration. It supports pause/resume and sends a desktop
notification when finished. The centered stopwatch supports pause/resume and
laps. Adding laps scrolls the list below the stopwatch without moving its display
or controls. Both continue while the popup is closed; restarting the shell resets them.
