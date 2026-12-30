"""Offline checks only. Engine calls are intercepted; all PCKs are synthetic."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import incremental as inc
from test_patch import fixture, packed

EVENTS = "data/five_day_events.json"
CATALOG = "scripts/campaign/item_catalog.gd"
HEADER = b"GDSCe\0\0\0\x04\0\0\0"
REMAP = f'[remap]\n\npath="res://{CATALOG}c"\n'.encode()


class IncrementalTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name).resolve() / "增量 test"
        self.project = self.root / "project"
        self.editor = self.root / "editor"
        self.shaders = self.root / "shaders"
        self.base = self.root / "base"
        self.output = self.root / "result"
        self.shaders.mkdir(parents=True)
        self.editor.write_bytes(b"not an engine")
        (self.root / "template").write_bytes(b"not a template")
        for name, text in {
            CATALOG: "extends RefCounted\nconst COST=10\n",
            EVENTS: '{"day":1}',
            "scripts/game.gd": 'const VERSION = "0.0.1"\n',
            "export_presets.cfg": f'[preset.0]\nname="{inc.PRESET}"\n[preset.0.options]\n'
                                  'custom_template/release="../template"\n',
        }.items():
            file = self.project / name
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_text(text, encoding="utf8")
        fixture(self.base, {EVENTS: b'{"day":1}', CATALOG + ".remap": REMAP,
                            CATALOG + "c": HEADER + b"old!"})
        (self.shaders / "file_cache").write_text("shader/name\n")
        (self.shaders / "inputs.json").write_text(json.dumps(inc.snapshot(self.project, self.editor)))
        inc.save(self.project, self.editor, self.base, self.shaders)
        (self.shaders / "file_cache").unlink()

    def attempt(self):
        inc.attempt(self.project, self.editor, self.output, self.shaders)

    @patch("incremental.subprocess.run")
    def test_cumulative(self, engine):
        data = self.project / EVENTS
        old = data.stat()
        data.write_bytes(b'{"day":2}')
        os.utime(data, ns=(old.st_atime_ns, old.st_mtime_ns))
        self.attempt()
        engine.assert_not_called()
        self.assertEqual(packed(self.output / inc.PCK, EVENTS), data.read_bytes())
        self.assertEqual((self.shaders / "file_cache").read_text(), "shader/name\n")
        self.assertFalse((self.output / "save.dat").exists())
        self.assertEqual((self.output / "a.dll").read_bytes(), (self.base / "a.dll").read_bytes())
        self.assertFalse((self.output / "FloorSakura.exe").exists())  # rebuilt by Build-Game

        script = self.project / CATALOG
        script.write_text("extends RefCounted\nconst COST=12\n")
        self.output = self.root / "result2"
        self.output.mkdir()

        def fake(args, **options):
            self.assertEqual(args[0], self.editor)
            if "--export-pack" in args:
                subset = options["cwd"]
                self.assertNotEqual(subset, self.project)
                self.assertEqual((subset / CATALOG).read_bytes(), script.read_bytes())
                self.assertFalse((subset / EVENTS).exists())
                stub = self.root / "tokenizer"
                fixture(stub, {CATALOG + "c": HEADER + b"new!"})
                shutil.copyfile(stub / inc.PCK, args[-1])
            else:
                self.assertEqual(args[-3:], ["--check-only", "--script", "res://" + CATALOG])
            return subprocess.CompletedProcess(args, 0, b"")

        engine.side_effect = fake
        self.attempt()
        self.assertEqual(engine.call_count, 2)
        target = self.output / inc.PCK
        entries = set()
        self.assertEqual(packed(target, CATALOG + "c", entries=entries), HEADER + b"new!")
        self.assertNotIn(CATALOG, entries)
        self.assertEqual(packed(target, CATALOG + ".remap"), REMAP)
        self.assertEqual(packed(target, EVENTS), data.read_bytes())
        self.assertEqual(packed(target, "assets/keep"), b"keep")
        self.assertEqual(packed(self.base / inc.PCK, CATALOG + "c"), HEADER + b"old!")
        self.assertEqual(packed(self.base / inc.PCK, EVENTS), b'{"day":1}')

    def test_misses(self):
        for name in ["new.tscn", "scripts/game.gd", CATALOG, "../template", EVENTS]:
            path = self.project / name
            original = path.read_bytes() if path.exists() else None
            path.write_bytes(b'{"version":3}' if name == EVENTS else
                             b'extends Node\nconst Art=preload("res://new.png")\n')
            with self.assertRaises(inc.Miss):
                self.attempt()
            if original is None:
                path.unlink()
            else:
                path.write_bytes(original)
                # The original template/game stamp changed too. Reseed for each case.
                (self.shaders / "inputs.json").write_text(json.dumps(inc.snapshot(self.project, self.editor)))
                (self.shaders / "file_cache").write_text("shader/name\n")
                inc.save(self.project, self.editor, self.base, self.shaders)
        (self.base / inc.PCK).unlink()
        with self.assertRaises(inc.Miss):
            self.attempt()
        self.assertFalse(self.output.exists())

    @patch("incremental.subprocess.run")
    def test_errors_not_misses(self, engine):
        script = self.project / CATALOG
        script.write_text("extends RefCounted\nconst COST=\n")
        engine.return_value = subprocess.CompletedProcess([], 0, b"SCRIPT ERROR: parse failed")
        with self.assertRaisesRegex(RuntimeError, "parse failed"):
            self.attempt()
        self.assertFalse(self.output.exists())
        self.assertFalse(list(self.root.glob(".fp-incremental-*")))

    def test_no_seed_on_drift(self):
        cache = self.project / inc.CACHE
        original = cache.read_bytes()
        (self.project / EVENTS).write_text('{"day":2}')
        with self.assertRaisesRegex(RuntimeError, "Sources changed"):
            inc.save(self.project, self.editor, self.base, self.shaders)
        self.assertEqual(cache.read_bytes(), original)

    def test_reject_wrong_script_format(self):
        with self.assertRaisesRegex(ValueError, "Wrong script format"):
            inc.rewrite(self.base / inc.PCK, self.output, self.project, [CATALOG],
                        {CATALOG: b"not native GDScript tokens"})
        self.assertFalse(self.output.exists())

    def test_strict_entry_never_prepares_on_miss(self):
        # Run only the cache-miss branch with an inert editor and no real preparation tools.
        tool = self.root / "tools"
        (tool / "patches").mkdir(parents=True)
        for name in ["Build-Game.ps1", "Verify-GamePackage.py", "patches/build.py", "patches/incremental.py"]:
            shutil.copyfile(inc.HERE.parent / name, tool / name)
        (tool / "Prepare-Game.Stage.ps1").write_text(
            'function Wait-EngineFence {}\nfunction Remove-PreparationTemp($Path) {}\n')
        (self.project / inc.CACHE).unlink()
        env = {**os.environ, "TEMP": str(self.root), "TMP": str(self.root)}
        result = subprocess.run(["powershell.exe", "-NoProfile", "-File", tool / "Build-Game.ps1",
                                 "-ReleaseBundle", "-IncrementalOnly", "-OutputExecutable",
                                 self.output / "FloorProtocol.exe", "-Godot", self.editor,
                                 "-Python", os.sys.executable, "-ProjectRoot", self.project],
                                env=env, capture_output=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(b"Stopped before full preparation", result.stderr)
        self.assertFalse(self.output.exists())


if __name__ == "__main__":
    unittest.main()
