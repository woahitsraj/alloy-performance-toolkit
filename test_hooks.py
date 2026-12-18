import sqlite3
import tempfile
import unittest
from pathlib import Path
from zipfile import ZipFile

from hooks import backup, copy_cache, local


class Hooks(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.game = self.root / 'game'
        self.game.mkdir()
        self.store = self.root / 'store'

    def test_saves_are_distinct_and_limited(self):
        for value in ('a', 'b', 'c', 'd', 'd'):
            (self.game / 'slot').write_text(value)
            backup(self.game, self.store)
        data = []
        for path in sorted(self.store.glob('*.zip')):
            with ZipFile(path) as z:
                data.append(z.read('slot'))
        self.assertEqual(data, [b'b', b'c', b'd'])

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
