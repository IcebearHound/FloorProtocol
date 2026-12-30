"""Build-Game.ps1 backend. Reuse only a locally verified full export, never a delta."""
import argparse
import configparser
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile

from build import HERE, invalid_constant, make_tail, verify

CACHE = "qa/offline-preparation/incremental-v1.json"
PRESET = "Five Day Original v6 Preview"
PCK = "FloorProtocol.pck"
# Post-static controllers (startup_scene_cache.gd), live inventory and story data.
# In particular, do not reuse the bake after moving chapter_director.ORIGIN.
LIVE = {"data/five_day_events.json", "data/five_day_broadcast.json",
        "scripts/interaction_feedback.gd", "scripts/startup.gd"}
LIVE.update("scripts/campaign/" + name + ".gd" for name in (
    "five_day_interaction", "five_day_phone", "five_day_recovery", "five_day_rules",
    "five_day_workflow", "handbook", "task_focus", "item_introduction",
    "item_catalog", "food_catalog", "campaign_inventory", "five_day_broadcast",
))
SCRIPT_PRESET = """[preset.0]
name="Scripts"
platform="Windows Desktop"
runnable=false
dedicated_server=false
custom_features="five-day-original-v6-preview"
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path=""
script_export_mode=2

[preset.0.options]
shader_baker/enabled=false
"""


class Miss(Exception):
    """An unsafe reuse request, not a compile or verification error."""


def stamp(stat):
    return [stat.st_size, stat.st_mtime_ns, stat.st_ctime_ns]


def snapshot(project, editor):
    if (project / "qa/offline-preparation/import-recovery").exists():
        raise RuntimeError("Review the pending texture import recovery before exporting")
    cfg = configparser.ConfigParser(interpolation=None)
    cfg.read(project / "export_presets.cfg", encoding="utf-8-sig")
    preset, = [s for s in cfg.sections() if cfg[s].get("name") == json.dumps(PRESET)]
    template = (project / json.loads(cfg[preset + ".options"]["custom_template/release"])).resolve()
    files = {}
    for path in [editor, template, HERE / "incremental.py", HERE / "build.py",
                 HERE.parent / "Build-Game.ps1", *HERE.parent.glob("Prepare-Game*.ps1")]:
        files[str(path)] = stamp(path.stat())

    def visit(folder, prefix):
        with os.scandir(folder) as children:
            for item in children:
                key = prefix + item.name
                if not prefix and (key in (".godot", ".git", "qa", "backups", "revisions", "playable")
                                   or key.startswith(("playable-v", "playable-five-day-"))):
                    continue
                if item.is_dir():
                    if item.is_symlink() or getattr(item.stat(follow_symlinks=False), "st_reparse_tag", 0):
                        raise Miss(f"Linked project directory: {key}")
                    visit(item.path, key + "/")
                elif key in LIVE or key.endswith((".gd", ".godot", ".cfg")):
                    # Compare actual source even for same-length edits with restored timestamps.
                    data = Path(item.path).read_bytes()
                    surface = []
                    if key.endswith(".json"):
                        source = data.decode("utf-8-sig")
                        value = json.loads(source, parse_constant=invalid_constant)
                        surface = [value.get("version"), sorted(set(re.findall(r'res://[^"]+', source)))]
                    elif key in LIVE:
                        surface = re.findall(
                            r"(?m)^\s*(?:class_name\b|extends\b|@export|@tool|@icon|const\s+VERSION\b).*"
                            r"|res://[^\"'\n]+", data.decode("utf-8-sig"))
                    files[key] = [hashlib.blake2s(data).hexdigest(), surface]
                else:
                    files[key] = stamp(item.stat())

    visit(project, "")
    return files


def binaries(base):
    paths = [base / "FloorProtocol.exe", base / PCK, *base.glob("*.dll")]
    if any(p.resolve() != p or not p.is_file() for p in paths):
        raise Miss("Base player is missing or linked")
    return {p.name: stamp(p.stat()) for p in paths}


def changes(old, current):
    changed = []
    for key in sorted(old.keys() | current.keys()):
        if old.get(key) == current.get(key):
            continue
        if key not in LIVE or key not in old or key not in current or old[key][1] != current[key][1]:
            raise Miss(f"Full export required: {key}")
        changed.append(key)
    return changed


