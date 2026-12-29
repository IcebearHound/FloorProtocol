"""Publish one tested Floor Protocol Windows build. No remote writes by default.

Pass --publish to upload missing draft volumes, publish, then read them back.
A second invocation never replaces a file, moves a tag or edits a public release.
"""
import argparse
from bisect import bisect_right
from concurrent.futures import ThreadPoolExecutor, as_completed
from contextlib import ExitStack
import io
import json
from pathlib import Path
import re
import runpy
import subprocess
import sys
import zipfile


HERE = Path(__file__).resolve().parent
REPO = "IcebearHound/FloorProtocol"
REMOTE = f"https://github.com/{REPO}.git"
API = f"repos/{REPO}/releases"
CHUNK = 1024 * 1024


def require(condition, error):
    if not condition:
        raise ValueError(error)


def git(*args):
    return subprocess.check_output(["git", "-C", HERE, *args]).decode("utf8").strip()


def request(method, url, **data):
    command = ["gh", "api", url, "--hostname", "github.com", "--method", method]
    payload = None
    if data:
        command.extend(["--input", "-"])
        payload = json.dumps(data).encode("utf8")
    return json.loads(subprocess.check_output(command, input=payload))


def compare(reader, file):
    with file.open("rb") as expected:
        while block := expected.read(CHUNK):
            require(reader.read(len(block)) == block, f"Data differs: {file.name} before {expected.tell()}")
        require(not reader.read(1), f"Unexpected trailing data: {file.name}")


class Volumes(io.RawIOBase):
    """Seekable view of the split ZIP. Do not stage another multi-GB copy."""
    def __init__(self, streams):
        self.streams = streams
        self.offset = 0
        self.starts = [0]
        for stream in streams:
            self.starts.append(self.starts[-1] + stream.seek(0, 2))

    def seekable(self):
        return True

    def readable(self):
        return True

    def seek(self, offset, whence=0):
        pos = (0, self.offset, self.starts[-1])[whence] + offset
        if pos < 0:
            raise OSError("Seek before start of ZIP")
        self.offset = pos
        return pos

    def readinto(self, buffer):
        index = bisect_right(self.starts, self.offset) - 1
        if index >= len(self.streams):
            return 0
        stream = self.streams[index]
        stream.seek(self.offset - self.starts[index])
        count = stream.readinto(buffer)
        self.offset += count
        return count


def check_zip(parts, root, manifest):
    expected = {"FloorProtocol/" + row["file"]: root / row["file"] for row in manifest["files"]}
    expected["FloorProtocol/build-manifest.json"] = root / "build-manifest.json"
    with ExitStack() as stack:
        files = [stack.enter_context(p.open("rb")) for p in parts]
        reader = stack.enter_context(io.BufferedReader(Volumes(files)))
        archive = stack.enter_context(zipfile.ZipFile(reader))
        require(sorted(archive.namelist()) == sorted(expected), "Unexpected, missing or duplicate file in ZIP")
        for name, file in expected.items():
            require(file.resolve() == file, f"Link in installed release: {name}")
            with archive.open(name) as data:
                compare(data, file)


