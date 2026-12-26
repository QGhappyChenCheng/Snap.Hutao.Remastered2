"""Refresh just the manuals in a verified, unpublished portable candidate."""
from pathlib import Path
import hashlib
import os
import shutil
import subprocess
import zipfile

from build import base, cmd, draft, exe, repo, sha, tag, version

note = 'README-PORTABLE.txt'
sums = 'SHA256SUMS.txt'
work = Path(os.environ['RUNNER_TEMP']) / 'portable-manuals'
work.mkdir()
original = work / 'before'
updated = work / 'after'
updated.mkdir()
archives = [base.format(version, key) for key in ('Full', 'Update')]
wanted = {sums, cmd, *archives}

def assets(release):
    assert release['draft'] and not release['prerelease']
    found = {a['name']: a['digest'] for a in release['assets'] if a['state'] == 'uploaded'}
    assert set(found) == wanted and len(release['assets']) == 4
    return found

def fingerprint(archive, key):
    with archive.open(key) as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()

before = assets(draft())
subprocess.run(['gh', 'release', 'download', tag, '-R', repo, '-D', str(original)], check=True)
assert {p.name: 'sha256:' + sha(p) for p in original.iterdir()} == before
assert sha(original / sums) == os.environ['CANDIDATE_SUMS']
assert (original / sums).read_text().splitlines() == [
    sha(original / key) + '  ' + key for key in sorted(wanted - {sums})]
guide = Path(note).read_text(encoding='utf-8')
assert version in guide and guide.index('ENGLISH') < guide.index('简体中文\n\n第一次打开')
assert 'YuanShen.exe' in guide and 'GenshinImpact.exe' in guide and '10–240 FPS' in guide
manual = guide.replace('\n', '\r\n').encode('utf-8')
(work / note).write_bytes(manual)
shutil.copyfile(original / cmd, updated / cmd)
for key in archives:
    target = updated / key
    shutil.copyfile(original / key, target)
    with zipfile.ZipFile(original / key) as old:
        assert old.read('portable-version.txt') == version.encode()
        assert old.read(cmd) == (original / cmd).read_bytes()
        assert exe in old.namelist() and note in old.namelist()
        if old.read(note) != manual:
            subprocess.run(['7z', 'a', '-y', '-tzip', '-mx=5', str(target), note],
                           cwd=work, check=True, stdout=subprocess.DEVNULL)
        with zipfile.ZipFile(target) as new:
            assert len(set(new.namelist())) == len(new.namelist()) == len(old.namelist())
            assert set(new.namelist()) == set(old.namelist()) and new.read(note) == manual
            for item in new.infolist():
                if item.is_dir() or item.filename == note:
                    continue
                assert fingerprint(new, item.filename) == fingerprint(old, item.filename), item.filename
            print(f'::notice::Verified {key} against the original build, only {note} can differ')
(updated / sums).write_bytes(''.join(sha(updated / key) + '  ' + key + '\r\n'
                                     for key in sorted(wanted - {sums})).encode('ascii'))
after = {key: 'sha256:' + sha(updated / key) for key in wanted}
assert after[cmd] == before[cmd]
assert assets(draft()) == before
if after != before:
    subprocess.run(['gh', 'release', 'upload', tag, '-R', repo, '--clobber',
                    *[str(updated / key) for key in [*archives, sums] if after[key] != before[key]]], check=True)
assert assets(draft()) == after
print('::notice::Both draft archives include the English and Chinese manual and an updated SHA-256 list')