def compile_scripts(editor, project, scripts, work):
    if not scripts:
        return {}
    env = os.environ.copy()
    for key in ("APPDATA", "LOCALAPPDATA"):
        (work / key).mkdir()
        env[key] = str(work / key)

    def invoke(root, log_name, *args):
        log = work / log_name
        result = subprocess.run([editor, "--headless", "--log-file", log, "--path", root, *args], cwd=root,
                                env=env, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        text = result.stdout.decode("utf-8", errors="replace")
        if log.is_file():
            text += log.read_text(encoding="utf8", errors="replace")
        if result.returncode or "ERROR:" in text or "leaked at exit" in text:
            raise RuntimeError(f"Godot failed: {args}\n{text[-4000:]}")

    # Check in the real project so preloads resolve. Tokenize only edited scripts
    # in a disposable project, not the game's all-resources export preset.
    subset = work / "scripts-only"
    subset.mkdir()
    (subset / "project.godot").write_text('config_version=5\n[application]\nconfig/name="Scripts"\n')
    (subset / "export_presets.cfg").write_text(SCRIPT_PRESET)
    for name in scripts:
        invoke(project, Path(name).name + ".log", "--check-only", "--script", "res://" + name)
        dest = subset / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(project / name, dest)
    pack = work / "scripts.pck"
    invoke(subset, "export.log", "--export-pack", "Scripts", pack)
    return {name: verify["packed_file"](pack, name + "c") for name in scripts}


def rewrite(base, target, project, names, tokens):
    if not names:
        shutil.copyfile(base, target)
        return
    cut, directory, tail, changed = make_tail(base, project, names, tokens=tokens)
    with base.open("rb") as src, target.open("xb") as dest:
        dest.write(src.read(32))
        dest.write(struct.pack("<Q", directory))
        src.seek(40)
        while src.tell() < cut:
            block = src.read(min(8 << 20, cut - src.tell()))
            if not block:
                raise ValueError("Truncated base pack")
            dest.write(block)
        dest.write(tail)
    for name in changed:
        expected = tokens[name[:-1]] if name.endswith(".gdc") else (project / name).read_bytes()
        if verify["packed_file"](target, name) != expected:
            raise ValueError(f"Incorrect incremental output: {name}")


def attempt(project, editor, output, shaders):
    cache = project / CACHE
    if not cache.is_file():
        raise Miss("No verified full export cached")
    seed = json.loads(cache.read_text(encoding="utf8"))
    base = Path(seed["base"])
    if seed["project"] != str(project) or binaries(base) != seed["binaries"]:
        raise Miss("Full export moved or modified")
    current = snapshot(project, editor)
    names = changes(seed["files"], current)
    print("Reusing prepared world, shaders and player. Changed:", names, flush=True)
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent, prefix=".fp-incremental-") as folder:
        work = Path(folder)
        scripts = [name for name in names if name.endswith(".gd")]
        tokens = compile_scripts(editor, project, scripts, work)
        stage = work / "player"
        stage.mkdir()
        for name in seed["binaries"]:
            if name != PCK:
                shutil.copyfile(base / name, stage / name)
        rewrite(base / PCK, stage / PCK, project, names, tokens)
        if binaries(base) != seed["binaries"] or snapshot(project, editor) != current:
            raise RuntimeError("Inputs changed during export; discarding staged output")
        (shaders / "file_cache").write_text(seed["shaders"], encoding="ascii")
        if output.exists():
            # Build-Game also permits an existing empty output directory.
            if any(output.iterdir()):
                raise FileExistsError(output)
            for path in stage.iterdir():
                path.rename(output / path.name)
        else:
            stage.rename(output)


def save(project, editor, output, shaders):
    observed = json.loads((shaders / "inputs.json").read_text(encoding="utf8"))
    if snapshot(project, editor) != observed:
        raise RuntimeError("Sources changed during full export; cannot seed incremental cache")
    seed = dict(project=str(project), base=str(output), files=observed,
                binaries=binaries(output), shaders=(shaders / "file_cache").read_text(encoding="ascii"))
    cache = project / CACHE
    cache.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=cache.parent, delete=False, mode="w", encoding="utf8") as f:
        pending = Path(f.name)
        json.dump(seed, f, ensure_ascii=False)
    try:
        pending.replace(cache)
    finally:
        pending.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode", choices=("attempt", "observe", "save"))
    for name in ("project", "editor", "output", "shaders"):
        parser.add_argument(name, type=lambda s: Path(s).resolve())
    args = parser.parse_args()
    if args.mode == "attempt":
        try:
            attempt(args.project, args.editor, args.output, args.shaders)
        except Miss as reason:
            print("Incremental miss:", reason)
    elif args.mode == "observe":
        state = snapshot(args.project, args.editor)
        (args.shaders / "inputs.json").write_text(json.dumps(state), encoding="utf8")
    else:
        save(args.project, args.editor, args.output, args.shaders)


if __name__ == "__main__":
    main()
