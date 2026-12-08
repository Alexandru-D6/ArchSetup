"""Validated settings for timezone, input, displays and battery notifications."""
import fcntl
import hashlib
import json
import math
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from datetime import datetime
from zoneinfo import ZoneInfo

import desktop_system as system
import desktop_screens as screens


POWER_FIELD = 'general.lockPowerRequiresAuth'
POWER_START = '# archsetup-lock-power-start\n'
POWER_END = '# archsetup-lock-power-end\n'
TIMEZONE_FIELD = 'general.timezone'
LAYOUTS_FIELD = 'general.keyboard.layouts'
TOUCHPAD_FIELD = 'general.touchpadDisableWhileTyping'
POINTER_OPTIONS = {
    'mouseLeftHanded': ('left_handed', False),
    'mouseNaturalScroll': ('natural_scroll', False),
    'touchpadNaturalScroll': ('touchpad.natural_scroll', True),
    'touchpadTapToClick': ('touchpad.tap_to_click', True),
    'touchpadDisableWhileTyping': ('touchpad.disable_while_typing', True),
}
POINTER_FIELDS = {'general.' + key: key for key in POINTER_OPTIONS}
DESKTOP_FIELD = 'general.clockPlacement.desktop'
LOCK_FIELD = 'general.clockPlacement.lockScreen'
TASKBAR_FIELD = 'general.taskbarPosition'
FIELDS = {POWER_FIELD, TIMEZONE_FIELD, LAYOUTS_FIELD, DESKTOP_FIELD, LOCK_FIELD, TASKBAR_FIELD, screens.FIELD, *POINTER_FIELDS}
NOTIFICATION_DEFAULTS = {'position': 'top-right', 'lowBatteryPercentage': 20,
                         'criticalBatteryPercentage': 10, 'suspendPercentage': 3}
NOTIFICATION_POSITIONS = ('top-left', 'top-center', 'top-right', 'bottom-left', 'bottom-center', 'bottom-right')
NOTIFICATION_FIELDS = {'notifications.' + key: key for key in NOTIFICATION_DEFAULTS}
FIELDS.update(NOTIFICATION_FIELDS)
CLOCK_START = '# archsetup-lock-clock-start\n'
CLOCK_END = '# archsetup-lock-clock-end\n'
GENERATED = ['settings-input.lua', 'settings-screens.lua', 'lock-identity.conf', 'theme/lock-identity.conf']


class SettingsError(ValueError):
    def __init__(self, code, message, fields=None, snapshot=None):
        super().__init__(message)
        self.code = code
        self.fields = fields or {}
        self.snapshot = snapshot


def parse_json(text):
    def unique_object(pairs):
        result = {}
        for key, value in pairs:
            if key in result:
                raise ValueError('Duplicate JSON key: ' + key)
            result[key] = value
        return result
    def invalid_constant(value):
        raise ValueError('Invalid JSON number: ' + value)
    return json.loads(text, object_pairs_hook=unique_object, parse_constant=invalid_constant)


def read_document(path, default=None):
    try:
        document = parse_json(path.read_text())
        if not isinstance(document, dict):
            raise ValueError('Expected a JSON object')
        return document
    except FileNotFoundError:
        if default is not None:
            return default
        raise SettingsError('read', 'Cannot read ' + path.name + '.') from None
    except (OSError, ValueError, UnicodeError):
        raise SettingsError('read', 'Cannot read ' + path.name + '; repair the file before applying settings.') from None


