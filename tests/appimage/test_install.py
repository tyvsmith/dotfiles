import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

REPO = Path(__file__).resolve().parents[2]


class AppImageInstallTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.home = self.root / 'home'
        self.home.mkdir()
        self.bin = self.root / 'bin'
        self.bin.mkdir()
        self.calls = self.root / 'calls.jsonl'
        self.fixture = self.root / 'release.json'
        self.fixture.write_text(json.dumps({'assets': [
            {'name': 'sample-aarch64.AppImage', 'browser_download_url': 'https://example.test/arm'},
            {'name': 'sample-x86_64.AppImage', 'browser_download_url': 'https://example.test/x86'},
        ]}))
        self.tool('uname', 'print("x86_64")\n')
        self.tool('curl', '''import json,os,sys
from pathlib import Path
args=sys.argv[1:]
with open(os.environ['CALLS'],'a') as f:f.write(json.dumps(['curl',*args])+'\\n')
if '-o' in args:
 Path(args[args.index('-o')+1]).write_bytes(b'appimage-test')
else: print(Path(os.environ['FIXTURE']).read_text())
''')
        template = REPO / 'home/run_onchange_31-install-packages-appimage.sh.tmpl'
        overrides = {'profile': 'test', 'profiles': {'test': {'appimage': True, 'tags': ['ui']}},
                     'packages': {'selkies': {'enabled': False}, 'sample': {'tags': ['ui'], 'pacman': False,
                     'brew': False, 'apt': False, 'appimage': 'owner/sample'}}}
        config = self.root / 'chezmoi.toml'
        config.write_text('')
        rendered = subprocess.check_output([
            'chezmoi', '--source', str(REPO / 'home'), '--config', str(config),
            '--override-data', json.dumps(overrides),
            'execute-template', template.read_text()], text=True)
        self.script = self.root / 'install.sh'
        self.script.write_text(rendered)
        self.env = os.environ | {'HOME': str(self.home), 'PATH': str(self.bin)+':/usr/bin:/bin',
            'CALLS': str(self.calls), 'FIXTURE': str(self.fixture),
            'CHEZMOI_SOURCE_DIR': str(REPO / 'home')}

    def tool(self, name, body):
        p=self.bin/name
        p.write_text('#!/usr/bin/python3\n'+body)
        p.chmod(0o755)

    def run_installer(self, **extra):
        return subprocess.run(['bash', str(self.script)], env=self.env | extra,
                              text=True, capture_output=True)

    def test_selects_host_asset_and_skips_an_installed_one(self):
        result=self.run_installer()
        self.assertEqual(result.returncode,0,result.stderr)
        calls=[json.loads(line) for line in self.calls.read_text().splitlines()]
        downloads=[c for c in calls if c[0]=='curl' and '-o' in c]
        self.assertEqual(len(downloads),1)
        self.assertIn('https://example.test/x86', downloads[0])
        executable=self.home/'AppImages/sample.AppImage'
        self.assertEqual(executable.read_bytes(),b'appimage-test')
        self.assertTrue(os.access(executable,os.X_OK))
        self.calls.write_text('')
        result=self.run_installer()
        self.assertEqual(result.returncode,0,result.stderr)
        self.assertNotIn('"curl"',self.calls.read_text())

    def test_ambiguous_assets_are_rejected(self):
        self.fixture.write_text(json.dumps({'assets':[
            {'name':'sample-standard-x86_64.AppImage','browser_download_url':'https://example.test/standard'},
            {'name':'sample-portable-x86_64.AppImage','browser_download_url':'https://example.test/portable'}]}))
        self.assertNotEqual(self.run_installer().returncode,0)

    def test_rejects_incompatible_architecture(self):
        self.fixture.write_text(json.dumps({'assets':[
            {'name':'sample-aarch64.AppImage','browser_download_url':'https://example.test/arm'}]}))
        result=self.run_installer()
        self.assertNotEqual(result.returncode,0)
        self.assertFalse((self.home/'AppImages/sample.AppImage').exists())


if __name__=='__main__':unittest.main()
