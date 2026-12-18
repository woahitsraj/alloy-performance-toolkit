#!/usr/bin/python3
import argparse
import hashlib
import os
import plistlib
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

from hooks import ROOT, local

HERE = Path(__file__).resolve().parent
NP = ROOT.parent
SUPPORT = NP.parent
STEAM = SUPPORT / 'Steam'
BUILD = '26.3.0.39832'
SOURCE = SUPPORT / 'Alloy/Runtimes/alloy-dxmt-dx12-3.0.2-cx26.3-4/wine/lib/wine'
BASE = NP / f'runners/crossover-{BUILD}/CrossOver/lib/dxmt'
CORE = '/Applications/Alloy.app/Contents/Frameworks/libAlloyFrameGenCore.dylib'
LEGACY = {
    'plugins/alloy-framegen.conf': '3123069601d5ba614c2696bdb7ac3843665fffe1a2cc1039bd3dbc125172dd32',
    'variants/alloy-metaphor.conf': 'ff39c2360e4e09b8c8619aa726058475d1d6d9acd87f3269567f2f3536464d99',
}
METAPHOR = {'exe': 'METAPHOR.exe', 'saves': 'AppData/Roaming/SEGA/METAPHOR/Steam'}
PROFILES = ROOT / 'games.plist'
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


def descriptors(games, variant, dest):
    apps = '\n'.join('apps = ' + app for app in games)
    saves = '\n'.join('apps = ' + app for app, g in games.items() if g.get('saves'))
    conf = (HERE / 'controls.conf').read_text()
    if not saves:
        conf = conf.split('[NOTPROTON_ALLOY_BACKUP]')[0]
    conf = conf.replace('@APPS@', apps).replace('@SAVES@', saves).replace('@VARIANT@', variant)
    runner = f"""[{variant}]
label = Alloy DXMT 3.0.2
src = {dest.relative_to(Path.home())}
dst = lib/dxmt
build = {BUILD}
{apps}
"""
    return conf.encode(), runner.encode()


def install(games):
    previous = plistlib.loads(STATE.read_bytes()) if STATE.exists() else {}
    legacy = (NP / 'variants/alloy-metaphor.conf').exists()
    variant = 'alloy-metaphor' if legacy else 'alloy-toolkit'
    dest = NP / f'graphics/{variant}-3.0.2'
    known = previous or (LEGACY if legacy else {})
    check_files(known)
    subprocess.run(['codesign', '--verify', CORE], check=True)
    conf, runner = descriptors(games, variant, dest)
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
            'alloy/games.plist': plistlib.dumps(games),
            f'variants/{variant}.conf': runner,
            'plugins/alloy-framegen.conf' if legacy else 'plugins/alloy-toolkit.conf': conf,
        }
    for name in files:
        if name not in known and ((NP / name).exists() or (NP / name).is_symlink()):
            raise SystemExit(f'Cannot replace unrecognized file: {name}')
    graphics(dest)
    if legacy and not previous:
        for name in LEGACY:
            write(ROOT / 'Original' / name, (NP / name).read_bytes())
    for name, data in files.items():
        write(NP / name, data, 0o755 if name.startswith('alloy/') and not name.endswith('.plist') else 0o644)
    write(STATE, plistlib.dumps({n: hashlib.sha256(d).hexdigest() for n, d in files.items()}))
    print('Installed for', ', '.join(games), 'using', variant)


def check():
    files = plistlib.loads(STATE.read_bytes())
    check_files(files)
    subprocess.run(['codesign', '--verify', str(ROOT / 'Toolkit.dylib')], check=True)
    subprocess.run(['codesign', '--verify', CORE], check=True)
    for app, profile in plistlib.loads(PROFILES.read_bytes()).items():
        saves = list((ROOT / 'Backups' / app).glob('*.zip'))
        cached = list((ROOT / 'Shaders' / app).glob('*.db'))
        print(app, profile['exe'], 'save archives:', len(saves), 'shader databases:', len(cached))
        log = NP / 'launchers' / app / 'notproton-wine.log'
        if log.exists():
            lines = log.read_text(errors='replace').splitlines()
            for key in ('Found config env:', '[Alloy] Frame generation: game '):
                print(next((l for l in reversed(lines) if key in l), 'No recent log entry for ' + key))


def rollback():
    files = plistlib.loads(STATE.read_bytes())
    check_files(files)
    for name in files:
        if name.startswith(('plugins/', 'variants/')):
            original = ROOT / 'Original' / name
            if original.exists() and name in LEGACY and digest(original) == LEGACY[name]:
                write(NP / name, original.read_bytes())
            elif name in LEGACY:
                raise SystemExit('Original descriptor missing or changed')
            else:
                (NP / name).unlink()
    for name in files:
        if name.startswith('alloy/'):
            (NP / name).unlink()
    STATE.unlink()
    print('Toolkit disabled. Save archives and shader copies retained.')


def main():
    os.umask(0o077)
    parser = argparse.ArgumentParser(description='Alloy Performance Toolkit for NotProton')
    commands = parser.add_subparsers(dest='action', required=True)
    for name in ('install', 'check', 'rollback'):
        commands.add_parser(name)
    add = commands.add_parser('add')
    add.add_argument('appid')
    add.add_argument('exe', type=Path)
    add.add_argument('--saves', help='Folder relative to the Wine steamuser folder')
    args = parser.parse_args()
    if args.action == 'check':
        return check()
    if args.action == 'rollback':
        return rollback()
    games = plistlib.loads(PROFILES.read_bytes()) if PROFILES.exists() else {'2679460': METAPHOR}
    if args.action == 'add':
        if not re.fullmatch('[1-9][0-9]{0,9}', args.appid) or not re.fullmatch(r'[^/\\\r\n]+\.exe', args.exe.name, re.I):
            parser.error('Expected numeric Steam app ID and game executable')
        with args.exe.open('rb') as f:
            if f.read(2) != b'MZ':
                parser.error('Expected Windows executable')
            f.seek(60)
            f.seek(int.from_bytes(f.read(4), 'little'))
            if f.read(6) != b'PE\0\0\x64\x86':
                parser.error('Expected x86-64 Windows game')
        games[args.appid] = {'exe': args.exe.name}
        if args.saves:
            if len(Path(args.saves).parts) < 2:
                parser.error('Expected a game-specific save folder')
            local(Path.home(), args.saves)
            games[args.appid]['saves'] = args.saves
    if len(games) > 16:
        parser.error('NotProton supports 16 games per variant')
    install(games)


if __name__ == '__main__':
    main()