def documents(root):
    preferences = read_document(root / 'preferences.json')
    saved = read_document(root / 'settings.json', {'schemaVersion': 1, 'revision': 0, 'general': {}})
    if (type(saved.get('schemaVersion')) is not int or saved['schemaVersion'] != 1
            or type(saved.get('revision')) is not int or saved['revision'] < 0
            or not isinstance(saved.get('general'), dict)):
        raise SettingsError('schema', 'Unsupported or invalid settings.json; repair the file before applying settings.')
    general = saved['general']
    if 'lockPowerRequiresAuth' in general and type(general['lockPowerRequiresAuth']) is not bool:
        raise SettingsError('validation', 'Require unlock must be enabled or disabled.',
                            {POWER_FIELD: 'Choose enabled or disabled.'})
    if 'taskbarPosition' in general:
        validate_taskbar_position(general['taskbarPosition'])
    positions = general.get('clockPlacement', {})
    if not isinstance(positions, dict):
        raise SettingsError('schema', 'Invalid clock placement in settings.json.')
    for key, value in positions.items():
        if key in ('desktop', 'lockScreen'):
            validate_position(value, 'general.clockPlacement.' + key)
    if 'keyboard' in general:
        if not isinstance(general['keyboard'], dict) or 'layouts' not in general['keyboard']:
            raise SettingsError('schema', 'Invalid keyboard settings in settings.json.')
        validate_layout_shape(general['keyboard']['layouts'])
    for field, key in POINTER_FIELDS.items():
        if key in general:
            validate_pointer_setting(field, general[key])
    if 'screen' in saved:
        try:
            if not isinstance(saved['screen'], dict) or set(saved['screen']) != {'monitors'}:
                raise ValueError('Invalid screen settings in settings.json.')
            screens.shape(saved['screen']['monitors'])
        except ValueError as error:
            raise SettingsError('schema', str(error)) from None
    notification_preferences(preferences, saved)
    return preferences, saved


def notification_preferences(preferences, saved):
    defaults = preferences.get('notifications', {})
    overrides = saved.get('notifications', {})
    if (not isinstance(defaults, dict) or not isinstance(overrides, dict)
            or set(overrides) - NOTIFICATION_DEFAULTS.keys()):
        raise SettingsError('validation', 'Invalid notification settings.')
    values = {**NOTIFICATION_DEFAULTS, **defaults, **overrides}
    if values['position'] not in NOTIFICATION_POSITIONS:
        raise SettingsError('validation', 'Choose a notification position.',
                            {'notifications.position': 'Choose a screen edge position.'})
    percentages = ('suspendPercentage', 'criticalBatteryPercentage', 'lowBatteryPercentage')
    errors = {'notifications.' + key: 'Use a whole percentage between 1 and 100.'
              for key in percentages if type(values[key]) is not int or not 1 <= values[key] <= 100}
    if not errors and not values['suspendPercentage'] < values['criticalBatteryPercentage'] < values['lowBatteryPercentage']:
        errors = {'notifications.' + key: 'Use suspend < critical < low battery.' for key in percentages}
    if errors:
        raise SettingsError('validation', 'Review the battery thresholds.', errors)
    return values


def default_layouts(preferences):
    variants = preferences.get('keyboardVariants', '').split(',')
    return [{'layout': code.strip(), 'variant': variants[index].strip() if index < len(variants) else ''}
            for index, code in enumerate(preferences.get('keyboardLayouts', 'us').split(','))]


def validate_taskbar_position(value):
    if value not in ('top', 'bottom'):
        raise SettingsError('validation', 'Choose where to place the taskbar.',
                            {TASKBAR_FIELD: 'Choose Top or Bottom.'})


def validate_pointer_setting(field, value):
    if type(value) is not bool:
        raise SettingsError('validation', 'Choose enabled or disabled.', {field: 'Choose enabled or disabled.'})


def pointer_overrides(general):
    return {option: general[key] for key, (option, _) in POINTER_OPTIONS.items() if key in general}


def validate_position(value, field):
    if value is not None and (not isinstance(value, dict) or set(value) != {'x', 'y'} or any(
            type(number) not in (int, float) or not math.isfinite(number) or not 0 <= number <= 1
            for number in value.values())):
        raise SettingsError('validation', 'Clock positions must be between 0% and 100%.',
                            {field: 'Use a valid position or Default.'})


def validate_layout_shape(value):
    if (not isinstance(value, list) or not 1 <= len(value) <= system.MAX_LAYOUTS or any(
            not isinstance(item, dict) or set(item) != {'layout', 'variant'} or any(
                not isinstance(text, str) for text in item.values()) for item in value)):
        raise SettingsError('validation', 'Choose between one and four keyboard layouts.',
                            {LAYOUTS_FIELD: 'At least one layout is required; up to four are supported.'})


