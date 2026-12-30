"""Build the Icebear channel from the same tested Windows ZIP. Offline by default."""
import argparse
import base64
from concurrent.futures import ThreadPoolExecutor
from contextlib import ExitStack
from datetime import date
import hashlib
import importlib.util
import json
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import zipfile
import zlib

HERE = Path(__file__).resolve().parent
KIT = HERE / "icebear"
FEEDS = "repos/IcebearHound/icebear-launcher/contents/"
QQ_FEED = FEEDS + "qq-flash.json?ref=main"
CHANNEL = FEEDS + "channels/floor.json"
spec = importlib.util.spec_from_file_location("release", HERE / "Publish-GameRelease.py")
release = importlib.util.module_from_spec(spec)
spec.loader.exec_module(release)
require = release.require


def version_key(version):
    require(re.fullmatch(r"20[0-9]{2}\.[1-9][0-9]?\.[1-9][0-9]?\.[1-9][0-9]{0,7}", version),
            "Use YYYY.M.D.BUILD without leading zeros")
    key = tuple(map(int, version.split(".")))
    date(*key[:3])
    return key


def check_notes(notes, data, stable):
    lines = notes.splitlines()
    version = re.escape(data["version"])
    require(len(lines) >= 2 and re.search(rf"(?<![\w.-]){version}(?![\w.-])", lines[0]),
            "Include the full game version on the first line")
    require(re.search(rf"协议\s*[:：]?\s*{int(data['protocol'])}(?!\d)", lines[1]),
            "Include the exact network protocol on line two")
    require(("开发预览版" in lines[1]) == (not stable), "Check preview label on line two")
    require(not stable or re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", data["version"]),
            "A development build must remain a preview")
    require(not re.search(r"(?<![A-Za-z])[A-Za-z]:[\\/]|/Users/|\.codex/", notes), "Remove local paths")


