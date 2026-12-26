"""Narrow changes to updater discovery across the six pre-rename releases."""
import hashlib
import json
import subprocess
import sys
from pathlib import Path

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here.parent))
from portable_tools import current_script, prepare_launcher, script_name, exe_name

originals = json.loads((here / 'originals.json').read_bytes())
repo = 'QGhappycc/Snap.Hutao.Remastered-GPTRefrash'


def check(condition, message):
    if not condition:
        raise ValueError(message)


def sha(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def download(version, folder, filename):
    path = folder / filename
    entry = originals[version]['assets'][filename]
    if not path.exists():
        url = f'https://github.com/{repo}/releases/download/v{version}/{filename}'
        subprocess.run(['curl.exe' if sys.platform == 'win32' else 'curl',
                        '-fsSL', '--retry', '3', '--max-time', '600', '-o', str(path), url], check=True)
    check(path.stat().st_size == entry['size'] and sha(path) == entry['sha256'], f'Unexpected original {filename}')
    return path


def replace_section(source, reference, start, end):
    def bounds(text):
        check(text.count(start) == 1 and text.count(end) == 1, f'Ambiguous section: {start!r}')
        return text.index(start), text.index(end, text.index(start))
    a, b = bounds(source)
    c, d = bounds(reference)
    return source[:a] + reference[c:d] + source[b:]


def repaired_script(version, original):
    check(hashlib.sha256(original).hexdigest() == originals[version]['assets'][script_name]['sha256'],
          'Unrecognized historical updater')
    template = current_script().decode('utf-8')
    source = original.decode('utf-8')
    source = replace_section(source, template, '$RepoOwner = ', '# Parse arguments')
    source = source.replace('$RepoOwner = ', "$RepositoryId = '1508607949'\r\n$RepoOwner = ", 1)
    source = replace_section(source, template, 'function Test-RemoteAssetUrl {', 'function Get-AssetByPattern {')
    if version in ('0.1.3.261225', '0.2.4.261226'):
        # Even when falling back to the web page, never install a ZIP without a digest.
        source = source.replace('if ($null -ne $sumsAsset) {', 'if ($null -eq $sumsAsset) {')
        source = replace_section(source, template, '    if ($null -eq $sumsAsset) {', "    Write-Host '正在解压更新包到临时目录...'")
        start = template.index('function Get-PortableSha256 {')
        end = template.index('function Get-ExpectedSha256 {', start)
        pos = source.index('function Get-ExpectedSha256 {')
        source = source[:pos] + template[start:end] + source[pos:]
    result = source.encode('utf-8')
    check('QGhappyChenCheng' not in source and source.count('$RepositoryId = ') == 1, 'Stale feed')
    check(b'\n' not in result.replace(b'\r\n', b''), 'Must preserve Windows line endings')
    check(('function Sync-LocalComponents {' in source) == (version >= '0.2.6.261226'), 'Wrong first-run behavior')
    check(('function Merge-LocalContentDelivery {' in source) == (version != '0.2.5.261226'), 'Wrong migration behavior')
    if version >= '0.2.6.261226':
        check(result == current_script(), 'Mismatch with canonical script')
    return result


def build(version, work):
    original, patched, project = work / 'original', work / 'patched', work / 'launcher'
    original.mkdir(parents=True, exist_ok=True)
    patched.mkdir(exist_ok=True)
    source = download(version, original, script_name).read_bytes()
    script = repaired_script(version, source)
    (patched / script_name).write_bytes(script)
    prepare_launcher(project, version, script)
    subprocess.run(['dotnet', 'publish', 'Portable.csproj', '-c', 'Release', '-r', 'win-x64',
                    '-o', str(patched), '-p:NuGetAudit=false', '--nologo'], cwd=project, check=True)
    check({p.name for p in patched.iterdir()} == {script_name, exe_name}, 'Unexpected build outputs')
    print(f'::notice::{version} launcher {sha(patched / exe_name)}, updater {sha(patched / script_name)}')


if __name__ == '__main__':
    build(sys.argv[1], Path(sys.argv[2]).resolve())
