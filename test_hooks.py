# SPDX-License-Identifier: GPL-3.0-only
import sqlite3
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile

from hooks import backup, copy_cache, launch_exe, local, save_files


class Hooks(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.game = self.root / 'game'
        self.game.mkdir()
        self.store = self.root / 'store'

    def test_saves_are_distinct_and_limited(self):
        (self.game / 'Saved Games').mkdir()
        for value in ('a', 'b', 'c', 'd', 'd'):
            (self.game / 'Saved Games/slot').write_text(value)
            backup(self.game, self.store)
        data = []
        for path in sorted(self.store.glob('*.zip')):
            with ZipFile(path) as z:
                data.append(z.read('Saved Games/slot'))
        self.assertEqual(data, [b'b', b'c', b'd'])

    def test_auto_discovery_stays_in_game_prefix(self):
        saves = self.game / 'AppData/Local/Studio/Title/Saved/SaveGames'
        saves.mkdir(parents=True)
        (saves / 'profile.dat').write_bytes(b'profile')
        docs = self.game / 'Documents'
        docs.mkdir()
        (docs / 'innocent.txt').touch()
        (docs / 'outside').symlink_to(self.root)
        (docs / 'slot.sav').symlink_to(saves / 'profile.dat')
        self.assertEqual(list(save_files(self.game)), [saves / 'profile.dat'])
        for target in (r'S:\Library\Game\A Game.exe', '/Library/Game/A Game.exe'):
            self.assertEqual(launch_exe(target), 'A Game.exe')

    def test_restore_only_missing_caches(self):
        db = self.game / 'shaders_320.db'
        metal = self.game / 'com.apple.metal'
        metal.mkdir()
        (metal / 'pipeline').write_text('original')
        with sqlite3.connect(db) as conn:
            conn.execute('create table shaders (id integer)')
        conn.close()
        copy_cache(self.game, self.store, False)
        db.unlink()
        (metal / 'pipeline').write_text('new')
        copy_cache(self.store, self.game, True)
        self.assertTrue(db.stat().st_size)
        self.assertEqual((metal / 'pipeline').read_text(), 'new')
        (self.game / 'link').symlink_to(self.store)
        for name in ('../store', 'link', '/tmp'):
            with self.assertRaises(ValueError):
                local(self.game, name)
