"""PipeWire's PulseAudio interface for the desktop mixer."""
import json


def level(item):
    channels = [channel['value'] for channel in item.get('volume', {}).values()]
    return round(sum(channels) / max(1, len(channels)) / 65536 * 100)


def devices(items, kind):
    return [dict(id=item['name'], name=item.get('description') or item['name'],
                 muted=item.get('mute', False), volume=level(item))
            for item in items if not (kind == 'sources' and item['name'].endswith('.monitor'))]


def snapshot(command):
    info = json.loads(command('pactl', '-f', 'json', 'info'))
    items = json.loads(command('pactl', '-f', 'json', 'list'))
    outputs = devices(items.get('sinks', []), 'sinks')
    inputs = devices(items.get('sources', []), 'sources')
    playback = []
    for item in items.get('sink_inputs', []):
        props = item.get('properties', {})
        playback.append(dict(id=str(item['index']), name=props.get('application.name') or props.get('media.name') or 'Playback stream',
                             volume=level(item), muted=item.get('mute', False),
                             output=next((sink['name'] for sink in items.get('sinks', []) if sink['index'] == item.get('sink')), '')))
    cards = []
    for item in items.get('cards', []):
        profiles = [dict(id=name, name=profile.get('description') or name)
                    for name, profile in item.get('profiles', {}).items() if profile.get('available') != 'no']
        if profiles:
            cards.append(dict(id=item['name'], name=item.get('properties', {}).get('device.description') or item['name'],
                              profile=item.get('active_profile'), profiles=profiles))
    return dict(outputs=outputs, inputs=inputs, output=info.get('default_sink_name'),
                input=info.get('default_source_name'), playback=playback, cards=cards)


def apply(request, state, command):
    action, value = request.get('action'), request.get('value')
    if not isinstance(value, dict):
        raise ValueError('Select an audio device or application first.')
    kind, identifier, setting = value.get('kind'), value.get('id'), value.get('setting')
    if kind not in ('output', 'input', 'playback', 'card'):
        raise ValueError('Unknown audio device type.')
    group, target = {'output': ('outputs', 'sink'), 'input': ('inputs', 'source'),
                     'playback': ('playback', 'sink-input'), 'card': ('cards', 'card')}[kind]
    item = next((item for item in state[group] if item['id'] == identifier), None)
    if item is None:
        raise ValueError('This audio device or application is no longer available.')
    if action == 'default' and kind in ('output', 'input'):
        args = ('set-default-' + target, identifier)
    elif action == 'volume' and kind != 'card' and type(setting) is int and 0 <= setting <= 100:
        args = ('set-' + target + '-volume', identifier, f'{setting}%')
    elif action == 'mute' and kind != 'card' and type(setting) is bool:
        args = ('set-' + target + '-mute', identifier, '1' if setting else '0')
    elif action == 'route' and kind == 'playback' and any(output['id'] == setting for output in state['outputs']):
        args = ('move-sink-input', identifier, setting)
    elif action == 'profile' and kind == 'card' and any(profile['id'] == setting for profile in item['profiles']):
        args = ('set-card-profile', identifier, setting)
    else:
        raise ValueError('Choose an available audio setting.')
    command('pactl', '--', *args)


def request(payload, command):
    state = snapshot(command)
    if payload.get('action'):
        apply(payload, state, command)
        state = snapshot(command)
    return state
