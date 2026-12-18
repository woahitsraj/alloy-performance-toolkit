#!/usr/bin/python3
# SPDX-License-Identifier: GPL-3.0-only
import argparse
import hashlib
import os
import plistlib
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

from hooks import ROOT

HERE = Path(__file__).resolve().parent
NP = ROOT.parent
SUPPORT = NP.parent
BUILD = '26.3.0.39832'
SOURCE = SUPPORT / 'Alloy/Runtimes/alloy-dxmt-dx12-3.0.2-cx26.3-4/wine/lib/wine'
BASE = NP / f'runners/crossover-{BUILD}/CrossOver/lib/dxmt'
CORE = '/Applications/Alloy.app/Contents/Frameworks/libAlloyFrameGenCore.dylib'
DEST = NP / 'graphics/alloy-toolkit-3.0.2'
STATE = ROOT / 'install.plist'


def write(path, data, mode=0o644):
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=path.parent, delete=False) as f:
        f.write(data)
        os.fchmod(f.fileno(), mode)
    os.replace(f.name, path)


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


def graphics(dest):
    names = ['x86_64-unix/winemetal.so']
    for arch in ('x86_64-windows', 'i386-windows'):
        for dll in ('d3d10core', 'd3d11', 'dxgi', 'winemetal', 'nvapi64', 'nvngx'):
            name = f'{arch}/{dll}.dll'
            if (BASE / name).is_file():
                with (SOURCE / name).open('rb') as f:
                    f.seek(64)
                    if f.read(16) != b'Wine builtin DLL':
                        raise SystemExit(f'Incompatible graphics library: {name}')
                names.append(name)
    if 'x86_64-windows/d3d11.dll' not in names:
        raise SystemExit('Missing NotProton CrossOver 26.3 Rosetta runner')
    for name in names:
        output = dest / name
        if not output.exists():
            output.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(SOURCE / name, output)
        if digest(output) != digest(SOURCE / name):
            raise SystemExit(f'Graphics file differs: {name}')


def install():
    previous = plistlib.loads(STATE.read_bytes()) if STATE.exists() else {}
    check_files(previous)
    subprocess.run(['codesign', '--verify', CORE], check=True)
    with tempfile.TemporaryDirectory() as tmp:
        lib = Path(tmp) / 'Toolkit.dylib'
        subprocess.run(['clang', '-Wall', '-Werror', '-arch', 'x86_64', '-mmacosx-version-min=15.0',
                        '-dynamiclib', '-fobjc-arc', '-framework', 'Foundation', '-framework', 'Metal',
                        '-install_name', '@rpath/Toolkit.dylib', str(HERE / 'Toolkit.m'), '-o', lib], check=True)
        subprocess.run(['codesign', '-s', '-', '--force', str(lib)], check=True)
        hook = b"""#!/bin/sh
exec /usr/bin/arch -arm64 /usr/bin/python3 -I "${0%/*}/hooks.py" "${0##*/}" "$@"
"""
        files = {
            'alloy/Toolkit.dylib': lib.read_bytes(),
            'alloy/hooks.py': (HERE / 'hooks.py').read_bytes(),
            'alloy/backup': hook, 'alloy/cache': hook,
            'variants/alloy-toolkit.conf': (HERE / 'variant.conf').read_bytes(),
            'plugins/alloy-toolkit.conf': (HERE / 'controls.conf').read_bytes(),
        }
    retired = previous.keys() - files.keys()
    for name in files:
        if name not in previous and ((NP / name).exists() or (NP / name).is_symlink()):
            raise SystemExit(f'Cannot replace unrecognized file: {name}')
    graphics(DEST)
    for name in retired:
        write(ROOT / 'Previous' / name, (NP / name).read_bytes(), 0o600)
    for name, data in files.items():
        write(NP / name, data, 0o755 if name in ('alloy/backup', 'alloy/cache', 'alloy/Toolkit.dylib') else 0o644)
    for name in retired:
        (NP / name).unlink()
    write(STATE, plistlib.dumps({n: hashlib.sha256(d).hexdigest() for n, d in files.items()}))
    print('Installed for all compatible games. Restart Steam to refresh Compatibility.')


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


def rollback():
    files = plistlib.loads(STATE.read_bytes())
    check_files(files)
    for name in files:
        (NP / name).unlink()
    STATE.unlink()
    print('Toolkit disabled. Save archives and shader copies retained.')


def main():
    os.umask(0o077)
    parser = argparse.ArgumentParser(description='Alloy Performance Toolkit for NotProton')
    actions = {'install': install, 'check': check, 'rollback': rollback}
    parser.add_argument('action', choices=actions)
    actions[parser.parse_args().action]()


if __name__ == '__main__':
    main()
