"""Print the mapped checkout's bank, or read one exact checkpoint."""
import http.client
import json
from pathlib import Path
import re
import subprocess
import sys
from urllib.parse import urlsplit


def checkpoint(key=None):
    config = json.loads((Path.home() / '.hindsight/coding-agent.json').read_text())
    url = urlsplit(config['apiUrl'])
    if (config.get('disabled') or config.get('optInOnly') is not True or not config.get('apiToken')
            or url.scheme != 'https' or not url.hostname or url.username is not None
            or url.path not in ('', '/') or url.query or url.fragment):
        raise ValueError

    common = subprocess.check_output(
        ['git', 'rev-parse', '--path-format=absolute', '--git-common-dir'], text=True)
    root = Path(common.rstrip('\n')).resolve().parent
    bank = next((value for path, value in config['mapPathToBank'].items()
                 if Path(path).expanduser().resolve() == root), '')
    if not re.fullmatch(r'[a-zA-Z0-9_:-]+', bank):
        raise ValueError
    if key is None:
        return bank
    if not re.fullmatch(r'handoff-[0-9a-f]{32}', key):
        raise ValueError

    # http.client never forwards credentials across redirects.
    conn = http.client.HTTPSConnection(url.hostname, url.port, timeout=5)
    try:
        conn.request('GET', f'/v1/default/banks/{bank}/documents/{key}',
                     headers={'Authorization': 'Bearer ' + config['apiToken']})
        response = conn.getresponse()
        if response.status != 200:
            raise ValueError
        doc = json.loads(response.read(65537))
        if doc['bank_id'] != bank or doc['id'] != key or not doc['original_text']:
            raise ValueError
        return doc['original_text']
    finally:
        conn.close()


if __name__ == '__main__':
    try:
        print(checkpoint(*sys.argv[1:]))
    except (OSError, ValueError, KeyError, TypeError, AttributeError, subprocess.CalledProcessError,
            http.client.HTTPException):
        sys.exit('Checkpoint unavailable. Use the copyable brief.')