def digest(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def verify(folder, source, inventory, version, notes):
    """Check the kit's raw DEFLATE blocks against the actual files, including on retries."""
    manifest = folder / "floor.json"
    m = json.loads(manifest.read_bytes())
    require(m["version"] == version and m["notes"] == notes, "Version or notes changed; use a new build")
    require({f["path"]: f["size"] for f in m["files"]} == inventory, "Different launcher inventory")
    parts = {p["name"]: folder / p["name"] for p in m["parts"]}
    paths = {**parts, "floor.json": manifest}
    require(set(folder.iterdir()) == set(paths.values()), "Missing or unexpected package file")
    hashes = {"floor.json": digest(manifest)}
    for part in m["parts"]:
        path = parts[part["name"]]
        require(path.stat().st_size == part["size"] <= 96 * 1024**2 and digest(path) == part["hash"],
                f"Damaged volume: {path.name}")
        hashes[path.name] = part["hash"]
    with ExitStack() as stack:
        streams = [stack.enter_context(p.open("rb")) for p in parts.values()]
        for entry in m["files"]:
            name = entry["path"]
            complete = hashlib.sha256()
            with (source / name).open("rb") as original:
                for b in entry["blocks"]:
                    stream = streams[b["pack"]]
                    require(stream.tell() == b["offset"], "Unexpected block offset")
                    decoder = zlib.decompressobj(-15)
                    block = decoder.decompress(stream.read(b["length"]), b["size"] + 1)
                    require(decoder.eof and not decoder.unused_data and len(block) == b["size"]
                            and hashlib.sha256(block).hexdigest() == b["hash"], f"Bad block in {name}")
                    require(original.read(len(block)) == block, f"Data differs: {name}")
                    complete.update(block)
                require(not original.read(1) and complete.hexdigest() == entry["hash"], f"Bad file: {name}")
    print(f"Verified {len(inventory)} files, {len(parts)} volumes: {manifest}", flush=True)
    return paths, hashes


def package(source, data, folder, version, notes_path, notes):
    inventory = {f["file"]: f["bytes"] for f in data["files"]}
    inventory["build-manifest.json"] = (source / "build-manifest.json").stat().st_size
    require({p.relative_to(source).as_posix(): p.stat().st_size for p in source.rglob("*") if p.is_file()}
            == inventory, "Expected only tested player files; use a clean ZIP extraction")
    require(not folder.is_relative_to(source) and not source.is_relative_to(folder),
            "Keep launcher output separate from the player")
    with tempfile.TemporaryDirectory(prefix="fp-icebear-") as tmp:
        subprocess.run(["powershell.exe", "-NoProfile", "-NonInteractive", "-File",
                        KIT / "tools/build-pack.ps1", "-OutputDirectory", tmp], check=True)
        exe = Path(tmp) / "Pack.exe"
        if not (folder / "floor.json").exists():
            subprocess.run([exe, "floor", version, source, folder, notes_path], check=True)
        subprocess.run([exe, "--check", source, folder], check=True)
    return verify(folder, source, inventory, version, notes)


def details(version, commit, notes, count, checksum, stable):
    title = f"本层须知 · FLOOR PROTOCOL  {version}  /  Windows x64"
    if not stable:
        title += " · 启动器开发预览版"
    body = (notes + "\n\n### Windows x64\n\n"
            "使用 [冰熊启动器](https://github.com/IcebearHound/icebear-launcher/releases/latest) 下载和更新。"
            f"离线安装时，请将本页的 **floor.json** 和全部 **{count}** 个 .ibp 分卷放入同一个目录，"
            "在启动器中选择「导入安装包」并打开清单。保留文件原名，无需手动合并。"
            "\n\n分卷包含完整游戏和许可。清单 SHA-256  \n" + checksum)
    return dict(tag_name="floor-" + version, name=title, body=body, target_commitish=commit, prerelease=not stable)


def check_qq_version(version):
    """A QQ-only build may already be installed even if it has no floor-* tag."""
    record = release.request("GET", QQ_FEED)
    feed = json.loads(base64.b64decode(record["content"]))
    require(feed["schema"] == 1, "Check the launcher QQ Flash feed format")
    floor = feed["games"].get("floor", {})
    if floor.get("url") or (floor.get("direct") or {}).get("url"):
        offered = floor["version"]
        require(version_key(version) > version_key(offered),
                f"QQ Flash already offers {offered}; choose a higher launcher version")


def find_channel(tag, mode):
    key = version_key(tag.removeprefix("floor-"))
    page, match = 1, None
    while True:
        rows = release.request("GET", f"{release.API}?per_page=100&page={page}")
        for row in rows:
            name = row["tag_name"]
            if name == tag:
                require(match is None, "Duplicate channel release")
                match = row
            elif mode != "verify" and re.fullmatch(r"floor-[0-9]+(?:\.[0-9]+){1,3}", name):
                require(tuple(map(int, name[6:].split("."))) < key, f"Choose a higher version than {name}")
        if len(rows) < 100:
            return match
        page += 1


def sync_index(row, publish):
    """Mirror an already verified public release for clients without release-list access."""
    tag = row["tag_name"]
    require(tag.startswith("floor-") and not row["draft"] and row["published_at"], "Expected public channel")
    version = version_key(tag[6:])
    keys = ("name", "size", "state", "browser_download_url", "digest")
    assets = [{k: a[k] for k in keys} for a in sorted(row["assets"], key=lambda a: a["name"])]
    for item in assets:
        url = f"https://github.com/{release.REPO}/releases/download/{tag}/{item['name']}"
        require(item["browser_download_url"] == url, "Unexpected download URL")
    expected = dict(schema=1, repository=release.REPO, tag_name=tag, draft=False,
                    prerelease=row["prerelease"], assets=assets)

    def read():
        file = release.request("GET", CHANNEL + "?ref=main")
        return file["sha"], json.loads(base64.b64decode(file["content"]))

    sha, old = read()
    if old != expected:
        require(publish, "The launcher index is not current")
        require(old["schema"] == 1 and old["repository"] == release.REPO and not old["draft"]
                and old["tag_name"].startswith("floor-") and version_key(old["tag_name"][6:]) < version,
                "Review launcher index before replacing it")
        # The blob ID prevents racing an update to this channel.
        data = json.dumps(expected, separators=(",", ":")).encode()
        release.request("PUT", CHANNEL, message="Update game channel " + tag, branch="main",
                        sha=sha, content=base64.b64encode(data).decode())
        require(read()[1] == expected, "Check launcher index after upload")
    print("Verified launcher index", tag)


def deliver(info, paths, hashes, mode, workers, index=False):
    if mode == "check":
        return
    tag, commit = info["tag_name"], info["target_commitish"]
    meta = release.request("GET", "repos/" + release.REPO)
    require(meta["id"] == 1494105286 and not meta["private"] and meta["full_name"] == release.REPO,
            "Unexpected repository")
    require(mode == "verify" or meta["permissions"]["push"], "Need repository write access")
    target = release.check_refs(tag, commit)
    row = find_channel(tag, mode)
    if mode in ("stage", "publish") and (not row or row["draft"]):
        check_qq_version(tag.removeprefix("floor-"))
    if not row:
        require(mode == "stage" and not target, "Stage and test a new draft first")
        row = release.request("POST", release.API, draft=True, **info)
    url = f"{release.API}/{int(row['id'])}"

    def checked(record, complete=True):
        uploaded = release.check_release(record, info, paths, complete=complete)
        for name, asset in uploaded.items():
            require(asset.get("digest") == "sha256:" + hashes[name], f"Different remote asset: {name}")
        return uploaded

    if mode == "stage":
        require(row["draft"], "Never edit a public release")
        uploaded = checked(row, complete=False)

        def upload(name):
            subprocess.run(["gh", "release", "upload", tag, paths[name],
                            "--repo", "github.com/" + release.REPO], check=True)

        with ThreadPoolExecutor(max_workers=workers) as pool:
            list(pool.map(upload, [name for name in paths if name not in uploaded]))
        row = release.request("GET", url)
        checked(row)
        require(row["draft"], "Draft changed while staging")
        print("All staged files verified. Test offline import, saves and multiplayer before publishing.")
        return

    checked(row)
    if row["draft"]:
        require(mode == "publish", "Still a draft")
        release.check_refs(tag, commit)
        release.request("PATCH", url, draft=False, tag_name=tag, target_commitish=commit,
                        make_latest="false")  # Keep the playable ZIP as Latest, not launcher blocks.
        row = release.request("GET", url)
        checked(row)
    require(not row["draft"] and row["published_at"], "Release was not published")
    release.check_refs(tag, commit, existing=True)
    print("Verified", row["html_url"], commit)
    if index:
        sync_index(row, mode == "publish")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("volumes", type=Path, help="Directory containing only the original ZIP volumes")
    parser.add_argument("--installed", required=True, type=Path, help="Clean extraction containing FloorProtocol.exe")
    parser.add_argument("--boot", required=True, type=Path, help="Boot report for this unpacked player")
    parser.add_argument("--version", required=True, help="Increasing launcher version YYYY.M.D.BUILD")
    parser.add_argument("--notes", required=True, type=Path, help="Short UTF-8 launcher notes")
    parser.add_argument("--output", type=Path, default=KIT / "out", help="Parent of floor-<version>")
    parser.add_argument("--mode", choices=["check", "stage", "publish", "verify"], default="check")
    parser.add_argument("--workers", type=int, choices=range(1, 9), default=4)
    parser.add_argument("--stable", action="store_true", help="Explicitly release a tested stable version")
    parser.add_argument("--sync-index", action="store_true",
                        help="Publish or verify the launcher repository's existing floor channel index")
    args = parser.parse_args()
    require(not args.sync_index or args.mode in ("publish", "verify"),
            "Use --sync-index only with publish or verify")
    version_key(args.version)
    source = args.installed.resolve(strict=True)
    folder = (args.output / ("floor-" + args.version)).resolve()
    require(not folder.is_relative_to(args.volumes.resolve()), "Keep output outside the ZIP directory")
    notes = args.notes.read_text(encoding="utf-8-sig").strip()
    data, _ = release.inspect_local(source, args.boot, args.volumes)
    check_notes(notes, data, args.stable)
    paths, hashes = package(source, data, folder, args.version, args.notes, notes)
    info = details(args.version, data["commit"], notes, len(paths) - 1, hashes["floor.json"], args.stable)
    deliver(info, paths, hashes, args.mode, args.workers, args.sync_index)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, zipfile.BadZipFile, zlib.error, subprocess.CalledProcessError) as exc:
        sys.exit(str(exc))
