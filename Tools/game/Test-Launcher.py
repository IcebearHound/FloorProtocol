"""Offline Icebear integration tests. No real player, GitHub writes or shared caches."""
import base64
import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("channel", Path(__file__).with_name("Publish-Launcher.py"))
channel = importlib.util.module_from_spec(spec)
spec.loader.exec_module(channel)
release = channel.release
VERSION = "2026.12.27.14"
GAME = {"version": "0.14.0-dev.20261227", "protocol": 101}
NOTES = "本层须知 · 0.14.0-dev.20261227\n开发预览版 · 联机协议 101。巡线。"


def qq_record(version, url="https://qfile.qq.com/test"):
    feed = dict(schema=1, games=dict(floor=dict(version=version, url=url)))
    return dict(content=base64.b64encode(json.dumps(feed).encode()).decode())


class LauncherTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory(prefix="fp-channel-test-")
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()

    def test_versions_and_notes(self):
        self.assertGreater(channel.version_key(VERSION), channel.version_key("2026.12.27.9"))
        for bad in ["2026.1.02.3", "2026.2.29.1", "2026.12.27.0", "2026.12.27"]:
            with self.subTest(bad), self.assertRaises(ValueError):
                channel.version_key(bad)
        channel.check_notes(NOTES, GAME, False)
        for bad in [NOTES.replace("101", "1010"), NOTES.replace("101", "10"),
                    NOTES.replace("1227", "12270"), NOTES.replace("开发预览版", ""), NOTES + "\nC:\\tmp"]:
            with self.subTest(bad), self.assertRaises(ValueError):
                channel.check_notes(bad, GAME, False)
        with self.assertRaises(ValueError):
            channel.check_notes(NOTES.replace("开发预览版", "正式版"), GAME, True)

    def test_kit_roundtrip_and_corruption(self):
        source = self.root / "独立 成品"
        source.mkdir()
        notes = self.root / "说明.md"
        notes.write_bytes(NOTES.replace("\n", "\r\n").encode("utf-8-sig"))
        inventory = {}
        for name in ["FloorProtocol.exe", "FloorProtocol.pck", "FloorSakura.exe", "ASSET_CREDITS.md", "licenses/许可.txt"]:
            path = source / name
            path.parent.mkdir(exist_ok=True)
            path.write_bytes(bytes(range(256)) * (18000 if name.endswith("pck") else 1))
            inventory[name] = path.stat().st_size
        data = dict(files=[dict(file=k, bytes=v) for k, v in inventory.items()])
        (source / "build-manifest.json").write_bytes(b"{}")
        inventory["build-manifest.json"] = 2
        dest = self.root / ("floor-" + VERSION)
        args = source, data, dest, VERSION, notes, NOTES
        extra = source / ".icebear.json"
        extra.touch()
        with self.assertRaisesRegex(ValueError, "clean ZIP"):
            channel.package(*args)
        extra.unlink()
        paths, _ = channel.package(*args)
        self.assertEqual(set(paths), {"floor.json", "part-0000.ibp"})
        exe = source / "FloorProtocol.exe"
        exe.write_bytes(b"x" * inventory[exe.name])
        with self.assertRaisesRegex(ValueError, "Data differs"):
            channel.verify(dest, source, inventory, VERSION, NOTES)
        part = paths["part-0000.ibp"]
        with part.open("r+b") as stream:
            stream.write(b"X")
        with self.assertRaisesRegex(ValueError, "Damaged volume"):
            channel.verify(dest, source, inventory, VERSION, NOTES)
        part.unlink()
        with self.assertRaisesRegex(ValueError, "Missing"):
            channel.verify(dest, source, inventory, VERSION, NOTES)

    def test_newer_draft_blocks_stage(self):
        newer = dict(tag_name="floor-2026.12.27.15", draft=True)
        with patch.object(release, "request", return_value=[newer]):
            with self.assertRaisesRegex(ValueError, "higher version"):
                channel.find_channel("floor-" + VERSION, "stage")

    def test_qq_only_build_counts_as_installed(self):
        with patch.object(release, "request", return_value=qq_record("2026.12.28.17")):
            for version in ("2026.12.28.9", "2026.12.28.17"):
                with self.assertRaisesRegex(ValueError, "QQ Flash already offers"):
                    channel.check_qq_version(version)
            channel.check_qq_version("2026.12.28.18")
            channel.check_qq_version("2026.12.29.1")
        with patch.object(release, "request", return_value=qq_record(VERSION, url="")):
            channel.check_qq_version(VERSION)

    def test_verified_channel_advances_only_older_index(self):
        tag = "floor-" + VERSION
        url = f"https://github.com/{release.REPO}/releases/download/{tag}/floor.json"
        asset = dict(name="floor.json", size=31, state="uploaded", browser_download_url=url,
                     digest="sha256:" + "a" * 64, uploader={"login": "not-indexed"})
        row = dict(tag_name=tag, draft=False, prerelease=False, published_at="today", assets=[asset])
        old = dict(schema=1, repository=release.REPO, draft=False, tag_name="floor-2026.12.26.12")
        remote = dict(sha="old", content=base64.b64encode(json.dumps(old).encode()).decode())
        writes = []

        def api(method, path, **payload):
            if method == "GET":
                self.assertEqual(path, channel.CHANNEL + "?ref=main")
                return remote
            self.assertEqual((method, path, payload["branch"], payload["sha"]),
                             ("PUT", channel.CHANNEL, "main", "old"))
            writes.append(json.loads(base64.b64decode(payload["content"])))
            remote.update(sha="new", content=payload["content"])

        with patch.object(release, "request", side_effect=api):
            with self.assertRaisesRegex(ValueError, "not current"):
                channel.sync_index(row, False)
            self.assertFalse(writes)
            channel.sync_index(row, True)
            channel.sync_index(row, True)
            channel.sync_index(row, False)
            self.assertNotIn("uploader", writes[0]["assets"][0])
            self.assertEqual(writes[0]["tag_name"], tag)
            with self.assertRaisesRegex(ValueError, "Review launcher"):
                channel.sync_index(dict(row, prerelease=True), True)
            with self.assertRaisesRegex(ValueError, "Unexpected download"):
                channel.sync_index(dict(row, assets=[dict(asset, browser_download_url="wrong")]), True)
            with self.assertRaisesRegex(ValueError, "public channel"):
                channel.sync_index(dict(row, draft=True), True)
            old["tag_name"] = "floor-2026.12.28.17"
            remote["content"] = base64.b64encode(json.dumps(old).encode()).decode()
            with self.assertRaisesRegex(ValueError, "Review launcher"):
                channel.sync_index(row, True)
            self.assertEqual(len(writes), 1)

    def test_draft_only_upload_and_idempotent_publish(self):
        for stable in (False, True):
            with self.subTest(stable=stable):
                self.exercise_publish(stable)

    def exercise_publish(self, stable):
        paths = {name: self.root / name for name in ("floor.json", "part-0000.ibp")}
        for p in paths.values():
            p.write_bytes(b"data")
        hashes = {name: channel.digest(path) for name, path in paths.items()}
        info = channel.details(VERSION, "a" * 40, NOTES, 1, hashes["floor.json"], stable)
        row = dict(id=25, html_url="test", assets=[])
        history = []
        offered = VERSION

        def api(method, url, **payload):
            if url == channel.QQ_FEED:
                self.assertEqual(method, "GET")
                return qq_record(offered)
            if method == "POST":
                history.append("draft")
                row.update(payload)
            elif method == "PATCH":
                self.assertEqual(payload["tag_name"], info["tag_name"])
                self.assertEqual(payload["target_commitish"], info["target_commitish"])
                self.assertEqual(payload["make_latest"], "false")
                history.append("publish")
                row.update(payload, published_at="today")
            elif url == "repos/" + release.REPO:
                return dict(id=1494105286, private=False, permissions=dict(push=True), full_name=release.REPO)
            elif "?per_page" in url:
                return [row.copy()] if history else []
            return row.copy()

        def upload(cmd, check):
            self.assertTrue(check)
            self.assertNotIn("--clobber", cmd)
            self.assertTrue(row["draft"])
            name = cmd[4].name
            history.append(name)
            row["assets"].append(dict(name=name, size=4, state="uploaded", digest="sha256:" + hashes[name]))

        def run(mode):
            channel.deliver(info, paths, hashes, mode, 1)

        with patch.object(release, "request", side_effect=api) as remote, \
                patch.object(release, "check_refs", return_value=None), \
                patch.object(channel.subprocess, "run", side_effect=upload):
            run("check")
            remote.assert_not_called()
            with self.assertRaisesRegex(ValueError, "QQ Flash already offers"):
                run("stage")
            self.assertEqual(history, [])
            offered = "2026.12.27.9"
            with self.assertRaises(ValueError):
                run("publish")
            run("stage")
            row["assets"].pop()
            with self.assertRaises(ValueError):
                run("publish")
            run("stage")
            self.assertEqual(history, ["draft", "floor.json", "part-0000.ibp", "part-0000.ibp"])
            item = row["assets"][0]
            item["digest"] = "wrong"
            for mode in ["stage", "publish"]:
                with self.assertRaisesRegex(ValueError, "Different remote"):
                    run(mode)
            item["digest"] = "sha256:" + hashes[item["name"]]
            offered = VERSION
            with self.assertRaisesRegex(ValueError, "QQ Flash already offers"):
                run("publish")
            self.assertTrue(row["draft"])
            offered = "2026.12.27.9"
            run("publish")
            offered = VERSION
            run("verify")
            run("publish")
            with self.assertRaisesRegex(ValueError, "public release"):
                run("stage")
            self.assertEqual(history.count("publish"), 1)


if __name__ == "__main__":
    unittest.main()
