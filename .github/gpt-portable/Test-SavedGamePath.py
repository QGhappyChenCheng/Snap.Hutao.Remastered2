"""Read only the empty-game fixture on the disposable Windows worker."""
import json
import os
from pathlib import Path
import sqlite3
import sys

mode = sys.argv[1]
assert mode in ('Draft', 'Full', 'Control') and os.environ['GITHUB_ACTIONS'] == 'true'
temp = Path(os.environ['RUNNER_TEMP'])
root = temp / ('Hutao ' + mode) / 'Snap.Hutao.Data'
assert (root / 'marker.txt').is_file()
sample = temp / ('Game Path 测试 ' + mode) / ('GenshinImpact.exe' if mode == 'Full' else 'YuanShen.exe')
assert sample.stat().st_size == 0
db = sqlite3.connect((root / 'Userdata.db').as_uri() + '?mode=ro', uri=True)
try:
    assert db.execute('SELECT COUNT(*) FROM users').fetchone()[0] == 0
    key = 'Snap::Hutao::Game::Path'
    settings = dict(db.execute('SELECT Key, Value FROM settings WHERE Key IN (?,?)', (key, key+'::Entries')))
    assert Path(settings[key]) == sample
    entries = json.loads(settings[key + '::Entries'])
    assert len(entries) == 1 and Path(entries[0]['Path']) == sample
finally:
    db.close()
