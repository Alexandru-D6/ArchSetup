# ArchSetup

Ansible setup for an installed Arch Linux system: Hyprland, a Quickshell taskbar
and window overview, Brave, VSCodium, notifications, shortcuts, themes, and Hyprlock.
The default Rose theme uses warm white surfaces, blush pink controls and raspberry
accents, with a top bar, rounded windows, system typography and the supplied
sunset wallpaper on the desktop and lock screen. Quick settings offers Light / dark
and a Color theme selector.
Hyprlock uses a centered scalloped clock and
a bottom password toolbar. Desktop animations are disabled by default. The custom desktop shell has no AI
integrations.

For new desktop UI and managed app themes, see the [desktop style guide](docs/desktop-style.md).

## Install the desktop after cloning

Use **check → install → verify** with the same desktop profile for all three
commands. Each covers the base command-line tools and the enabled desktop profile.
`check` previews changes; `install` applies them; `verify` inspects the installed
state. Only bootstrap/install/upgrade install packages.

### 1. Prepare the computer

Start from a bootable Arch Linux installation with internet access, graphics
support for your GPU, and a regular user account with a working password and sudo
access. This project does not partition disks, install Arch, create users, or
install GPU drivers. Run the following commands as the user who will use the desktop.

Open a terminal in your cloned repository:

```bash
cd ArchSetup
./setup.sh bootstrap
./setup.sh upgrade --ask-become-pass
```

`bootstrap` installs missing Ansible prerequisites and required collections. If
sudo is not installed yet, run bootstrap as root, configure sudo access for your
regular user, then return to that user for the remaining steps. `upgrade` performs
a full Arch upgrade; desktop installation does not refresh package databases.

The current desktop configuration targets **Hyprland 0.56.x and 0.57.x**. Installation stops
if the installed compositor is outside those series; a newer series needs project
compatibility work before proceeding.

### 2. Create your machine profile

Create a profile for the currently logged-in regular user:

```bash
cat > inventory/profiles/my-desktop.yml <<EOF
---
archsetup_desktop_enabled: true
archsetup_desktop_user: "$(id -un)"
archsetup_desktop_browser: brave-browser.desktop
archsetup_desktop_install_brave: true
archsetup_desktop_quickshell_package: quickshell
archsetup_desktop_manage_login: true
archsetup_desktop_autologin_locked: true
archsetup_desktop_lock_require_auth_for_power: true
archsetup_desktop_manage_network: true
archsetup_desktop_manage_tailscale: true
archsetup_desktop_reduced_motion: true
archsetup_desktop_monitors:
  - {output: "", mode: preferred, position: auto, scale: auto}
EOF
```

This uses NetworkManager for Wi-Fi, Ethernet and VPN, detects monitors automatically,
installs Brave when missing, and boots to Hyprlock. Ansible installs NetworkManager
before disabling competing managers, imports supported iwd Wi-Fi profiles, and
restores the previous services if reconnection fails. See the
[network migration details](docs/hyprland-desktop.md) for supported profiles and
recovery. Set `archsetup_desktop_manage_network: false` to leave networking untouched.

The supplied input defaults use US keyboard variants, Alt+Shift layout switching,
and flat mouse acceleration. Review [desktop defaults](roles/desktop/defaults/main.yml)
and override `archsetup_desktop_input` in your profile if needed.

**Already using LittleArchy?** Skip profile creation and replace
`my-desktop.yml` with `LittleArchy.yml` in every command below. That profile is for
user `alex` and selects Brave, Godot, automatic monitors, and disabled animations.
Set `archsetup_desktop_install_godot: true` to install Godot in any other desktop
profile, or set it to `false` to skip Godot on LittleArchy.

### 3. Preview changes

```bash
./setup.sh check \
  -e @inventory/profiles/my-desktop.yml --ask-become-pass
```

Review the diff before applying. Check mode predicts package installation; it does
not download/build Brave or VSCodium or start services that have not been installed yet.

If preflight detects an existing **unmanaged** Greetd configuration or ArchSetup
profile, review those files and add `archsetup_desktop_adopt: true` to your machine
profile, then repeat the preview. Adoption backs up existing configuration before
replacing it. A competing display manager needs a separate migration; this role
will not stop your current graphical session.

### 4. Install

```bash
./setup.sh install \
  -e @inventory/profiles/my-desktop.yml --ask-become-pass
```

The installer creates `~/.config/archsetup`, registers the desktop session, and
configures Greetd for the next boot. Your existing `~/.config/hypr` is retained.
Browser web/HTML associations are updated to Brave.

