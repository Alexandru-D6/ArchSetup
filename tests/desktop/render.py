#!/usr/bin/env python3
"""Render a sandbox profile without Ansible or target-system changes."""
import json
import shutil
import sys
from pathlib import Path
import jinja2
import yaml

REPO = Path(__file__).resolve().parents[2]
ROLE = REPO / 'roles/desktop'


def render(destination, overrides=None):
    destination = Path(destination).resolve()
    destination.mkdir(parents=True, exist_ok=True)
    defaults = yaml.safe_load((ROLE / 'defaults/main.yml').read_text())
    profile_files = yaml.safe_load((ROLE / 'vars/main.yml').read_text())['desktop_profile_files']
    defaults.update(overrides or {})
    defaults.update(desktop_root=str(destination), role_path=str(ROLE))
    env = jinja2.Environment(loader=jinja2.FileSystemLoader(ROLE / 'templates'),
                             undefined=jinja2.StrictUndefined, keep_trailing_newline=True)
    env.filters['bool'] = lambda value: str(value).lower() in ('true', 'yes', '1', 'on')
    env.filters['to_json'] = json.dumps
    env.filters['from_json'] = json.loads
    env.globals['lookup'] = lambda plugin, path: Path(path).read_text()
    for template in [profile_files['preferences'], *profile_files['templates']]:
        target = destination / template['dest']
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(env.get_template(template['src']).render(defaults))
        target.chmod(int(template['mode'], 8))
    for entry in profile_files['wallpapers'] + profile_files['helpers']:
        target = destination / entry['dest']
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(ROLE / 'files' / entry['src'], target)
        target.chmod(int(entry['mode'], 8))
    for tree in profile_files['trees']:
        source = ROLE / 'files' / tree['src']
        target = destination / tree['dest']
        shutil.copytree(source, target, dirs_exist_ok=True, symlinks=True)
        directory_mode = int(tree['directory_mode'], 8)
        file_mode = int(tree['mode'], 8)
        target.chmod(directory_mode)
        for path in source.rglob('*'):
            if not path.is_symlink():
                (target / path.relative_to(source)).chmod(directory_mode if path.is_dir() else file_mode)
    (destination / '.runtime-validation').mkdir(mode=0o700, exist_ok=True)
    (destination / 'state.json').write_text('{}\n')
    if not (destination / 'settings.json').exists():
        (destination / 'settings.json').write_text('{"schemaVersion":1,"revision":0,"general":{}}\n')
    return destination


if __name__ == '__main__':
    print(render(sys.argv[1]))
