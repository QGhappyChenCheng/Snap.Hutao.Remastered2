"""Replace the launcher, the script and only the release link in the bundled guide."""
import hashlib
import json
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

from prepare import check, download, exe_name, originals, repaired_script, repo, script_name, sha

sums = 'SHA256SUMS.txt'
manual = 'README-PORTABLE.txt'
old_url = b'https://github.com/QGhappyChenCheng/Snap.Hutao.Remastered-GPTRefrash/releases/latest'
new_url = f'https://github.com/{repo}/releases/latest'.encode('ascii')


def fingerprint(archive, name):
    with archive.open(name) as entry:
        return hashlib.file_digest(entry, 'sha256').hexdigest()


def verify_contents(before, after, replacements):
    with zipfile.ZipFile(before) as left, zipfile.ZipFile(after) as right:
        names = set(left.namelist())
        check(names == set(right.namelist()) and len(names) == len(left.namelist()) == len(right.namelist()),
              'Missing, added or duplicate archive member')
        for name in names:
            if name in replacements:
                check(right.read(name) == replacements[name] != left.read(name), 'Unexpected bootstrapper: ' + name)
            else:
                check(fingerprint(left, name) == fingerprint(right, name), 'Modified content: ' + name)
        app_hash = fingerprint(right, 'App/Snap.Hutao.Remastered.exe')
        print(f'::notice::{after.name} verified {len(names)} entries, untouched application {app_hash}', flush=True)


def manifest(folder, names):
    return ''.join(f'{sha(folder / key)}  {key}\r\n' for key in sorted(names) if key != sums).encode('ascii')


def package(version, work, expected_launcher):
    original, patched, output = (work / key for key in ('original', 'patched', 'output'))
    original.mkdir(parents=True, exist_ok=True)
    output.mkdir()
    check({p.name for p in patched.iterdir()} == {exe_name, script_name}, 'Unexpected candidate files')
    check(sha(patched / exe_name) == expected_launcher, 'Launcher differs from tested build')
    files = originals[version]['assets']
    for name in files:
        download(version, original, name)
    check((original / sums).read_bytes() == manifest(original, files), 'Original SHA-256 list mismatch')
    script = repaired_script(version, (original / script_name).read_bytes())
    check(script == (patched / script_name).read_bytes(), 'Tested script differs from expected repair')
    (output / script_name).write_bytes(script)
    launcher = (patched / exe_name).read_bytes()
    for term in ('1508607949', 'QGhappycc/Snap.Hutao.Remastered-GPTRefrash'):
        check(term.encode('utf-16le') in launcher, 'Missing repository identifier')
    check('QGhappyChenCheng'.encode('utf-16le') not in launcher, 'Outdated launcher hostname')
    pin = sha(output / script_name).encode('utf-16le')
    check((pin in launcher) == (version >= '0.2.6.261226'), 'Unexpected sync pin')
    for name in sorted(f for f in files if f.endswith('.zip')):
        before, after = original / name, output / name
        with zipfile.ZipFile(before) as old:
            check(old.read('portable-version.txt') == version.encode('ascii'), 'Wrong version')
            check(old.read(script_name) == (original / script_name).read_bytes(), 'Wrong embedded updater')
            check(fingerprint(old, exe_name) == originals[version]['launcher'], 'Wrong original launcher')
            guide = old.read(manual)
            check(old_url in guide, 'No original link to fix')
            guide = guide.replace(old_url, new_url)
        (patched / manual).write_bytes(guide)
        shutil.copyfile(before, after)
        subprocess.run(['zip', '-q', '-5', str(after), script_name, exe_name, manual], cwd=patched, check=True)
        verify_contents(before, after, {script_name: script, exe_name: launcher, manual: guide})
        (patched / manual).unlink()
    (output / sums).write_bytes(manifest(output, files))
    check(set(files) == {p.name for p in output.iterdir()}, 'Incomplete repaired asset set')
    digests = {k: {'size': (output / k).stat().st_size, 'sha256': sha(output / k)} for k in files}
    check(all(digests[k]['sha256'] != files[k]['sha256'] for k in files), 'Asset unchanged')
    (work / 'verified.json').write_text(json.dumps(digests, sort_keys=True), encoding='ascii')
    print(f'::notice::{version} verified digest list {digests[sums]["sha256"]}', flush=True)


if __name__ == '__main__':
    package(sys.argv[1], Path(sys.argv[2]).resolve(), sys.argv[3])