def validate_layouts(value, preferences):
    validate_layout_shape(value)
    catalog = {item['id']: {variant['id'] for variant in item['variants']} for item in system.keyboard_catalog()}
    pairs = [(item['layout'], item['variant']) for item in value]
    if len(set(pairs)) != len(pairs) or any(layout not in catalog or variant not in catalog[layout] for layout, variant in pairs):
        raise SettingsError('validation', 'Choose installed layouts and their matching variants; remove duplicate pairs.',
                            {LAYOUTS_FIELD: 'Each layout/variant pair must be installed and unique.'})
    try:
        system.layout_names(value, preferences)
    except (OSError, RuntimeError) as error:
        raise SettingsError('validation', str(error), {LAYOUTS_FIELD: str(error)}) from None


def resolve(preferences, saved):
    effective = dict(preferences)
    effective['lockPowerRequiresAuth'] = saved['general'].get(
        'lockPowerRequiresAuth', preferences.get('lockPowerRequiresAuth') is not False)
    layouts = saved['general'].get('keyboard', {}).get('layouts', default_layouts(preferences))
    effective['keyboardLayouts'] = ','.join(item['layout'] for item in layouts)
    effective['keyboardVariants'] = ','.join(item['variant'] for item in layouts)
    for key, (_, default) in POINTER_OPTIONS.items():
        configured = preferences.get(key)
        effective[key] = saved['general'].get(key, configured if type(configured) is bool else default)
    effective['clockPlacement'] = {'desktop': None, 'lockScreen': None, **saved['general'].get('clockPlacement', {})}
    effective['taskbarPosition'] = saved['general'].get('taskbarPosition', 'top')
    effective['notifications'] = notification_preferences(preferences, saved)
    return effective


def effective_preferences(root):
    """A corrupt override must never enable lock-screen power requests."""
    try:
        preferences, saved = documents(root)
        return resolve(preferences, saved)
    except SettingsError:
        return {'lockPowerRequiresAuth': True}


def observed_state():
    return {'timezone': system.timezone_name(), 'keyboard': system.observe_keyboard(), 'screens': screens.observe()}


def snapshot_from(preferences, saved, observed=None):
    observed = observed if observed is not None else observed_state()
    fingerprint = {'timezone': observed['timezone'], 'keyboard': None}
    screen_state = observed.get('screens', {'values': [], 'catalog': [], 'error': ''})
    fingerprint['screens'] = screen_state['values']
    if observed['keyboard']:
        keyboard = observed['keyboard']
        fingerprint['keyboard'] = {key: keyboard[key] for key in ('layout', 'variant', 'file')}
        fingerprint['keyboard']['devices'] = [{key: item.get(key) for key in ('name', 'layout', 'variant')}
                                               for item in keyboard['keyboards']]
    encoded = json.dumps([preferences, saved, fingerprint], sort_keys=True, separators=(',', ':'), allow_nan=False)
    effective = resolve(preferences, saved)
    effective['timezone'] = observed['timezone']
    return {'revision': hashlib.sha256(encoded.encode()).hexdigest(),
            'values': {POWER_FIELD: effective['lockPowerRequiresAuth'], TIMEZONE_FIELD: observed['timezone'],
                       DESKTOP_FIELD: effective['clockPlacement']['desktop'], LOCK_FIELD: effective['clockPlacement']['lockScreen'],
                       TASKBAR_FIELD: effective['taskbarPosition'],
                       **{field: effective[key] for field, key in POINTER_FIELDS.items()},
                       LAYOUTS_FIELD: saved['general'].get('keyboard', {}).get('layouts', default_layouts(preferences)),
                       screens.FIELD: screen_state['values'],
                       **{field: effective['notifications'][key] for field, key in NOTIFICATION_FIELDS.items()}},
            'preferences': effective,
            'runtime': {'inSession': observed['keyboard'] is not None,
                        'screens': screen_state['catalog'], 'screenError': screen_state['error'],
                        'activeLayout': next((item.get('active_keymap', '') for item in (observed['keyboard'] or {}).get('keyboards', []) if item.get('main')), '')}}


