#!/usr/bin/env python3
"""Check source isolation and temporary-home migrations without hooks or secrets."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import tomllib
import unittest

REPO = Path(__file__).resolve().parents[2]
PROFILES = ('arch-desktop', 'debian-server', 'devpod', 'devpod-slim', 'macos-work')
INSTRUCTION_LINKS = {
    '.codex/AGENTS.md': '.agents/AGENTS.md',
    '.codex/PROSE.md': '.agents/PROSE.md',
    '.claude/PROSE.md': '.agents/PROSE.md',
    '.config/opencode/AGENTS.md': '.agents/AGENTS.md',
    '.gemini/config/AGENTS.md': '.agents/AGENTS.md',
}
for skill in ('delegation', 'handoff', 'principal-review', 'test-skeptic'):
    for client in ('.claude', '.gemini/config'):
        INSTRUCTION_LINKS[f'{client}/skills/{skill}/SKILL.md'] = f'.agents/skills/{skill}/SKILL.md'
INSTRUCTION_FILES = {'.claude/CLAUDE.md', *INSTRUCTION_LINKS.values()}
CLIENT_DIRS = ('.claude', '.codex', '.config/opencode', '.gemini/config')


class SourceRootTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory(prefix='dotfiles-source-root-')
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.source = self.root / 'repo'
        self.source.mkdir()
        shutil.copytree(REPO / 'home', self.source / 'home', symlinks=True)
        # Fixtures must never depend on the user's private decryption key.
        for encrypted in (self.source / 'home').rglob('encrypted_*.age'):
            encrypted.unlink()
        shutil.copytree(REPO / 'scripts', self.source / 'scripts', symlinks=True)
        shutil.copy2(REPO / '.chezmoiroot', self.source)
        self.config = self.root / 'config.toml'
        self.config.write_text('')
        self.dest = self.root / 'destination'
        self.dest.mkdir()
        # Arch renders also run on CI without Omarchy installed.
        self.entry = self.dest / '.config/hypr/hyprland.lua'
        self.entry.parent.mkdir(parents=True)
        self.stock = self.root / 'config/hypr/hyprland.lua'
        self.stock.parent.mkdir(parents=True)
        self.stock.write_text('require("hypr.monitors")\nrequire("default.hypr.toggles")\n')

    def chezmoi(self, *args, profile='debian-server', overrides=None):
        command = [
            'chezmoi', '--source', str(self.source), '--destination', str(self.dest),
            '--config', str(self.config), '--persistent-state', str(self.root / 'state.db'),
            '--cache', str(self.root / 'cache'), '--no-tty',
        ]
        if overrides:
            command += ['--override-data', json.dumps(overrides)]
        result = subprocess.run(command + list(args), check=True, capture_output=True,
                                text=True, env=os.environ | {'DOTFILES_PROFILE': profile,
                                                       'OMARCHY_PATH': str(self.root)})
        return result.stdout

    def test_worktree_data_and_templates_are_outside_source(self):
        self.chezmoi('init')
        template = '{{ .profiles | toJson }}'
        expected = self.chezmoi('execute-template', template)
        for directory in ('.claude/worktrees/probe', '.worktrees/probe'):
            nested = self.source / directory
            (nested / '.chezmoidata').mkdir(parents=True)
            (nested / '.chezmoidata/profiles.yaml').write_text('profiles: poisoned\n')
            (nested / '.chezmoitemplates').mkdir()
            (nested / '.chezmoitemplates/broken').write_text('{{ invalid template }}')
        self.assertEqual(self.chezmoi('execute-template', template), expected)
        self.assertEqual(self.chezmoi('source-path').strip(), str(self.source / 'home'))

    def test_tracked_secrets_use_two_hybrid_recipients(self):
        for path in (REPO / 'home').rglob('encrypted_*.age'):
            with self.subTest(path=path):
                header = subprocess.check_output(['age-inspect', '--json', path])
                self.assertEqual(json.loads(header)['stanza_types'], ['mlkem768x25519'] * 2)

    def test_secret_helpers_only_process_home(self):
        keys = []
        for name in ('.age-public-key', '.age-public-key-work'):
            key = subprocess.run(['age-keygen', '-pq'], capture_output=True, text=True,
                                 check=True).stdout
            recipient = subprocess.run(['age-keygen', '-y'], input=key, capture_output=True,
                                       text=True, check=True).stdout
            (self.source / 'home' / name).write_text(recipient)
            keys.append(key)
        plaintext = self.source / 'home/decrypted_probe'
        plaintext.write_text('round-trip fixture\n')
        nested = self.source / '.claude/worktrees/probe'
        nested.mkdir(parents=True)
        (nested / 'decrypted_probe').write_text('must stay outside the scan\n')
        (nested / 'encrypted_invalid.age').write_text('not ciphertext\n')
        subprocess.run(['bash', str(self.source / 'scripts/encrypt-secrets.sh')],
                       capture_output=True, check=True)
        self.assertTrue((self.source / 'home/encrypted_probe.age').exists())
        self.assertFalse((nested / 'encrypted_probe.age').exists())
        for key in keys:
            plaintext.unlink()
            subprocess.run(['bash', str(self.source / 'scripts/decrypt-secrets.sh')],
                           capture_output=True, check=True, env=os.environ | {'AGE_KEY': key})
            self.assertEqual(plaintext.read_text(), 'round-trip fixture\n')
        self.assertFalse((nested / 'decrypted_invalid').exists())

    def test_all_profiles_render_and_scripts_find_libraries(self):
        for profile in PROFILES:
            with self.subTest(profile=profile):
                self.config.write_text('')
                self.chezmoi('init', profile=profile)
                # Keep secrets and external repositories out of this local render test.
                overrides = {'profiles': {profile: {'decrypt': False, 'backup': False}}}
                if profile == 'macos-work':
                    overrides['chezmoi'] = {'os': 'darwin'}
                targets = json.loads(self.chezmoi('dump', '--exclude', 'externals',
                                                '--format', 'json', overrides=overrides))
                self.assertIn('.config/fish/config.fish', targets)
                skill = '.agents/skills/handoff/'
                brief = targets[skill + 'SKILL.md']['contents']
                work = profile in ('macos-work', 'devpod', 'devpod-slim')
                self.assertEqual('hindsight' in brief.lower(), not work)
                for name in INSTRUCTION_FILES:
                    self.assertEqual(targets[name]['type'], 'file')
                self.assertIn('~/.agents/PROSE.md', targets['.agents/AGENTS.md']['contents'])
                wrapper = targets['.claude/CLAUDE.md']['contents']
                self.assertTrue(wrapper.startswith('@../.agents/AGENTS.md\n'))
                self.assertIn('~/.claude/projects/*/*.jsonl', wrapper)
                for name, target in INSTRUCTION_LINKS.items():
                    self.assertEqual(targets[name]['type'], 'symlink')
                    self.assertEqual(targets[name]['linkname'], os.path.relpath(target, Path(name).parent))
                if profile == 'arch-desktop':
                    entry = targets['.config/scopebuddy/gamemode.conf']
                    self.assertEqual(entry['type'], 'symlink')
                    self.assertEqual(entry['linkname'], 'scb.conf')
                for name in ('.local/bin/hypr-monitor-scale',
                             '.config/hypr/hlsovpp.lua',
                             '.config/hypr/omacontrol.lua',
                             '.local/bin/punktfunk-restore-audio',
                             '.config/punktfunk/hooks.json',
                             '.config/systemd/user/punktfunk-host.service.d/steam-controller.conf'):
                    self.assertEqual(name in targets, profile == 'arch-desktop')
                # ~/.devpod is devpod platform state on the pod; only the Mac writes there.
                devpod_paths = {name for name in targets if name.split('/')[0] == '.devpod'}
                self.assertEqual(devpod_paths, {'.devpod', '.devpod/personal.devpod.yaml'}
                                 if profile == 'macos-work' else set())
                self.assertEqual(targets['03-setup-gitconfig.sh']['condition'], 'always')
                installer = targets['49-install-omarchy-plugins.sh']['contents']
                if profile != 'arch-desktop':
                    self.assertEqual(installer.strip(), '#!/usr/bin/env bash\nexit 0')
                self.assertFalse({'scripts', 'tests', 'README.md', 'home'} & targets.keys())
                for entry in targets.values():
                    if entry['type'] != 'script':
                        continue
                    content = entry['contents']
                    subprocess.run(['bash', '-n'], input=content, text=True, check=True)
                    for line in content.splitlines():
                        if line.startswith('source ') and 'scripts/lib/' in line:
                            subprocess.run(['bash', '-eu', '-c', line], check=True,
                                           env=os.environ | {
                                               'CHEZMOI_SOURCE_DIR': str(self.source / 'home')})
                fragments = '.config/mise/conf.d/'
                lock = '.config/mise/mise.lock'
                pod = profile in ('devpod', 'devpod-slim')
                self.assertNotIn('.config/mise/config.toml', targets)
                self.assertEqual(lock in targets, pod)
                self.assertEqual(fragments + '20-toolchains.toml' in targets,
                                 profile in ('arch-desktop', 'macos-work'))
                if pod or profile == 'debian-server':
                    tools = tomllib.loads(targets[fragments + '30-tools.toml']['contents'])['tools']
                    self.assertIn('aqua:BurntSushi/ripgrep', tools)
                if pod:
                    self.assertIn('github:fish-shell/fish-shell', tools)
                    self.assertNotIn(fragments + '40-packages.toml', targets)
                    path = self.dest / lock
                    path.parent.mkdir(parents=True, exist_ok=True)
                    self.chezmoi('apply', '--force', str(path), profile=profile)
                    self.assertLessEqual(tools.keys(), tomllib.loads(path.read_text())['tools'].keys())
                    path.write_text('# personal lock\n')
                    self.chezmoi('apply', '--force', str(path), profile=profile)
                    self.assertEqual(path.read_text(), '# personal lock\n')
                    path.unlink()
                else:
                    config = tomllib.loads(targets[fragments + '40-packages.toml']['contents'])
                    packages = config['bootstrap']['packages']
                    manager = {'arch-desktop': 'pacman', 'macos-work': 'brew', 'debian-server': 'apt'}[profile]
                    self.assertIn(manager + ':fish', packages)

    def test_instruction_migration(self):
        self.chezmoi('init')
        names = (*sorted(INSTRUCTION_FILES), *INSTRUCTION_LINKS)
        paths = [str(self.dest / name) for name in names]
        for existing in (False, True):
            with self.subTest(existing=existing):
                for name in names:
                    path = self.dest / name
                    path.unlink(missing_ok=True)
                    if existing:
                        path.parent.mkdir(parents=True, exist_ok=True)
                        path.write_text('previous managed instructions\n')
                for directory in CLIENT_DIRS:
                    sentinel = self.dest / directory / 'unmanaged'
                    sentinel.parent.mkdir(parents=True, exist_ok=True)
                    sentinel.write_text('preserve me\n')
                self.chezmoi('apply', '--parent-dirs', '--force',
                             '--exclude', 'scripts,externals', *paths)
                for name, target in INSTRUCTION_LINKS.items():
                    path = self.dest / name
                    self.assertTrue(path.is_symlink())
                    self.assertTrue(path.samefile(self.dest / target), name)
                for directory in CLIENT_DIRS:
                    self.assertEqual((self.dest / directory / 'unmanaged').read_text(),
                                     'preserve me\n')
                self.chezmoi('apply', '--exclude', 'scripts,externals', *paths)
                self.assertEqual(self.chezmoi('diff', '--exclude', 'scripts,externals',
                                             *paths), '')

    def test_repository_skill_shares_canonical_directory(self):
        skill = REPO / '.claude/skills/add-package'
        self.assertTrue(skill.is_symlink())
        self.assertEqual(skill.resolve(), REPO / '.agents/skills/add-package')
        self.assertTrue((skill / 'SKILL.md').is_file())

    def test_hyprland_migrates_imports_only_with_unambiguous_order(self):
        self.chezmoi('init', profile='arch-desktop')
        monitors = 'require("hypr.monitors")\n'
        toggles = "require('default.hypr.toggles') -- display panel\n"
        setup = ('require("hypr.windows")\n'
                 'launch_policy = require("hypr.launch_policy").setup()\n')
        panels = 'require("hypr.hlsovpp")\nrequire("hypr.omacontrol")\n'
        upstream = 'if enabled then\n\nrequire("hypr.looknfeel")\nend\n'
        snippet = self.source / 'home/dot_config/hypr/.hyprland.lua'
        block = snippet.read_text()
        self.assertLess(block.index('require("hypr.windows")'), block.index('launch_policy ='))
        self.stock.write_text(monitors + upstream + toggles)
        self.chezmoi('apply', str(self.entry))
        self.assertEqual(self.entry.read_text(), monitors + upstream + block + toggles)

        # Replace the block, then migrate a pre-block file with overlapping Lua lines.
        block = '-- BEGIN dotfiles\nif enabled then\n\nlocal nested = {{ 1, 2 }}\nend\n-- END dotfiles\n'
        snippet.write_text(block)
        self.chezmoi('apply', str(self.entry))
        self.assertEqual(self.entry.read_text(), monitors + upstream + block + toggles)
        self.entry.write_text(monitors + upstream + panels + toggles + setup)
        for _ in range(2):
            self.chezmoi('apply', str(self.entry))
            self.assertEqual(self.entry.read_text(), monitors + upstream + block + toggles)
        for invalid in (monitors, monitors + toggles * 2, toggles + monitors):
            self.entry.write_text(invalid)
            with self.assertRaises(subprocess.CalledProcessError):
                self.chezmoi('apply', '--force', str(self.entry))
            self.assertEqual(self.entry.read_text(), invalid)

    def test_hyprland_preserves_panel_edits(self):
        self.chezmoi('init', profile='arch-desktop')
        hypr = self.entry.parent
        panels = [hypr / name for name in ('omacontrol.lua', 'hlsovpp.lua')]
        self.chezmoi('apply', *map(str, panels))
        for panel in panels:
            self.assertTrue(panel.read_text())
            panel.write_text('-- panel edit\n')
        self.chezmoi('apply', '--force', *map(str, panels))
        for panel in panels:
            self.assertEqual(panel.read_text(), '-- panel edit\n')

    def test_punktfunk_requires_gaming_even_on_omarchy(self):
        self.chezmoi('init', profile='arch-desktop')
        overrides = {'profiles': {'arch-desktop': {
            'tags': ['core', 'ui'], 'decrypt': False, 'backup': False}}}
        targets = json.loads(self.chezmoi('dump', '--exclude', 'externals',
                                        '--format', 'json', overrides=overrides))
        self.assertIn('.config/hypr/hlsovpp.lua', targets)
        self.assertIn('.config/hypr/omacontrol.lua', targets)
        for name in ('.local/bin/punktfunk-restore-audio',
                     '.config/punktfunk/hooks.json',
                     '.local/share/overrides/bin/punktfunk-gamescope',
                     '.config/systemd/user/punktfunk-host.service.d/steam-controller.conf'):
            self.assertFalse(name in targets, name)


if __name__ == '__main__':
    unittest.main()
