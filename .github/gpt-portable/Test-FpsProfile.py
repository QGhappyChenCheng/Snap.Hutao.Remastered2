"""Disposable Windows test data for the portable launch page. Never use a real profile."""
import os
import sqlite3
import json
from pathlib import Path
import sys

mode, case = sys.argv[1:]
assert mode in ("Draft", "Full", "Update", "Previous") and os.environ.get("GITHUB_ACTIONS") == "true"
root = Path(os.environ["RUNNER_TEMP"]) / ("Hutao Update" if mode == "Previous" else "Hutao " + mode)
profile = root / "Snap.Hutao.Data"
assert (profile / "marker.txt").is_file()
assert (profile / "Userdata.db").is_file()
fake = root / "EmptyFixture" / "Unavailable.exe"
fake.parent.mkdir(exist_ok=True)
assert not fake.exists()
master = "Snap::Hutao::Game::Island::Enabled"
target = "Snap::Hutao::Game::Island::FrameRate"
child = target + "::Enabled"
independent = "Snap::Hutao::Game::FrameRate::Enabled"
background = target + "::Background::Enabled"
bg_target = target + "::Background::Target"
db = sqlite3.connect(profile / "Userdata.db")
with db:
    assert db.execute('SELECT COUNT(*) FROM users').fetchone()[0] == 0
    def read(key):
        row = db.execute("SELECT Value FROM settings WHERE Key=?", [key]).fetchone()
        return row[0] if row else None
    path = "Snap::Hutao::Game::Path"
    changes = {path: str(fake), path + "::Entries": json.dumps([{"Path": str(fake)}])}
    if case == "previous":
        assert mode == "Previous"
        admin = "Snap::Hutao::Application::Elevation::AutoRestartAsAdmin"
        prefs = profile / 'settings.json'
        values = json.loads(prefs.read_text(encoding='utf-8-sig'))
        values[admin] = False
        prefs.write_text(json.dumps(values, ensure_ascii=False), encoding='utf-8')
        changes.update({admin: "False", independent: "True"})
        changes.update({master: "False", child: "True", target: "144", background: "True", bg_target: "30"})
    elif case == "saved":
        assert mode == "Update" and read(master) == "False" and read(independent) == "True"
        assert read(target) == "144" and read(bg_target) == "30"
    elif case == "fresh":
        assert read(master) in (None, "False") and read(independent) in (None, "False")
    elif case == "again":
        assert read(independent) == "True" and read(master) == "False" and read(background) == "True"
    elif case == "high":
        # Treat default-on child + off master in 0.2.6 as effectively off.
        db.execute("DELETE FROM settings WHERE Key=?", [independent])
        changes.update({master: "False", child: "True", target: "2000", background: "False", bg_target: "300"})
    elif case == "legacy-only":
        db.execute("DELETE FROM settings WHERE Key=?", [independent])
        changes.update({master: "True", child: "False", target: "165", background: "False", bg_target: "24"})
    elif case == "end":
        assert read(independent) == "True" and read(master) == "False"
        changes = {}
    else:
        raise ValueError(case)
    db.executemany("INSERT INTO settings (Key, Value) VALUES (?, ?) ON CONFLICT(Key) DO UPDATE SET Value=excluded.Value", changes.items())
db.close()