def snapshot(root, allow_recovery=False):
    if not allow_recovery and (root / '.settings-recovery.json').exists():
        try:
            with (root / '.settings.lock').open() as guard:
                try:
                    fcntl.flock(guard, fcntl.LOCK_SH | fcntl.LOCK_NB)
                except BlockingIOError:
                    raise SettingsError('busy', 'Settings are being applied. Wait for the current request to finish.') from None
                if (root / '.settings-recovery.json').exists():
                    raise SettingsError('recovery', 'A previous Apply was interrupted. Choose Recover to reconcile the saved and system settings.')
        except FileNotFoundError:
            raise SettingsError('recovery', 'A previous Apply was interrupted. Choose Recover to reconcile the saved and system settings.') from None
    return snapshot_from(*documents(root))


def clock_snapshot(zone=None, now=None):
    zone = zone or system.timezone_name()
    timezone = ZoneInfo(zone)
    now = (now or datetime.now(timezone))
    now = now.replace(tzinfo=timezone) if now.tzinfo is None else now.astimezone(timezone)
    minutes = int(now.utcoffset().total_seconds() / 60)
    return {'timezone': zone, 'timestamp': now.timestamp(), 'iso': now.isoformat(),
            'time': now.strftime('%H:%M'), 'date': now.strftime('%A, %B %-d'), 'shortDate': now.strftime('%-d %b'),
            'utcOffset': 'UTC' + ('+' if minutes >= 0 else '−') + f'{abs(minutes) // 60:02}:{abs(minutes) % 60:02}'}


def catalog():
    return {'timezones': [{'id': zone, 'name': zone.replace('_', ' ')} for zone in system.timezone_catalog()],
            'layouts': system.keyboard_catalog(), 'maxLayouts': system.MAX_LAYOUTS}


def placement_rect(position, width, height, widget_width, widget_height, margins, default):
    left, top, right, bottom = margins
    maximum_x = max(left, width - right - widget_width)
    maximum_y = max(top, height - bottom - widget_height)
    x, y = default if position is None else (left + position['x'] * (maximum_x - left), top + position['y'] * (maximum_y - top))
    return round(min(maximum_x, max(left, x))), round(min(maximum_y, max(top, y)))


def lock_palette(root):
    defaults = {
        'surface': '#21161c', 'raised': '#35242c', 'ink': '#f9e2e8', 'muted': '#d7b9c4',
        'outline': '#a57d8b', 'accent': '#ffb1c8', 'onAccent': '#56122e',
        'primaryContainer': '#653244', 'clockText': '#d091a8', 'tertiary': '#efb6ad',
    }
    try:
        palette = json.loads((root / 'theme/palette.json').read_text())
    except (OSError, ValueError):
        return defaults
    if isinstance(palette, dict):
        defaults.update({key: value for key, value in palette.items() if key in defaults
                         and isinstance(value, str) and re.fullmatch(r'#[0-9a-fA-F]{6}', value)})
    return defaults


def native_clock(root, preferences, monitors):
    """Hyprlock uses bottom-up offsets; monitor dimensions are logical pixels."""
    position = preferences.get('clockPlacement', {}).get('lockScreen')
    blocks = []
    font = preferences.get('font', 'DejaVu Sans')
    points = int(preferences.get('controlFontSize', 12))
    line = math.ceil(points * 4 / 3 * 1.3)
    caption_height = line * 2 + 18
    caption = 12 + caption_height
    colors = {key: value[1:] for key, value in lock_palette(root).items()}
    for monitor in monitors:
        name = monitor.get('name', '')
        if not re.fullmatch(r'[A-Za-z0-9_.:-]+', name):
            continue
        scale = monitor.get('scale', 1)
        width, height = monitor['width'] / scale, monitor['height'] / scale
        if monitor.get('transform', 0) % 2:
            width, height = height, width
        if height - 64 - 140 <= caption + 4 or width <= 32:
            continue
        image_width = max(1, min(250, width * 0.4, height * 0.45, (height - 64 - 140 - caption) * 250 / 260))
        image_height = image_width * 260 / 250
        group_width = min(width - 32, max(image_width, 300))
        group_height = image_height + caption
        left, top = placement_rect(position, width, height, group_width, group_height, (16, 64, 16, 140),
                                   ((width - group_width) / 2, (height - image_height) / 2))
        image_left = left + (group_width - image_width) / 2
        blocks.append(f'''image {{
    monitor = {name}
    path = {root}/theme/lock-clock.png
    size = {round(image_width)}
    rounding = 0
    border_size = 0
    reload_time = 1
    position = {round(image_left)}, {-top}
    halign = left
    valign = top
    zindex = 1
}}
''')
        caption_top = top + image_height + 12
        caption_x = round(left + group_width / 2 - width / 2)
        blocks.append(f'''shape {{
    monitor = {name}
    size = {round(group_width)}, {caption_height}
    color = rgba({colors['raised']}ff)
    rounding = 14
    border_size = 1
    border_color = rgba({colors['outline']}ff)
    position = {caption_x}, {-round(caption_top)}
    halign = center
    valign = top
    zindex = 1
}}
''')
        for text, color, y in [('Locked', colors['ink'], caption_top + 7),
                               (f'cmd[update:1000] "{root}/bin/desktop-settings" date',
                                colors['muted'], caption_top + line + 10)]:
            blocks.append(f'''label {{
    monitor = {name}
    text = {text}
    color = rgba({color}ff)
    font_size = {points}
    font_family = {font}
    position = {caption_x}, {-round(y)}
    halign = center
    valign = top
    zindex = 2
}}
''')
    return ''.join(blocks)


