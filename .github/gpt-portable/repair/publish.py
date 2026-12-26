"""Publish verified bootstrapper repairs in place, without deleting a live download."""
import json
import os
import subprocess
import sys
import time
from pathlib import Path

from package import manifest, sums
from prepare import check, originals, repo, script_name, sha


def gh(*args):
    result = subprocess.run(['gh', *args], capture_output=True, check=False)
    if result.returncode:
        # Do not echo signed URLs on an error.
        raise RuntimeError(f'gh {args[0]} {args[1]} failed: ' + result.stderr.decode(errors='replace').split('https://')[0][:300])
    return result.stdout


def api(resource, *fields):
    for attempt in range(3):
        try:
            return json.loads(gh('api', f'repos/{repo}/releases/{resource}', *fields))
        except (RuntimeError, ValueError):
            if attempt == 2:
                raise
            time.sleep(2)


def assets(version):
    release = api(str(originals[version]['release']))
    check(release['tag_name'] == 'v' + version and not release['draft'] and
          not release['prerelease'] and not release.get('immutable'), 'Release no longer matches')
    return {asset['name']: asset for asset in release['assets']}


def matches(asset, expected):
    return asset and asset['state'] == 'uploaded' and asset['size'] == expected['size'] and \
        asset['digest'] == 'sha256:' + expected['sha256'] and asset['id'] == expected.get('id', asset['id'])


def rename(item, name):
    updated = api(f"assets/{item['id']}", '-X', 'PATCH', '-f', 'name=' + name)
    check(updated['id'] == item['id'] and updated['name'] == name and updated['digest'] == item['digest'],
          f'Failed to rename {name}')


def discard(version, pending, expected):
    # Only remove a uniquely identified temporary name that still has its original content.
    item = assets(version).get(pending)
    if item:
        check('id' in expected and matches(item, expected), f'Unexpected temporary asset {pending}')
        gh('api', f"repos/{repo}/releases/assets/{item['id']}", '-X', 'DELETE', '--silent')


def publish(version, work):
    check(os.environ.get('GITHUB_REPOSITORY_ID') == '1508607949' and os.environ.get('GITHUB_REPOSITORY') == repo
          and os.environ.get('GITHUB_REF') == 'refs/heads/release/0.2.8.261226', 'Not the authorized repository or branch')
    before = originals[version]['assets']
    output = work / 'output'
    expected = json.loads((work / 'verified.json').read_bytes())
    check(set(before) == set(expected) == {p.name for p in output.iterdir()}, 'Incorrect file set')
    check((output / sums).read_bytes() == manifest(output, before), 'Invalid new checksum list')
    check(all(sha(output / key) == expected[key]['sha256'] for key in before), 'Candidate changed after verification')
    initial = assets(version)
    check(set(initial) == set(before) and all(matches(initial[key], before[key]) for key in before),
          'Published assets changed since the original snapshot. Stop before making any changes.')
    order = sorted(key for key in before if key.endswith('.zip')) + [script_name, sums]
    suffix = f"{os.environ['GITHUB_RUN_ID']}-{os.environ['GITHUB_RUN_ATTEMPT']}"
    staging = work / 'staging'
    staging.mkdir()
    # Temporary names never match the old updater's ZIP or SHA256SUMS selectors.
    pending = {key: f'pending-{suffix}-{i}{Path(key).suffix}' for i, key in enumerate(order)}
    backup = {key: f'superseded-{suffix}-{i}{Path(key).suffix}' for i, key in enumerate(order)}
    for key in order:
        os.link(output / key, staging / pending[key])
    try:
        gh('release', 'upload', 'v' + version, '-R', repo, *[str(staging / pending[k]) for k in order])
        staged = assets(version)
        check(set(staged) == set(before) | set(pending.values()), 'Unexpected files during staging')
        for key in order:
            check(matches(staged[key], before[key]), f'Original changed: {key}')
            item = staged[pending[key]]
            check(matches(item, expected[key]), f'GitHub digest mismatch: {key}')
            expected[key]['id'] = item['id']
        print(f'::notice::{version} GitHub confirmed all four staged SHA-256 digests before switching names', flush=True)
        # Swap only after every file is present. The checksum list is the final switch.
        for key in order:
            rename(staged[key], backup[key])
            rename(staged[pending[key]], key)
        current = assets(version)
        for key in order:
            check(matches(current[key], expected[key]) and matches(current[backup[key]], before[key]),
                  f'Could not verify swap: {key}')
    except BaseException:
        # Restore the original verified IDs in reverse order, including a half-finished pair.
        print(f'::warning::{version} returning to the original asset names', flush=True)
        for key in reversed(order):
            current = assets(version)
            replacement = current.get(key)
            if matches(replacement, expected[key]) and 'id' in expected[key]:
                rename(replacement, pending[key])
            if matches(current.get(backup[key]), before[key]):
                rename(current[backup[key]], key)
        current = assets(version)
        check(all(matches(current.get(k), before[k]) for k in before), 'Inspect rollback before continuing')
        for key in order:
            item = current.get(pending[key])
            if matches(item, expected[key]):
                discard(version, pending[key], dict(expected[key], id=item['id']))
        raise

    for key in order:
        discard(version, backup[key], before[key])
    final = assets(version)
    check(set(final) == set(before) and all(matches(final[k], expected[k]) for k in before), 'Final verification failed')
    print(f'::notice::{version} published and verified all four original filenames with new digests')


if __name__ == '__main__':
    publish(sys.argv[1], Path(sys.argv[2]).resolve())
