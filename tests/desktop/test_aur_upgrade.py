#!/usr/bin/env python3
"""Exercise the shared AUR build decisions without changing installed packages."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

import yaml

ROLE = Path(__file__).resolve().parents[2] / 'roles/desktop'


class AurUpgradeTests(unittest.TestCase):
    def test_build_only_newer_reviewed_packages_and_recheck_before_install(self):
        ansible = shutil.which('ansible-playbook')
        if not ansible or not shutil.which('vercmp'):
            self.skipTest('ansible-playbook and vercmp are required')

        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            bin_dir = root / 'bin'
            bin_dir.mkdir()
            scripts = {
                'makepkg': '''import os
from pathlib import Path
Path(os.environ['PKGDEST'], 'brave-bin-fixture.pkg.tar.zst').touch()
''',
                'pacman': '''import os
import sys
if sys.argv[1:3] == ['--query', '--file']:
    print('brave-bin ' + os.environ['BUILT_VERSION'])
elif sys.argv[1:] == ['--query', 'brave-bin']:
    print('brave-bin ' + os.environ['CURRENT_VERSION'])
else:
    raise AssertionError(sys.argv)
''',
            }
            for name, script in scripts.items():
                path = bin_dir / name
                path.write_text(f'#!{sys.executable}\n{script}')
                path.chmod(0o755)

            tasks = yaml.safe_load((ROLE / 'tasks/aur-app.yml').read_text())
            work = next(task['block'] for task in tasks if 'always' in task)
            checkout = next(task for task in work if 'ansible.builtin.git' in task)
            checkout.pop('ansible.builtin.git')
            checkout['ansible.builtin.command'] = dict(argv=[sys.executable, '-c',
                'from pathlib import Path; import sys; root = Path(sys.argv[1]); root.mkdir(); '
                '(root / ".SRCINFO").write_text("pkgbase = brave-bin\\npkgver = 1.10\\npkgrel = 2\\nepoch = 1\\npkgname = brave-bin\\n")',
                '{{ desktop_aur_workspace.path }}/source'])
            build = work[-1]['block']
            provision_deps = next(task for task in tasks if 'community.general.pacman' in task)
            for dependency_task in (provision_deps, build[0]):
                dependency_task.pop('community.general.pacman')
                dependency_task['ansible.builtin.debug'] = dict(msg='INSTALL_DEPENDENCIES')
            apply = build[-1]['block']
            apply[0].pop('community.general.pacman')
            apply[0]['ansible.builtin.debug'] = dict(msg='APPLY_REVIEWED_VERSION')
            apply[1]['ansible.builtin.stat']['path'] = str(root / 'brave-browser.desktop')
            (root / 'brave-browser.desktop').touch()

            variables = dict(desktop_aur_app=dict(name='brave-bin', entry='brave-browser.desktop', revision='a' * 40),
                             desktop_aur_build_user=str(os.getuid()), desktop_aur_build_group=str(os.getgid()),
                             ansible_facts=dict(architecture='x86_64'))
            playbook = root / 'aur-upgrade.yml'
            playbook.write_text(yaml.safe_dump([dict(hosts='localhost', gather_facts=False, become=False,
                                                   vars=variables, tasks=tasks)]))
            environment = dict(os.environ, ANSIBLE_HOME=str(root), ANSIBLE_LOCAL_TEMP=str(root / 'tmp'),
                               PATH=str(bin_dir) + os.pathsep + os.environ['PATH'])
            for installed, current, built, check, applies, success in [
                ('', '', '1:1.10-2', False, True, True),
                ('1:1.9-1', '1:1.9-1', '1:1.10-2', False, True, True),
                ('1:1.10-2', '1:1.10-2', '1:1.10-2', False, False, True),
                ('2:1.8-1', '2:1.8-1', '1:1.10-2', False, False, True),
                ('1:1.9-1', '2:1.8-1', '1:1.10-2', False, False, True),
                ('1:1.9-1', '1:1.9-1', '1:1.9-1', False, False, False),
                ('1:1.9-1', '1:1.9-1', '1:1.10-2', True, False, True),
            ]:
                with self.subTest(installed=installed, current=current, built=built, check=check):
                    result = subprocess.run(
                        [ansible, '-i', 'localhost,', '-c', 'local', str(playbook), '-e',
                         f'desktop_aur_installed_version={installed}'] + (['--check'] if check else []),
                        env=dict(environment, CURRENT_VERSION=current, BUILT_VERSION=built),
                        capture_output=True, text=True, timeout=30)
                    output = result.stdout + result.stderr
                    self.assertEqual(result.returncode, 0 if success else 2, output)
                    self.assertEqual('APPLY_REVIEWED_VERSION' in output, applies, output)
                    if check:
                        self.assertIn('The reviewed version is 1:1.10-2', output)


if __name__ == '__main__':
    unittest.main()