def native_lock_configuration(root, configuration, preferences=None):
    """Build the next session's private lock config from current effective values.

    The launcher snapshots configuration into its private session directory.
    Placement changes take effect on the next lock without restarting a locker.
    """
    if (configuration.count(POWER_START) != 1 or configuration.count(POWER_END) != 1
            or configuration.index(POWER_START) > configuration.index(POWER_END)):
        raise SettingsError('native-config', 'The native lock configuration needs to be reapplied.')
    before, tail = configuration.split(POWER_START)
    _, after = tail.split(POWER_END)
    preferences = preferences if preferences is not None else effective_preferences(root)
    power = ''
    if preferences.get('lockPowerRequiresAuth') is False:
        base = root / 'lock-power.conf'
        themed = root / 'theme/lock-power.conf'
        path = themed if themed.exists() and themed.stat().st_mtime_ns >= base.stat().st_mtime_ns else base
        power = path.read_text()
    configuration = before + POWER_START + power + POWER_END + after
    if preferences.get('clockPlacement', {}).get('lockScreen') is not None:
        if (configuration.count(CLOCK_START) != 1 or configuration.count(CLOCK_END) != 1
                or configuration.index(CLOCK_START) > configuration.index(CLOCK_END)):
            raise SettingsError('native-config', 'Reapply the desktop profile before changing clock placement.')
        try:
            monitors = system.monitors()
            if monitors:
                before, tail = configuration.split(CLOCK_START, 1)
                _, after = tail.split(CLOCK_END, 1)
                configuration = before + CLOCK_START + native_clock(root, preferences, monitors) + CLOCK_END + after
        except (OSError, RuntimeError, ValueError, KeyError, TypeError, ArithmeticError, subprocess.SubprocessError):
            raise SettingsError('native-config', 'Cannot read monitor geometry for custom clock placement.') from None
    # A freshly generated identity file wins over an older themed copy.
    identity = root / 'lock-identity.conf'
    themed_identity = root / 'theme/lock-identity.conf'
    if identity.exists() and (not themed_identity.exists() or identity.stat().st_mtime_ns > themed_identity.stat().st_mtime_ns):
        configuration = configuration.replace(str(themed_identity), str(identity))
    return configuration


def atomic_save(path, document):
    atomic_text(path, json.dumps(document, indent=2, allow_nan=False) + '\n')


def atomic_text(path, content):
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(mode='w', dir=path.parent, prefix='.settings-', delete=False) as stream:
            temporary = Path(stream.name)
            stream.write(content)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temporary, path)
    finally:
        if temporary is not None:
            temporary.unlink(missing_ok=True)


