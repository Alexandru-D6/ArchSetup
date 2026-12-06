#!/usr/bin/env python3
"""Exercise the actual Ansible package gates with controlled package records."""
import copy
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
import jinja2
import yaml

ROLE = Path(__file__).resolve().parents[2] / 'roles/desktop'


class PackageMaintenanceTests(unittest.TestCase):
    def setUp(self):
        self.ansible = shutil.which('ansible-playbook')
        if not self.ansible:
            self.skipTest('ansible-playbook is required')
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        (self.root / 'bin').mkdir()
        pacman = self.root / 'bin/pacman'
        pacman.write_text(f'''#!{sys.executable}
import os, sys
from pathlib import Path
if sys.argv[1:] == ['--sync', '--info', 'multilib/steam']:
    sys.exit(int(os.environ['STEAM_REPOSITORY_RC']))
assert sys.argv[1:] == ['-Qu'], sys.argv
Path(os.environ['PACKAGE_QUERY_MARKER']).touch()
print(os.environ['PACKAGE_UPGRADES'], end='')
sys.exit(int(os.environ['PACKAGE_QUERY_RC']))
''')
        pacman.chmod(0o755)
        self.variables = {
            'ansible_facts': {'packages': {name: [{}] for name in ['desktop', 'login', 'network']}},
            'archsetup_cli_packages': [],
            'archsetup_desktop_packages': ['desktop'],
            'archsetup_desktop_login_packages': ['login'],
            'archsetup_desktop_network_packages': ['network'],
            'archsetup_desktop_manage_login': True,
            'archsetup_desktop_manage_network': True,
            'archsetup_desktop_browser': 'brave-browser.desktop',
            'archsetup_desktop_code_editor': 'codium.desktop',
            'archsetup_desktop_install_brave': True,
            'archsetup_desktop_install_vscodium': True,
            'archsetup_desktop_install_godot': False,
            'archsetup_desktop_install_steam': False,
            'desktop_browser_entries': {'results': [{'stat': {'exists': True}}]},
            'desktop_code_editor_entries': {'results': [{'stat': {'exists': True}}]},
        }

    def run_gate(self, filename, variables, pending=True, query_rc=None, check=False, steam_repository_rc=1):
        tasks = []
        for original in yaml.safe_load((ROLE / 'tasks' / filename).read_text()):
            task = copy.deepcopy(original)
            if 'ansible.builtin.package_facts' in task or task.get('ansible.builtin.import_tasks') == 'account.yml':
                continue  # Use fixture package records and isolate maintenance from account selection.
            if 'ansible.builtin.import_tasks' in task:
                task['ansible.builtin.import_tasks'] = str(ROLE / 'tasks' / task['ansible.builtin.import_tasks'])
            if 'community.general.pacman' in task:
                package = task.pop('community.general.pacman')
                task['ansible.builtin.debug'] = {'msg': {
                    'marker': 'PACKAGE_INSTALL_REQUESTED', 'packages': package['name']}}
                tasks.append(task)
                break  # Stop before compositor checks or network service changes.
            tasks.append(task)
        marker = self.root / 'queried'
        marker.unlink(missing_ok=True)
        result = self.run_tasks(tasks, variables, check=check, STEAM_REPOSITORY_RC=str(steam_repository_rc),
                                PACKAGE_QUERY_MARKER=str(marker), PACKAGE_UPGRADES='other 1 -> 2\n' if pending else '',
                                PACKAGE_QUERY_RC=str(query_rc if query_rc is not None else 0 if pending else 1))
        return result, marker.exists()

    def run_tasks(self, tasks, variables, check=False, **environment_variables):
        playbook = self.root / 'gate.yml'
        playbook.write_text(yaml.safe_dump([dict(hosts='localhost', gather_facts=False, become=False,
                                               vars=variables, tasks=tasks)]))
        environment = dict(os.environ, ANSIBLE_HOME=str(self.root), ANSIBLE_LOCAL_TEMP=str(self.root / 'tmp'),
                           PATH=str(self.root / 'bin') + os.pathsep + os.environ['PATH'], **environment_variables)
        return subprocess.run([self.ansible, '-i', 'localhost,', '-c', 'local', str(playbook)]
                              + (['--check'] if check else []), env=environment,
                              capture_output=True, text=True, timeout=30)

    def test_desktop_gate_covers_reapplication_missing_dependencies_and_aur_builds(self):
        cases = ['installed', 'missing', 'login_opt_out', 'network_opt_out', 'missing_brave', 'missing_codium', 'clean_install']
        for case in cases:
            for check in [False, True]:
                with self.subTest(case=case, check=check):
                    variables = copy.deepcopy(self.variables)
                    if case in ('missing', 'clean_install'):
                        del variables['ansible_facts']['packages']['desktop']
                    if case == 'login_opt_out':
                        del variables['ansible_facts']['packages']['login']
                        variables['archsetup_desktop_manage_login'] = False
                    if case == 'network_opt_out':
                        del variables['ansible_facts']['packages']['network']
                        variables['archsetup_desktop_manage_network'] = False
                    if case == 'missing_brave':
                        variables['desktop_browser_entries']['results'][0]['stat']['exists'] = False
                    if case == 'missing_codium':
                        variables['desktop_code_editor_entries']['results'][0]['stat']['exists'] = False
                    result, queried = self.run_gate('packages.yml', variables, pending=case != 'clean_install', check=check)
                    blocked = case in ('missing', 'missing_brave', 'missing_codium')
                    self.assertEqual(result.returncode, 2 if blocked else 0, result.stdout + result.stderr)
                    self.assertEqual(queried, blocked or case == 'clean_install')
                    self.assertEqual('PACKAGE_INSTALL_REQUESTED' in result.stdout, case == 'clean_install')
                    if blocked:
                        self.assertIn('./setup.sh upgrade --ask-become-pass', result.stdout)

    def test_desktop_batches_missing_cli_and_desktop_packages(self):
        variables = copy.deepcopy(self.variables)
        variables['archsetup_cli_packages'] = ['cli', 'desktop']
        variables['archsetup_bundled_apps'] = ['bundled-app', 'cli']
        del variables['ansible_facts']['packages']['desktop']

        for check in [False, True]:
            with self.subTest(check=check):
                result, queried = self.run_gate('packages.yml', variables, pending=False, check=check)
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertTrue(queried)
                self.assertEqual(result.stdout.count('PACKAGE_INSTALL_REQUESTED'), 1)
                self.assertRegex(result.stdout, r'"packages":\s*\[\s*"bundled-app",\s*"cli",\s*"desktop"\s*\]')

        variables['ansible_facts']['packages']['desktop'] = [{}]
        result, queried = self.run_gate('packages.yml', variables, pending=True)
        self.assertEqual(result.returncode, 2, result.stdout + result.stderr)
        self.assertTrue(queried)
        self.assertNotIn('PACKAGE_INSTALL_REQUESTED', result.stdout)

        variables['ansible_facts']['packages']['cli'] = [{}]
        variables['ansible_facts']['packages']['bundled-app'] = [{}]
        result, queried = self.run_gate('packages.yml', variables, pending=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertFalse(queried)
        self.assertNotIn('PACKAGE_INSTALL_REQUESTED', result.stdout)

    def test_standalone_network_installation_uses_the_same_guard(self):
        for installed, pending in [(True, True), (False, True), (False, False)]:
            for check in [False, True]:
                with self.subTest(installed=installed, pending=pending, check=check):
                    variables = copy.deepcopy(self.variables)
                    if not installed:
                        del variables['ansible_facts']['packages']['network']
                    result, queried = self.run_gate('network.yml', variables, pending=pending, check=check)
                    self.assertEqual(result.returncode, 2 if pending and not installed else 0, result.stdout + result.stderr)
                    self.assertEqual(queried, not installed)
                    self.assertEqual('PACKAGE_INSTALL_REQUESTED' in result.stdout, not installed and not pending)

    def test_default_desktop_installs_missing_tailscale_and_reapplication_skips_it(self):
        defaults = yaml.safe_load((ROLE / 'defaults/main.yml').read_text())
        variables = dict(defaults, **copy.deepcopy(self.variables))
        variables['archsetup_desktop_packages'] = defaults['archsetup_desktop_packages']
        packages = [jinja2.Template(name).render(variables) for name in variables['archsetup_desktop_packages']]
        for installed, pending in [(False, True), (False, False), (True, True)]:
            for check in [False, True]:
                with self.subTest(installed=installed, pending=pending, check=check):
                    variables['ansible_facts']['packages'] = {name: [{}] for name in packages + ['login', 'network']}
                    if not installed:
                        variables['ansible_facts']['packages'].pop('tailscale', None)
                    result, queried = self.run_gate('packages.yml', variables, pending=pending, check=check)
                    blocked = pending and not installed
                    self.assertEqual(result.returncode, 2 if blocked else 0, result.stdout + result.stderr)
                    self.assertEqual(queried, not installed)
                    installing = not installed and not pending
                    self.assertEqual('PACKAGE_INSTALL_REQUESTED' in result.stdout, installing)
                    if installing:
                        self.assertIn('"tailscale"', result.stdout)

    def test_godot_is_optional_and_enabled_by_littlearchy(self):
        defaults = yaml.safe_load((ROLE / 'defaults/main.yml').read_text())
        littlearchy = yaml.safe_load((ROLE.parents[1] / 'inventory/profiles/LittleArchy.yml').read_text())
        self.assertIs(defaults['archsetup_desktop_install_godot'], False)
        self.assertIs(littlearchy['archsetup_desktop_install_godot'], True)
        for enabled, installed, pending in [(False, False, True), (True, False, False),
                                            (True, False, True), (True, True, True)]:
            with self.subTest(enabled=enabled, installed=installed, pending=pending):
                variables = copy.deepcopy(self.variables)
                variables['archsetup_desktop_install_godot'] = enabled
                if installed:
                    variables['ansible_facts']['packages']['godot'] = [{}]
                result, queried = self.run_gate('packages.yml', variables, pending=pending, check=True)
                missing = enabled and not installed
                self.assertEqual(result.returncode, 2 if missing and pending else 0, result.stdout + result.stderr)
                self.assertEqual(queried, missing)
                installing = missing and not pending
                self.assertEqual('PACKAGE_INSTALL_REQUESTED' in result.stdout, installing)
                if installing:
                    self.assertIn('"godot"', result.stdout)

    def test_package_query_errors_stop_installation(self):
        variables = copy.deepcopy(self.variables)
        del variables['ansible_facts']['packages']['desktop']
        result, queried = self.run_gate('packages.yml', variables, pending=False, query_rc=2)
        self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertTrue(queried)
        self.assertNotIn('PACKAGE_INSTALL_REQUESTED', result.stdout)

    def test_missing_steam_requires_multilib_and_uses_the_package_maintenance_gate(self):
        defaults = yaml.safe_load((ROLE / 'defaults/main.yml').read_text())
        self.assertIs(defaults['archsetup_desktop_install_steam'], True)
        variables = copy.deepcopy(self.variables)
        variables['archsetup_desktop_install_steam'] = True
        variables['archsetup_desktop_steam_graphics_packages'] = ['lib32-mesa', 'lib32-vulkan-radeon', 'vulkan-radeon']
        variables['ansible_facts']['packages']['vulkan-radeon'] = [{}]

        for repository_rc, pending in [(1, False), (0, True), (0, False)]:
            with self.subTest(repository_rc=repository_rc, pending=pending):
                result, queried = self.run_gate('packages.yml', variables, pending=pending, check=True,
                                                steam_repository_rc=repository_rc)
                installing = repository_rc == 0 and not pending
                self.assertEqual(result.returncode, 0 if installing else 2, result.stdout + result.stderr)
                self.assertEqual(queried, repository_rc == 0)
                self.assertEqual('PACKAGE_INSTALL_REQUESTED' in result.stdout, installing)
                if installing:
                    self.assertRegex(result.stdout, r'"packages":\s*\[\s*"lib32-mesa",\s*"lib32-vulkan-radeon",\s*"steam"\s*\]')
                else:
                    self.assertIn('./setup.sh upgrade --ask-become-pass', result.stdout)

        variables['ansible_facts']['packages']['steam'] = [{}]
        result, queried = self.run_gate('packages.yml', variables, check=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertFalse(queried)
        self.assertNotIn('PACKAGE_INSTALL_REQUESTED', result.stdout)

    def test_steam_uses_matching_graphics_packages_on_a_hybrid_system(self):
        tasks = yaml.safe_load((ROLE / 'tasks/steam-packages.yml').read_text())
        drm = self.root / 'drm'
        for index, driver in enumerate(['i915', 'xe', 'nvidia'], start=128):
            device = drm / f'renderD{index}' / 'device'
            device.mkdir(parents=True)
            (device / 'driver').symlink_to(f'/sys/bus/pci/drivers/{driver}')
        detector = next(task for task in tasks if 'ansible.builtin.shell' in task)
        detector['ansible.builtin.shell'] = detector['ansible.builtin.shell'].replace('/sys/class/drm', str(drm))
        tasks.append({'ansible.builtin.assert': {'that': 'desktop_missing_packages == expected_packages'}})
        variables = {
            'ansible_facts': {'packages': {'nvidia-utils': [{}]}},
            'archsetup_desktop_steam_graphics_packages': None,
            'desktop_missing_packages': ['steam'],
            'expected_packages': ['lib32-mesa', 'lib32-nvidia-utils', 'lib32-vulkan-intel', 'steam', 'vulkan-intel'],
        }
        result = self.run_tasks(tasks, variables, check=True, STEAM_REPOSITORY_RC='0')
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_steam_repository_setup_is_idempotent_and_preserves_existing_mirrors(self):
        pacman_conf = shutil.which('pacman-conf')
        if not pacman_conf:
            self.skipTest('pacman-conf is required')
        config = self.root / 'pacman.conf'
        mirrorlist = self.root / 'mirrorlist'
        mirrorlist.write_text('Server = https://example.invalid/$repo/os/$arch\n')
        original = f'[options]\nArchitecture = auto\n[core]\nInclude = {mirrorlist}\n\n#[multilib]\n#Include = {mirrorlist}\n'
        config.write_text(original)
        tasks = yaml.safe_load((ROLE / 'tasks/steam-repository.yml').read_text())
        reader, writer = tasks[0]['block']
        reader['ansible.builtin.command'] = {'argv': [pacman_conf, '--config', str(config), '--repo-list']}
        writer['ansible.builtin.blockinfile']['path'] = str(config)
        writer['ansible.builtin.blockinfile']['block'] = writer['ansible.builtin.blockinfile']['block'].replace(
            '/etc/pacman.d/mirrorlist', str(mirrorlist))

        for enabled, check, changed in [(False, False, 0), (True, True, 1), (True, False, 1), (True, False, 0)]:
            with self.subTest(enabled=enabled, check=check, changed=changed):
                result = self.run_tasks(tasks, {'archsetup_desktop_install_steam': enabled}, check=check)
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertIn(f'changed={changed}', result.stdout)
                if check or not enabled:
                    self.assertEqual(config.read_text(), original)
                else:
                    self.assertEqual(config.read_text().count('\n[multilib]\n'), 1)

        custom = original + '\n[multilib]\nServer = https://example.invalid/custom\n'
        config.write_text(custom)
        result = self.run_tasks(tasks, {'archsetup_desktop_install_steam': True})
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(config.read_text(), custom)


if __name__ == '__main__': unittest.main()