def inspect_local(root, boot, folder):
    root = root.resolve(strict=True)
    pack = root / "FloorProtocol.pck"
    exe = pack.with_suffix(".exe")
    verify = runpy.run_path(str(HERE / "Verify-GamePackage.py"))
    checks = runpy.run_path(str(HERE / "Pack-GameRelease.py"))
    entries = set()
    features, version = verify["packed_identity"](pack, entries=entries)
    require("five-day-original-v6-preview" in features, "Wrong campaign preset")
    pages = verify["check_player_files"](entries)
    verify["check_installed"](pack, features, pages, version)
    data = checks["read"](root / "build-manifest.json")
    require(re.fullmatch(r"\d+\.\d+\.\d+(?:-[a-zA-Z0-9.]+)?", version), "Unexpected release version")
    require(re.fullmatch(r"[a-f0-9]{40}", data["commit"]), "Need the exact source commit")
    source = git("show", data["commit"] + ":Build/floor-protocol/scripts/game.gd")
    require(f'const VERSION = "{version}"' in source.splitlines() and
            f'const NETWORK_PROTOCOL = {data["protocol"]}' in source.splitlines(), "Wrong source or protocol")
    binaries = [exe, pack, *root.glob("*.dll")]
    if (root / "FloorSakura.exe").is_file():
        binaries.append(root / "FloorSakura.exe")
    stamp = {p.name: [p.stat().st_size, p.stat().st_mtime_ns] for p in binaries}
    log = checks["require_pass"](boot, "run", "", exe, stamp)
    require(f'Godot Engine v{data["engine"]} ' in log and "FLOOR_PROTOCOL_READY " in log,
            "Run the unpacked player with Test-GamePlayer.py --case boot")
    parts = sorted(folder.resolve(strict=True).iterdir())
    require(parts, "No volumes")
    for n, part in enumerate(parts, 1):
        require(part.name == f"FloorProtocol-{version}-Win64.zip.{n:03}" and part.is_file()
                and part.resolve() == part and 0 < part.stat().st_size < 2**31, f"Unexpected volume: {part}")
    check_zip(parts, root, data)
    return data, {p.name: p for p in parts}


def read_back(asset, file):
    """Resume a truncated response at the first byte we have not compared."""
    url = f"{API}/assets/{int(asset['id'])}"
    command = ["gh", "api", url, "--hostname", "github.com", "-H", "Accept: application/octet-stream"]
    size = file.stat().st_size
    print(f"Checking download: {file.name}", flush=True)
    with file.open("rb") as expected:
        for attempt in range(4):
            start = expected.tell()
            headers = []
            if start:
                print(f"Resuming {file.name} at {start}", flush=True)
                headers = ["-H", f"Range: bytes={start}-"]
            with subprocess.Popen(command + headers, stdout=subprocess.PIPE) as response:
                try:
                    while block := response.stdout.read(CHUNK):
                        require(len(block) <= size - expected.tell(), f"Unexpected trailing data: {file.name}")
                        require(expected.read(len(block)) == block, f"Data differs: {file.name} before {expected.tell()}")
                except BaseException:
                    response.terminate()
                    raise
                status = response.wait()
            if expected.tell() == size:
                require(status == 0, f"Failed download: {file.name}")
                break
            # Never skip errors, restart a failed request without progress, or
            # assume a server honoured Range. Compare every returned byte.
            require(expected.tell() > start and attempt < 3,
                    f"Incomplete download: {file.name} at {expected.tell()} of {size} bytes")
    print(f"Matched {file.name} {size}", flush=True)


def check_refs(tag, commit, existing=False):
    require(git("remote", "get-url", "origin") == REMOTE, "Check origin before publishing")
    refs = git("ls-remote", "--refs", "origin", "refs/heads/main", "refs/tags/" + tag)
    remote = {ref: rev for rev, ref in (line.split() for line in refs.splitlines())}
    require(remote.get("refs/heads/main") == git("rev-parse", "origin/main"), "Fetch origin/main first")
    git("merge-base", "--is-ancestor", commit, "origin/main")
    target = remote.get("refs/tags/" + tag)
    require(target == commit or (not target and not existing), f"Check tag {tag}")
    return target


def find_release(tag):
    page = 1
    while True:
        rows = request("GET", f"{API}?per_page=100&page={page}")
        found = [r for r in rows if r["tag_name"] == tag]
        if found:
            return found[0]
        if len(rows) < 100:
            return None
        page += 1


def check_release(row, details, parts, complete=False):
    for key, value in details.items():
        actual = row[key]
        if key == "body":
            actual = (actual or "").replace("\r\n", "\n").strip()
        require(actual == value, f"Different release {key}; review on GitHub")
    uploaded = {}
    for asset in row["assets"]:
        name = asset["name"]
        require(name in parts and name not in uploaded and asset["state"] == "uploaded"
                and asset["size"] == parts[name].stat().st_size, f"Check remote attachment: {name}")
        uploaded[name] = asset
    require(not complete or uploaded.keys() == parts.keys(), "Incomplete release")
    return uploaded