def apply(root, revision, changes):
    if not isinstance(changes, dict) or not changes or set(changes) - FIELDS:
        raise SettingsError('validation', 'The request contains an unsupported setting.')
    if POWER_FIELD in changes and type(changes[POWER_FIELD]) is not bool:
        raise SettingsError('validation', 'Require unlock must be enabled or disabled.',
                            {POWER_FIELD: 'Choose enabled or disabled.'})
    for field in changes.keys() & POINTER_FIELDS.keys():
        validate_pointer_setting(field, changes[field])
    if TASKBAR_FIELD in changes:
        validate_taskbar_position(changes[TASKBAR_FIELD])
    for field in (DESKTOP_FIELD, LOCK_FIELD):
        if field in changes:
            validate_position(changes[field], field)
    if screens.FIELD in changes:
        try:
            screens.shape(changes[screens.FIELD])
        except ValueError as error:
            raise SettingsError('validation', str(error), {screens.FIELD: str(error)}) from None
    if TIMEZONE_FIELD in changes and (not isinstance(changes[TIMEZONE_FIELD], str) or changes[TIMEZONE_FIELD] not in system.timezone_catalog()):
        raise SettingsError('validation', 'Choose an installed timezone.', {TIMEZONE_FIELD: 'Choose a timezone from the installed catalog.'})
    # All writers use this same lock, including separate Configuration processes.
    descriptor = os.open(root / '.settings.lock', os.O_CREAT | os.O_RDWR | os.O_CLOEXEC, 0o600)
    with os.fdopen(descriptor, 'r+') as guard:
        fcntl.flock(guard, fcntl.LOCK_EX)
        preferences, saved = documents(root)
        if (root / '.settings-recovery.json').exists():
            raise SettingsError('recovery', 'A previous Apply was interrupted. Choose Recover before applying more changes.')
        observed = observed_state()
        current = snapshot_from(preferences, saved, observed)
        if revision != current['revision']:
            raise SettingsError('conflict', 'Settings changed elsewhere. Revert to reload the current values.', snapshot=current)
        if all(current['values'][key] == value for key, value in changes.items()):
            return current
        updated = parse_json(json.dumps(saved))
        updated['revision'] += 1
        general = updated['general']
        for field, value in changes.items():
            if field == POWER_FIELD:
                general['lockPowerRequiresAuth'] = value
            elif field == TASKBAR_FIELD:
                general['taskbarPosition'] = value
            elif field in NOTIFICATION_FIELDS:
                updated.setdefault('notifications', {})[NOTIFICATION_FIELDS[field]] = value
            elif field in (DESKTOP_FIELD, LOCK_FIELD):
                general.setdefault('clockPlacement', {})[field.rsplit('.', 1)[1]] = value
            elif field == LAYOUTS_FIELD:
                general['keyboard'] = {'layouts': value}
            elif field in POINTER_FIELDS:
                general[POINTER_FIELDS[field]] = value
            elif field == screens.FIELD:
                try:
                    screens.validate(value, observed['screens'])
                except ValueError as error:
                    raise SettingsError('validation', str(error), {screens.FIELD: str(error)}) from None
                connected = {item['name'] for item in value}
                retained = [item for item in saved.get('screen', {}).get('monitors', []) if item['name'] not in connected]
                updated['screen'] = {'monitors': sorted(retained + value, key=lambda item: item['name'])}
        layouts = general.get('keyboard', {}).get('layouts', default_layouts(preferences))
        validate_layouts(layouts, preferences)
        effective = resolve(preferences, updated)
        # Stage and validate the native configuration before committing. The
        # locker will generate its private copy from the committed values.
        native_lock_configuration(root, (root / 'hyprlock.conf').read_text(), effective)
        keyboard_changed = LAYOUTS_FIELD in changes and changes[LAYOUTS_FIELD] != current['values'][LAYOUTS_FIELD]
        pointer_changes = {POINTER_OPTIONS[key][0]: changes[field] for field, key in POINTER_FIELDS.items()
                           if field in changes and changes[field] != current['values'][field]}
        input_changed = keyboard_changed or bool(pointer_changes)
        timezone = changes.get(TIMEZONE_FIELD, observed['timezone'])
        timezone_changed = timezone != observed['timezone']
        staged = {}
        screen_changed = screens.FIELD in changes and changes[screens.FIELD] != current['values'][screens.FIELD]
        if screen_changed:
            staged['settings-screens.lua'] = screens.text(updated['screen']['monitors'])
            try:
                screens.prepare(root, staged['settings-screens.lua'])
            except (RuntimeError, subprocess.SubprocessError) as error:
                raise SettingsError('system', str(error), {screens.FIELD: str(error)}) from None
        if keyboard_changed and observed['keyboard'] and observed['keyboard']['file']:
            raise SettingsError('system', 'A custom keyboard keymap overrides layout selection. Review your input configuration.')
        if input_changed:
            staged['settings-input.lua'] = system.input_text(general.get('keyboard', {}).get('layouts'), pointer_overrides(general))
            try:
                system.validate_input(root, staged['settings-input.lua'])
            except (RuntimeError, subprocess.SubprocessError) as error:
                fields = {field: str(error) for field in changes if field == LAYOUTS_FIELD or field in POINTER_FIELDS}
                raise SettingsError('system', 'Cannot prepare input configuration: ' + str(error), fields) from None
        if keyboard_changed:
            try:
                staged['lock-identity.conf'] = system.command([sys.executable, str(root / 'bin/lock-visuals'), 'render-identity'],
                                                            input=json.dumps(effective), timeout=10)
                staged['theme/lock-identity.conf'] = themed_lock_text(root, staged['lock-identity.conf'])
            except (RuntimeError, subprocess.SubprocessError) as error:
                raise SettingsError('system', 'Cannot prepare keyboard configuration: ' + str(error), {LAYOUTS_FIELD: str(error)}) from None
        # Check defaults again in case Ansible changed them during staging.
        if snapshot(root)['revision'] != revision:
            raise SettingsError('conflict', 'Settings changed elsewhere. Revert to reload the current values.', snapshot=snapshot(root))
        journal = {'oldSaved': saved, 'newSaved': updated, 'oldTimezone': observed['timezone'], 'newTimezone': timezone,
                   'oldKeyboard': observed['keyboard'], 'oldFiles': {name: (root / name).read_text() if (root / name).exists() else None for name in staged}}
        if screen_changed:
            journal['oldScreens'] = observed['screens']['values']
        external = input_changed or timezone_changed or screen_changed
        if external:
            atomic_save(root / '.settings-recovery.json', journal)
        try:
            if timezone_changed:
                system.set_timezone(timezone)
            if screen_changed:
                screens.start_guard(root)
            for name, content in staged.items():
                (root / name).parent.mkdir(exist_ok=True)
                atomic_text(root / name, content)
            if input_changed:
                system.reload_input(layouts if keyboard_changed else None, observed['keyboard'],
                                    pointer_options=pointer_changes)
            if screen_changed:
                screens.reload(changes[screens.FIELD])
                screens.confirm(root)
            atomic_save(root / 'settings.json', updated)
        except (OSError, RuntimeError, subprocess.SubprocessError) as error:
            failures = rollback(root, journal) if external else []
            if failures:
                raise SettingsError('recovery', 'Apply did not finish. Recovery is required: ' + '; '.join(failures),
                                    snapshot=snapshot(root, allow_recovery=True)) from None
            if external:
                (root / '.settings-recovery.json').unlink(missing_ok=True)
            raise SettingsError('system', 'Changes were not saved. ' + str(error)) from None
        if external:
            (root / '.settings-recovery.json').unlink(missing_ok=True)
        return snapshot(root)


