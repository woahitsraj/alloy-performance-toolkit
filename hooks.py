#!/usr/bin/python3
import hashlib
import os
import plistlib
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import time
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED

ROOT = Path.home() / 'Library/Application Support/notproton/alloy'


def local(root, subpath):
    path = root / subpath
    if not Path(subpath).parts or Path(subpath).is_absolute() or '..' in Path(subpath).parts:
        raise ValueError('Expected a relative folder')
    if path.resolve() != root.resolve() / subpath:
        raise ValueError('Skipping linked folder')
    return path


def backup(source, folder):
    if not source.is_dir():
        return
    files = sorted(p for p in source.rglob('*') if p.is_file() and not p.is_symlink() and not p.name.startswith('.'))
    if not files:
        return
    folder.mkdir(parents=True, exist_ok=True)
    old = sorted(p for p in folder.glob('*.zip') if re.fullmatch(r'\d{19}-[a-f0-9]{64}\.zip', p.name))
    digest = hashlib.sha256()
    with tempfile.TemporaryDirectory(dir=folder) as stage:
        out = Path(stage) / 'saves.zip'
        with ZipFile(out, 'w', ZIP_DEFLATED, compresslevel=1) as z:
            for path in files:
                name = str(path.relative_to(source))
                data = path.read_bytes()
                digest.update(name.encode() + b'\0' + hashlib.sha256(data).digest())
                z.writestr(name, data)
        key = digest.hexdigest()
        if old and old[-1].stem.endswith(key):
            with ZipFile(old[-1]) as z:
                if z.testzip() is None:
                    print('[Toolkit] Save backup is current', len(files), 'files')
                    return
        with ZipFile(out) as z:
            if z.testzip() is not None:
                raise IOError('Could not verify save backup')
        out.rename(folder / f'{time.time_ns()}-{key}.zip')
        for path in old[:-2]:
            path.unlink()
    print('[Toolkit] Backed up', len(files), 'save files')


def copy_cache(source, target, restore):
    if not source.is_dir() or source.is_symlink() or target.is_symlink():
        return
    target.mkdir(parents=True, exist_ok=True)
    count = 0
    with tempfile.TemporaryDirectory(dir=target) as stage:
        for db in source.glob('shaders_*.db'):
            dest = target / db.name
            if db.is_symlink() or dest.is_symlink() or (restore and any(target.glob(db.name + '*'))):
                continue
            if Path(str(db) + '-wal').exists() and Path(str(db) + '-wal').stat().st_size:
                continue
            temp = Path(stage) / db.name
            shutil.copy2(db, temp)
            with sqlite3.connect(temp.as_uri() + '?immutable=1', uri=True) as conn:
                if conn.execute('PRAGMA quick_check').fetchone() != ('ok',):
                    continue
            conn.close()
            if restore:
                os.link(temp, dest)
            else:
                temp.replace(dest)
            count += 1
        metal = source / 'com.apple.metal'
        dest = target / metal.name
        if metal.is_dir() and not metal.is_symlink() and not dest.is_symlink() and not (restore and dest.exists()):
            temp = Path(stage) / metal.name
            if not any(p.is_symlink() for p in metal.rglob('*')):
                shutil.copytree(metal, temp)
                if dest.exists():
                    dest.rename(Path(stage) / 'previous')
                temp.rename(dest)
                count += 1
    print('[Toolkit] Shader caches', 'restored' if restore else 'saved', count)


def main():
    os.umask(0o077)
    app = os.environ.get('SteamAppId') or os.environ['STEAM_COMPAT_APP_ID']
    if not re.fullmatch('[1-9][0-9]*', app):
        return
    profile = plistlib.loads((ROOT / 'games.plist').read_bytes()).get(app)
    if not profile:
        return
    if sys.argv[1] == 'backup':
        if profile.get('saves'):
            compat = Path(os.environ['STEAM_COMPAT_DATA_PATH'])
            if compat.name != app:
                raise ValueError('Unexpected Steam prefix')
            user = compat / 'pfx/drive_c/users/steamuser'
            backup(local(user, profile['saves']), ROOT / 'Backups' / app)
    else:
        cache = subprocess.check_output(['/usr/bin/getconf', 'DARWIN_USER_CACHE_DIR'], text=True).strip()
        if not cache.startswith('/'):
            raise ValueError('Missing system cache location')
        live = local(Path(cache) / 'dxmt', profile['exe'])
        saved = ROOT / 'Shaders' / app
        if sys.argv[2] == 'prelaunch':
            copy_cache(saved, live, True)
        elif sys.argv[2:4] == ['postexit', '0']:
            copy_cache(live, saved, False)


if __name__ == '__main__':
    main()