def transfer(names, action, workers):
    if workers == 1:
        for name in names:
            action(name)
        return
    pool = ThreadPoolExecutor(max_workers=workers)
    try:
        tasks = [pool.submit(action, name) for name in names]
        for task in as_completed(tasks):
            task.result()
    finally:
        # Stop queued transfers on failure and wait for active gh processes.
        pool.shutdown(cancel_futures=True)


def deliver(details, parts, publish, workers=1):
    require(workers in (1, 2, 3), "Choose 1 to 3 parallel transfers")
    tag, commit = details["tag_name"], details["target_commitish"]
    target = check_refs(tag, commit)
    info = find_release(tag)
    if not info:
        require(publish and not target, "No matching release; check existing tag or run --publish")
        info = request("POST", API, draft=True, **details)
    url = f"{API}/{int(info['id'])}"
    uploaded = check_release(info, details, parts)

    def download(name):
        read_back(uploaded[name], parts[name])

    if info["draft"]:
        require(publish, "Release is still a draft")

        def upload(name):
            file = parts[name]
            print(f"Uploading {name} {file.stat().st_size}", flush=True)
            subprocess.run(["gh", "release", "upload", tag, str(file), "--repo", "github.com/" + REPO], check=True)

        if workers == 1:
            for name in parts:
                if name in uploaded:
                    download(name)
                else:
                    upload(name)
        else:
            # Validate the old draft's bytes before starting a new batch.
            transfer(uploaded, download, workers)
            transfer((name for name in parts if name not in uploaded), upload, workers)
        info = request("GET", url)
        check_release(info, details, parts, complete=True)
        require(info["draft"], "Draft changed during upload; review on GitHub")
        check_refs(tag, commit)
        # Editing a draft without its tag can give it an untagged-* placeholder.
        request("PATCH", url, draft=False, tag_name=tag, target_commitish=commit)
    info = request("GET", url)
    uploaded = check_release(info, details, parts, complete=True)
    require(not info["draft"] and info["published_at"], "Release was not published")
    check_refs(tag, commit, existing=True)
    transfer(parts, download, workers)
    print("Verified", info["html_url"], commit)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("volumes", type=Path)
    parser.add_argument("--installed", type=Path, required=True, help="Unpacked directory containing FloorProtocol.exe")
    parser.add_argument("--boot", type=Path, required=True, help="Standalone boot report for that unpacked EXE")
    parser.add_argument("--notes", type=Path, required=True, help="Release notes; first line is the title")
    parser.add_argument("--workers", type=int, choices=(1, 2, 3), default=1,
                        help="Concurrent volume uploads and downloads (default: 1)")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--publish", action="store_true", help="Resume or publish the exact matching release")
    mode.add_argument("--verify", action="store_true", help="Check tag, published attachments and bytes; no writes")
    args = parser.parse_args()
    data, parts = inspect_local(args.installed, args.boot, args.volumes)
    version = data["version"]
    title, _, body = args.notes.read_text(encoding="utf-8-sig").strip().partition("\n")
    require(version in title and data["commit"] in body and not re.search(r"(?<![A-Za-z])[A-Za-z]:[\\/]|/Users/|\.codex/", title + "\n" + body),
            "Include version in title and tested commit in body; omit local paths")
    details = dict(tag_name="v" + version, name=title.strip(), body=body.strip(),
                   target_commitish=data["commit"], prerelease="-" in version)
    print("Matched player and ZIP:", details["tag_name"], data["commit"], len(parts), "volumes", flush=True)
    if args.publish or args.verify:
        deliver(details, parts, args.publish, args.workers)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, KeyError, zipfile.BadZipFile, subprocess.CalledProcessError) as exc:
        sys.exit(str(exc))