def themed_lock_text(root, text):
    palette_path = root / 'theme/palette.json'
    if not palette_path.exists():
        return text
    palette = read_document(palette_path)
    lines = text.splitlines(keepends=True)
    for index, line in enumerate(lines):
        if re.match(r'\s*(?:color|border_color|inner_color|outer_color)\s*=', line):
            for original, key in [('292332', 'raised'), ('eae0f5', 'ink'), ('45404f', 'outline')]:
                line = line.replace(original, palette.get(key, '#' + original).removeprefix('#'))
            lines[index] = line
    return ''.join(lines)


def rollback(root, journal, interactive=False):
    failures = []
    for name, content in journal['oldFiles'].items():
        try:
            if name not in GENERATED:
                raise ValueError('Invalid recovery output')
            if content is None:
                (root / name).unlink(missing_ok=True)
            else:
                atomic_text(root / name, content)
        except (OSError, ValueError) as error:
            failures.append('Cannot restore ' + name + ': ' + str(error))
    if 'settings-input.lua' in journal['oldFiles'] and system.in_session():
        try:
            old = journal.get('oldKeyboard')
            layouts = None
            if 'lock-identity.conf' in journal['oldFiles']:
                layouts = default_layouts({'keyboardLayouts': old['layout'], 'keyboardVariants': old['variant']}) if old else default_layouts(
                    resolve(*documents(root)))
            system.reload_input(layouts, old)
        except (OSError, RuntimeError, subprocess.SubprocessError) as error:
            failures.append('Cannot restore input configuration: ' + str(error))
    if 'oldScreens' in journal and system.in_session():
        try:
            screens.restore(journal['oldScreens'])
        except (OSError, RuntimeError, ValueError, subprocess.SubprocessError) as error:
            failures.append('Cannot restore screen configuration: ' + str(error))
    if journal['newTimezone'] != journal['oldTimezone']:
        current = system.timezone_name()
        if current == journal['newTimezone']:
            try:
                system.set_timezone(journal['oldTimezone'], interactive=interactive)
            except (OSError, RuntimeError, subprocess.SubprocessError) as error:
                failures.append('Cannot restore timezone (currently ' + system.timezone_name() + '): ' + str(error))
        elif current != journal['oldTimezone']:
            failures.append('The timezone was changed externally to ' + current + '; review it before recovery.')
    return failures