The desktop role also installs Tailscale from Arch's official repository, enables
`tailscaled.service`, and grants the desktop user operator access. Sign in from
**VPN → Tailscale → Sign in** after installation. Sign-in asks for your sudo password
locally and keeps your account as the operator of the new profile. Authentication
stays interactive;
Ansible does not store auth keys or connect the machine to an account.

Kitty uses the desktop theme from shortcuts, the app launcher and command-line
launches, with window/tab close confirmation disabled. The installer links
`~/.config/kitty/kitty.conf` to the managed theme and saves an existing configuration
once as `~/.config/kitty/kitty.conf.pre-archsetup`.

Missing Brave is built from a reviewed, pinned AUR `brave-bin` revision as your
regular user, with source checksum verification, then installed through pacman.
No AUR helper or passwordless sudo is required. The first installation downloads
the browser archive and needs temporary disk space. Existing Brave is retained;
Firefox is not uninstalled.

VSCodium is the default code editor for Super+C, Search Actions and editing shortcut
configuration. Missing VSCodium uses the same reviewed, pinned AUR build workflow
(`vscodium-bin`); existing installations are retained. Override
`archsetup_desktop_code_editor` in your profile to select another installed editor.

Reapplying configuration does not require an upgrade when all desktop/network
dependencies and selected applications are already installed. If new packages or
Brave/VSCodium builds are needed and updates are pending, run
`./setup.sh upgrade --ask-become-pass`, then repeat the preview and installation.
The same check protects the standalone network migration. See
[Arch’s full-upgrade policy](https://wiki.archlinux.org/title/System_maintenance#Partial_upgrades_are_unsupported).

### 5. Verify and reboot

```bash
./setup.sh verify \
  -e @inventory/profiles/my-desktop.yml --ask-become-pass
```

Continue only after verification succeeds. Save your work, note any Greetd backup
path shown during installation, then reboot:

```bash
sudo reboot
```

Greetd starts your Hyprland session in locked mode. **Unlock Hyprlock with your
regular user's password.** Greetd's login prompt is the fallback after logout or
session failure. To require Greetd authentication at boot instead, set
`archsetup_desktop_autologin_locked: false` and reapply.

Password unlock also unlocks your GNOME **Login** keyring when its password
matches your account password. If you have an older keyring with a different
password, change it to match using Passwords and Keys (Seahorse). Installation
preserves existing keyring contents.

### 6. Try the desktop

| Shortcut | Action |
| --- | --- |
| Super+Space | Desktop search and Actions |
| Super+W | Brave |
| Super+C | VSCodium |
| Super+Tab | Window overview; arrows select, Enter focuses |
| Super+I | Configuration window |
| Super+Comma | Quick settings, theme and wallpaper |
| Super+N | Notification history |
| Super+L | Lock the screen |
| Super+Shift+S | Select a region, then save and copy it |
| Super + right mouse drag | Resize a tiled or floating window |
| Super+Alt+Left / Right | Shrink / grow window width |
| Super+Alt+Up / Down | Shrink / grow window height |

You can also resize windows by left-dragging their borders or gaps between tiles.
Hold a resize arrow shortcut to keep adjusting the size.

See the [complete shortcut reference](docs/desktop-shortcuts.md) for all managed bindings,
including app launchers, local OCR/recording, window/workspace controls, shell
toggles, zoom and VM shortcut passthrough. Super+Alt+F1 restores desktop shortcuts
when passthrough is enabled.

Desktop search finds installed apps, open windows, files and folders by name,
and desktop actions. Type an arithmetic expression to get a result you can
copy with Enter. Open **Actions** with Ctrl+3 to see the managed keyboard
shortcuts and search by description, category, or key combination. Escape or
Super+Space closes the panel.

Open **Configuration → General → Taskbar position** to choose **Top** or
**Bottom**, then select **Apply**.

The Power button and session shortcuts open a centered icon grid. The shutdown
shortcut opens it with **Shut down** selected; choose a tile or press Enter to act.
Arrow keys or Tab move between actions, and Escape or a background click cancels.
The grid also offers Lock, Suspend, Log out, Task manager and Restart. Settings
is in the bottom-left corner; the bottom-right BIOS / UEFI shortcut restarts into
firmware settings when the machine supports it.

Super+I and the session menu's Settings tile open **Configuration**. Search finds
individual settings; Ctrl+F focuses search and Enter reveals a result. General
currently offers **Require unlock before shutdown or reboot**, enabled by default.
Apply saves changes for the next lock session; Revert restores saved values.
Closing with unsaved edits offers Apply, Discard or Stay. Choices are stored in
user-owned `settings.json` and survive Ansible reruns. Date/time, clock placement
and keyboard editing are the next stages of the [settings plan](docs/desktop-settings-plan.md).

The session and lock screens use the same 12-point size for ordinary text. The
password field is at the bottom center, 20 pixels above the edge; the clock is
in the middle of the screen. Adjust `archsetup_desktop_control_font_size` in your
profile to change both screens' control text together.

Shutdown and reboot require unlocking first by default: the lock screens hide
their power buttons, and you use the desktop session menu after authentication.
Set `archsetup_desktop_lock_require_auth_for_power: false` in your profile and
reapply to allow confirmed shutdown/reboot directly from either lock screen.
Recording cleanup runs separately from locking, so a pending region selection or
recorder failure cannot prevent the locker from starting.

Check mouse feel, display resolution/refresh rate, audio and Bluetooth. Save your
work before testing suspend. The QEMU test guest has a reproduced virtual GPU
resume hang; physical GPU suspend/resume remains unverified. Automatic Brave
installation still needs an end-to-end package-install test. The boot-to-Hyprlock
flow and keyring-unlock PAM result were exercised in the VM.
See [validation results](docs/desktop-validation.md)
and the [latest implementation state](docs/IMPLEMENTATION-STATE.md).

If the graphical session fails, switch to a TTY with Ctrl+Alt+F3 and log in. Restore
the recorded Greetd configuration backup if needed. See
[ownership and recovery](docs/hyprland-desktop.md#ownership-and-recovery).

## Apply later changes

Update this repository on the target computer, retain your machine profile, then
repeat **check → install → verify** with the same profile on all three commands.
Installation includes desktop dependencies.
Log out and back in to refresh all desktop components; reboot for changes to the
boot login flow. Reapplying an unchanged installation should report `changed=0`.

`./setup.sh upgrade --ask-become-pass` upgrades official packages first, then upgrades
installed Brave and VSCodium to the newer reviewed AUR revisions in this checkout.
Pass the same profile to honor its app toggles and build account. Without a profile,
the invoking regular user builds the apps. Add `--check` to compare versions and preview
the upgrade. User wallpaper/theme choices and `overrides.lua` are retained. See the
[desktop guide](docs/hyprland-desktop.md) for configuration details and feature limits.

## Optional command-line tools

To install the additional command-line tool set without enabling the desktop, run:

```bash
./setup.sh bootstrap
./setup.sh check
./setup.sh install
./setup.sh verify
```

`bootstrap` installs Git, Python, Ansible, and sudo if missing. Because Arch only
supports full upgrades, that initial prerequisite installation uses `pacman -Syu`.
`install` does not refresh package databases or upgrade packages; it only ensures the
declared tools are present. Use `./setup.sh upgrade` separately for a deliberate
full system upgrade. The upgrade command shows Pacman’s output and package version
changes. Supply normal Ansible options after each command, such as
`./setup.sh install --ask-become-pass`.

Run bootstrap as root when sudo is not yet installed. Later commands can run as a
regular sudo-enabled user. The first `install` needs current package metadata; if
pacman cannot install a missing tool because the local metadata is stale, run the
explicit upgrade command and retry.

To change the tool set, edit
[inventory/group_vars/all.yml](inventory/group_vars/all.yml). Removing a name from
the installation list leaves an already installed package in place. To uninstall a
package, add it to `archsetup_cli_packages_absent` and run `./setup.sh install`.
The removal list takes precedence, so adding `zip` there removes it even if it is
also included in the default installation list. Removal uses pacman's normal
dependency checks and preserves modified package configuration as `.pacsave`.


## Disposable Arch VM

Use the official Arch cloud image to test safely in a local QEMU virtual machine.
Install the host dependencies first:

```bash
sudo pacman -S qemu-desktop cloud-image-utils
```

Then create an already-installed Arch VM and connect to it:

```bash
./scripts/vm.sh init
./scripts/vm.sh start
./scripts/vm.sh ssh
```

`init` creates a 30 GB virtual disk by default. It downloads the official image and
its SHA-256 file, verifies the image, creates a local SSH key under `vm/keys/`, and
builds a writable overlay. The VM is available only at `127.0.0.1:2222`; its console is recorded in
`vm/run/console.log`. The `archsetup` VM user has passwordless sudo solely to make
this disposable test environment convenient.

Use `./scripts/vm.sh status`, `console`, and `stop` to manage it. Run
`./scripts/vm.sh reset` to discard the writable VM disk and start again with a
fresh machine. Generated images, disks, keys, and logs are ignored by Git.

Set a different initial size with `ARCHSETUP_VM_DISK_SIZE=40G ./scripts/vm.sh init`.
To expand an existing stopped VM and its root filesystem, use, for example,
`./scripts/vm.sh resize 30G`. QCOW2 is sparse, so the host file grows as the guest
writes data rather than occupying its full virtual capacity immediately.


See the [development plan](docs/development-plan.md) and [desktop project plan](docs/hyprland-project-plan.md) for project scope.
