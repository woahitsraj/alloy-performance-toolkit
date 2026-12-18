#!/usr/bin/python3
# SPDX-License-Identifier: GPL-3.0-only
import argparse
import hashlib
import plistlib
import re
import subprocess
from pathlib import Path

ROOT = Path.home() / 'Library/Application Support/notproton/alloy'
NP = ROOT.parent
CORE = '/Applications/Alloy.app/Contents/Frameworks/libAlloyFrameGenCore.dylib'
STATE = ROOT / 'install.plist'


def digest(path):
    with path.open('rb') as f:
        h = hashlib.sha256()
        for chunk in iter(lambda: f.read(1024 * 1024), b''):
            h.update(chunk)
        return h.hexdigest()


def check_files(files):
    for name, expected in files.items():
        if not re.fullmatch(r'alloy/(?:Toolkit\.dylib|hooks\.py|backup|cache|games\.plist)|(?:plugins|variants)/alloy-[a-z0-9-]+\.conf', name):
            raise SystemExit(f'Unexpected managed file: {name}')
        path = NP / name
        if path.is_symlink() or not path.is_file() or digest(path) != expected:
            raise SystemExit(f'Unexpected or missing file: {path}')


def check():
    check_files(plistlib.loads(STATE.read_bytes()))
    subprocess.run(['codesign', '--verify', str(ROOT / 'Toolkit.dylib')], check=True)
    subprocess.run(['codesign', '--verify', CORE], check=True)
    print('Alloy Performance Toolkit installed for all compatible games.')
    apps = {p.name for base in (NP / 'launchers', ROOT / 'Backups', ROOT / 'Shaders')
            for p in base.glob('*') if p.is_dir() and p.name.isdecimal()}
    for app in sorted(apps):
        saves = list((ROOT / 'Backups' / app).glob('*.zip'))
        cached = list((ROOT / 'Shaders' / app).rglob('*.db'))
        log = NP / 'launchers' / app / 'notproton-wine.log'
        latest = {}
        if log.is_file():
            with log.open(errors='replace') as f:
                for line in f:
                    for key in ('[Toolkit] DXMT_CONFIG=', '[Alloy] Frame generation: game '):
                        if key in line:
                            latest[key] = line.strip()
        if saves or cached or latest:
            print(app, 'save archives:', len(saves), 'shader databases:', len(cached))
            for line in latest.values():
                print(line)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description='Check an Alloy Performance Toolkit installation')
    parser.add_argument('action', choices=['check'])
    parser.parse_args()
    check()
