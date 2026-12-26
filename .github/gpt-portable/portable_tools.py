"""Portable bootstrapper inputs shared by normal builds and in-place repairs."""
import hashlib
import shutil
from pathlib import Path

here = Path(__file__).resolve().parent
script_name = 'Update-Portable.cmd'
exe_name = 'Snap.Hutao.Portable.exe'
icon = here.parents[1] / 'src/Snap.Hutao.Remastered/Snap.Hutao.Remastered/Assets/Logo.ico'


def current_script():
    return (here / script_name).read_text(encoding='utf-8').replace('\n', '\r\n').encode('utf-8')


def prepare_launcher(folder, version, script):
    """The launcher's first-run check pins the exact CRLF bytes distributed to users."""
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    short = version.rsplit('.', 1)[0]
    product = version
    if version == '0.1.3.261225':
        # Preserve the complete Windows product-version field of this mirror.
        product += '+7d6de6ad4d033ffe0c0decc1ed873bcaf5039e63'
    for name in ('Program.cs', 'ReleaseFeed.cs'):
        shutil.copyfile(here / 'launcher' / name, folder / name)
    shutil.copyfile(icon, folder / 'Logo.ico')
    project = (here / 'launcher' / 'Portable.csproj').read_text(encoding='utf-8')
    project = project.replace('<Version>0.2.8</Version>', f'<Version>{short}</Version>')
    project = project.replace('<InformationalVersion>0.2.8.261226</', f'<InformationalVersion>{product}</')
    if f'<Version>{short}</Version>' not in project or f'<InformationalVersion>{product}</' not in project:
        raise ValueError('Launcher project version template changed')
    (folder / 'Portable.csproj').write_text(project, encoding='utf-8')
    sync = folder / 'PortableLocalSync.cs'
    if b'function Sync-LocalComponents {' in script:
        template = (here / sync.name).read_bytes()
        pin = b'BUNDLED_SCRIPT_SHA256'
        if template.count(pin) != 1 or b'-synclocalonly' not in script:
            raise ValueError('Invalid local synchronization contract')
        sync.write_bytes(template.replace(pin, hashlib.sha256(script).hexdigest().encode('ascii')))
    else:
        sync.unlink(missing_ok=True)