def recover(root):
    descriptor = os.open(root / '.settings.lock', os.O_CREAT | os.O_RDWR | os.O_CLOEXEC, 0o600)
    with os.fdopen(descriptor, 'r+') as guard:
        fcntl.flock(guard, fcntl.LOCK_EX)
        recover_locked(root)
    return snapshot(root)


def recover_locked(root):
    path = root / '.settings-recovery.json'
    if not path.exists():
        return
    journal = read_document(path)
    if (not all(isinstance(journal.get(key), dict) for key in ('oldSaved', 'newSaved', 'oldFiles'))
            or not all(isinstance(journal.get(key), str) for key in ('oldTimezone', 'newTimezone'))
            or set(journal['oldFiles']) - set(GENERATED)
            or any(content is not None and not isinstance(content, str) for content in journal['oldFiles'].values())):
        raise SettingsError('recovery', 'Invalid recovery record; repair .settings-recovery.json before applying settings.')
    old = journal.get('oldKeyboard')
    if 'oldScreens' in journal:
        try:
            screens.shape(journal['oldScreens'])
        except ValueError as error:
            raise SettingsError('recovery', 'Invalid screen recovery record: ' + str(error)) from None
    if old is not None and (not isinstance(old, dict) or not all(isinstance(old.get(key), str) for key in ('layout', 'variant'))
                            or not isinstance(old.get('keyboards'), list)):
        raise SettingsError('recovery', 'Invalid keyboard recovery record.')
    current = documents(root)[1]
    if current == journal['newSaved']:
        pass  # The commit completed before the process was interrupted.
    elif current != journal['oldSaved']:
        raise SettingsError('recovery', 'Saved settings changed after the interrupted Apply. Review the recovery record before proceeding.')
    else:
        failures = rollback(root, journal, interactive=True)
        if failures:
            raise SettingsError('recovery', '; '.join(failures))
    path.unlink()
    (root / '.screen-test.json').unlink(missing_ok=True)
    (root / '.screen-decision.json').unlink(missing_ok=True)


def sync(root):
    descriptor = os.open(root / '.settings.lock', os.O_CREAT | os.O_RDWR | os.O_CLOEXEC, 0o600)
    with os.fdopen(descriptor, 'r+') as guard:
        fcntl.flock(guard, fcntl.LOCK_EX)
        recover_locked(root)
        preferences, saved = documents(root)
        layouts = saved['general'].get('keyboard', {}).get('layouts')
        if layouts is not None:
            validate_layouts(layouts, preferences)
        content = system.input_text(layouts, pointer_overrides(saved['general']))
        path = root / 'settings-input.lua'
        changed = not path.exists() or path.read_text() != content
        if changed:
            system.validate_input(root, content)
            atomic_text(path, content)
        screen_content = screens.text(saved.get('screen', {}).get('monitors', []))
        screen_path = root / 'settings-screens.lua'
        if ('screen' in saved or screen_path.exists()) and (not screen_path.exists() or screen_path.read_text() != screen_content):
            screens.prepare(root, screen_content)
            atomic_text(screen_path, screen_content)
            changed = True
        return changed
