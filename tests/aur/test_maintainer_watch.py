import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

REPO = Path(__file__).resolve().parents[2]


class MaintainerWatchTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.bin = self.root / 'bin'
        self.bin.mkdir()
        self.response = self.root / 'response'
        self.tool('pacman', 'print("alpha\\nbeta")\n')
        self.tool('curl', '''import os
from pathlib import Path
print(Path(os.environ['RESPONSE']).read_text())
''')
        config = self.root / 'chezmoi.toml'
        config.write_text('')
        template = REPO / 'home/dot_local/bin/executable_aur-maintainer-watch.tmpl'
        self.script = self.root / 'aur-maintainer-watch'
        self.script.write_text(subprocess.check_output([
            'chezmoi', '--source', str(REPO / 'home'), '--config', str(config),
            'execute-template', template.read_text()], text=True))
        self.env = {'HOME': str(self.root), 'PATH': str(self.bin) + ':/usr/bin:/bin',
                    'RESPONSE': str(self.response),
                    'AUR_WATCH_LOCAL_PKGBUILDS': str(self.root / 'pkgbuilds')}

    def tool(self, name, body):
        path = self.bin / name
        path.write_text('#!/usr/bin/python3\n' + body)
        path.chmod(0o755)

    def watch(self, **maintainers):
        self.response.write_text(json.dumps({'results': [
            {'Name': name, 'Maintainer': maintainer} for name, maintainer in maintainers.items()]}))
        return self.run_watch()

    def run_watch(self):
        return subprocess.run(['bash', str(self.script)], env=self.env, text=True,
                              capture_output=True, stdin=subprocess.DEVNULL)

    def test_unusable_responses_never_fail_the_upgrade(self):
        self.assertEqual(self.watch(alpha='ann', beta='bob').returncode, 0)
        for body in ('<html>Down for maintenance</html>', '{"results": []}'):
            with self.subTest(body=body):
                self.response.write_text(body)
                result = self.run_watch()
                self.assertEqual(result.returncode, 0, result.stderr)

    def test_reregistered_package_is_a_maintainer_change(self):
        self.watch(alpha='ann', beta='bob')
        gone = self.watch(alpha='ann')
        self.assertIn('not on AUR anymore', gone.stdout)
        back = self.watch(alpha='ann', beta='mallory')
        self.assertIn("MAINTAINER CHANGED: beta  'bob' → 'mallory'", back.stdout)


if __name__ == '__main__':
    unittest.main()
