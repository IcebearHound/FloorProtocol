"""Offline format/installer tests. No engine, real executable or game saves."""
import hashlib
from pathlib import Path
import runpy
import struct
import subprocess
import tempfile
import unittest
import zipfile

import build

packed = runpy.run_path(str(build.HERE.parent / "Verify-GamePackage.py"))["packed_file"]


def field(data):
    return struct.pack("<I", len(data)) + data


def fixture(folder, extra=None):
    folder.mkdir()
    for name in ("FloorProtocol.exe", "FloorSakura.exe", "ASSET_CREDITS.md", "a.dll", "save.dat",
                 "licenses/中文/license.txt"):
        path = folder / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(b"inert test fixture")
    settings = b"ECFG" + struct.pack("<I", 2)
    for key, value in [(b"_custom_features", b"five-day-original-v6-preview"),
                       (b"application/config/version", b"0.0.1")]:
        settings += field(key) + field(struct.pack("<I", 4) + field(value))
    entries = {"project.binary": settings, "data/story.json": b"{}",
               "scripts/a.gd.remap": b'[remap]\n\npath="res://scripts/a.gdc"\n',
               "scripts/a.gdc": b"old", "assets/keep": b"keep"}
    entries.update(extra or {})
    body = bytearray(112)
    index = struct.pack("<I", len(entries))
    for name, data in entries.items():
        index += field(name.encode().ljust((len(name)+3)//4*4, b"\0"))
        index += struct.pack("<QQ16sI", len(body)-112, len(data), hashlib.md5(data).digest(), 0)
        body.extend(data)
        body.extend(bytes(-len(body) % 16))
    struct.pack_into("<4s5IQQ", body, 0, b"GDPC", 4, 4, 9, 0, 2, 112, len(body))
    (folder / "FloorProtocol.pck").write_bytes(body + index)


class PatchTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.base = self.root / "原版 test"
        fixture(self.base)
        self.project = self.root / "project"
        self.files = ["data/story.json", "scripts/a.gd"]
        for name, data in zip(self.files, [b'{"day":2}', b"extends Node\n"]):
            path = self.project / name
            path.parent.mkdir(parents=True)
            path.write_bytes(data)
        self.out = self.root / "FloorProtocol-fix1"
        self.pack = self.base / "FloorProtocol.pck"

    def prepare(self):
        archive = self.root / "patch.zip"
        build.build(self.base, self.project, self.files, "fix1", archive)
        with zipfile.ZipFile(archive) as z:
            z.extractall(self.base)

    def install(self, success):
        proc = subprocess.run(["powershell.exe", "-NoProfile", "-File",
                               self.base / "Patch-fix1/Install.ps1"], capture_output=True)
        self.assertEqual(proc.returncode == 0, success, proc.stderr)
        self.assertFalse(list(self.root.glob(".fp-*")))

    def test_install(self):
        old = self.pack.read_bytes()
        self.prepare()
        self.install(True)
        target = self.out / self.pack.name
        entries = set()
        self.assertEqual(packed(target, "assets/keep", entries=entries), b"keep")
        self.assertFalse(entries & {"scripts/a.gd.remap", "scripts/a.gdc"})
        for name in self.files:
            self.assertEqual(packed(target, name), (self.project / name).read_bytes())
        self.assertFalse((self.out / "save.dat").exists())
        self.assertTrue((self.out / "licenses/中文/license.txt").exists())
        self.install(False)
        self.assertEqual(old, self.pack.read_bytes())
        with self.assertRaisesRegex(ValueError, "No changed"):
            build.make_tail(target, self.project, self.files)

    def test_corruption(self):
        self.prepare()
        old = self.pack.read_bytes()
        self.pack.write_bytes(b"X" + old[1:])
        self.install(False)
        self.assertFalse(self.out.exists())
        self.pack.write_bytes(old)
        dll = self.base / "a.dll"
        original = dll.read_bytes()
        dll.write_bytes(b"other engine")
        self.install(False)
        self.assertFalse(self.out.exists())
        dll.write_bytes(original)
        (self.base / "Patch-fix1/delta.bin").write_bytes(b"broken")
        self.install(False)
        self.assertFalse(self.out.exists())
        self.assertEqual(self.pack.read_bytes(), old)

    def test_rejected(self):
        (self.project / self.files[0]).write_bytes(b"{")
        (self.project / "data/new.json").write_bytes(b"{}")
        (self.project / self.files[1]).write_bytes(b'const a = preload("res://missing.png")')
        for name in ["../bad", "scripts/game.gd", "data/story.json", "scene.tscn",
                     "data/new.json", "scripts/a.gd"]:
            with self.assertRaises(ValueError):
                build.make_tail(self.pack, self.project, [name])


if __name__ == "__main__":
    unittest.main()
