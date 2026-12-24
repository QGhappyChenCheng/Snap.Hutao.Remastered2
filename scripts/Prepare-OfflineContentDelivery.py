#!/usr/bin/env python3
"""Stage only explicitly supplied, authorized ContentDelivery binaries. Never downloads or executes them."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import shutil
import struct
import tempfile

HELPER = 'Snap.Hutao.Remastered.FullTrust.exe'
PREFIX = 'Snap.Hutao.Remastered.UnlockerIsland_'


def sha256(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def validate_pe(path, dll):
    if path.is_symlink() or not path.is_file():
        raise ValueError(f'Missing or linked file: {path.name}')
    with path.open('rb') as f:
        header = f.read(64)
        if len(header) < 64 or header[:2] != b'MZ':
            raise ValueError(f'Not a Windows PE: {path.name}')
        offset, = struct.unpack_from('<I', header, 60)
        if offset < 64 or offset > path.stat().st_size - 24:
            raise ValueError(f'Invalid PE header: {path.name}')
        f.seek(offset)
        pe = f.read(24)
        machine, = struct.unpack_from('<H', pe, 4)
        flags, = struct.unpack_from('<H', pe, 22)
        if pe[:4] != b'PE\0\0' or machine != 0x8664 or bool(flags & 0x2000) != dll:
            raise ValueError(f'Not the expected x64 {"DLL" if dll else "EXE"}: {path.name}')


def stage(source, destination, versions):
    source, destination = source.resolve(), destination.resolve()
    if destination.exists():
        raise ValueError('Destination already exists; choose a new snapshot directory.')
    versions = list(dict.fromkeys(versions))
    if not versions or any(not re.fullmatch(r'(?:0|[1-9]\d*)\.(?:0|[1-9]\d*)(?:\.(?:0|[1-9]\d*)){0,2}', v, re.ASCII) for v in versions):
        raise ValueError('Specify exact game version(s) using two to four numeric parts.')
    files = [HELPER] + [f'{PREFIX}{v}.dll' for v in versions]
    for name in files:
        validate_pe(source / name, name.endswith('.dll'))
    destination.parent.mkdir(parents=True, exist_ok=True)
    temp = Path(tempfile.mkdtemp(prefix='.offline-delivery-', dir=destination.parent))
    try:
        rows = []
        for name in files:
            original = source / name
            before = sha256(original)
            shutil.copyfile(original, temp / name)
            if sha256(temp / name) != before or sha256(original) != before:
                raise ValueError(f'File changed while staging: {name}')
            rows.append(f'{before}  {name}\n')
        (temp / 'SHA256SUMS.txt').write_text(''.join(rows), encoding='ascii')
        os.rename(temp, destination)
    finally:
        if temp.exists():
            shutil.rmtree(temp)
    return files


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', type=Path, required=True, help='Trusted, authorized existing Snap.ContentDelivery directory')
    parser.add_argument('--app-dir', type=Path, required=True, help='Fresh unpacked application output directory')
    parser.add_argument('--game-version', action='append', required=True)
    parser.add_argument('--confirm-authorized-source', action='store_true', required=True, help='Confirm the supplied binaries may be used for the intended local package')
    args = parser.parse_args()
    try:
        if not (args.app_dir / 'Snap.Hutao.Remastered.exe').is_file():
            raise ValueError('Not an unpacked Snap Hutao application directory.')
        files = stage(args.source, args.app_dir / 'OfflineContentDelivery', args.game_version)
    except (ValueError, OSError) as ex:
        parser.exit(1, f'{ex}\n')
    print('Prepared local snapshot: ' + ', '.join(files))
    print('Integrity manifest only; hashes do not establish source authenticity or redistribution rights.')


if __name__ == '__main__':
    main()
