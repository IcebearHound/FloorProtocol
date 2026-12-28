"""Collect the game's credits and notices beside a fresh Windows player."""
from pathlib import Path
import re
import shutil
import sys


# Preserve the filenames used by the credits, including the supplied readmes.
NOTICES = {
    "assets/audio/indexed/UI_LICENSE.txt": "UI-Soundpack-CC-BY-4.0.txt",
    "assets/audio/indexed/MUSIC_SOURCE.rtf": "Sounds-From-The-Underground-Source.rtf",
    "assets/audio/menu_horror/README.txt": "Menu-Horror-README.txt",
    "assets/library/neighborhood/jacob/License.txt": "Jacob-License.txt",
    "assets/library/psx_case/SOURCE_Readme.txt": "PSX-Case-ReadMe.txt",
    "assets/food/LICENSE.txt": "Food-LICENSE.txt",
    "assets/ui/adwitr/LICENSE.txt": "HUD-Adwitr-LICENSE.txt",
    "assets/ui/bloodlines/Third-Party Notices.txt": "Bloodlines-Third-Party-Notices.txt",
    "assets/ui/phone_emoji/License.txt": "Phone-Emoji-License.txt",
    "assets/ui/phone_status/License.pdf": "Phone-Status-License.pdf",
    "huaiyin_v6/assets/downtown/License_Standard.txt": "Downtown-License-Standard.txt",
    "addons/retro_horror_fx/LICENSE.txt": "retro_horror_fx/LICENSE.txt",
    "addons/retro_horror_fx/AI_DISCLOSURE.txt": "retro_horror_fx/AI_DISCLOSURE.txt",
    "addons/retro_horror_fx/VERSION.txt": "retro_horror_fx/VERSION.txt",
    "assets/evmeshpro/ReadMe.pdf": "EVMeshPro-ReadMe.pdf",
    "assets/licenses/PolyHaven-license.html": "PolyHaven-license.html",
    "assets/licenses/RetroStyleGames-GermanShepherd.md": "RetroStyleGames-GermanShepherd.md",
    "assets/licenses/local-assets-commercial-use.md": "local-assets-commercial-use.md",
}


def sources(project, engine):
    yield Path(__file__).resolve().parents[2] / "LICENSE", "FloorProtocol-LICENSE.txt"
    for path, name in NOTICES.items():
        yield project / path, name
    for folder, pattern, prefix in (
        ("licenses", "*.txt", ""),
        ("assets/fonts", "*-OFL.txt", "fonts/"),
        ("assets/library/cast/arms", "*.txt", "cast/"),
        ("assets/licenses/library", "*.txt", "library/"),
        ("assets/licenses", "*.txt", ""),
    ):
        files = list((project / folder).glob(pattern))
        if not files:
            raise FileNotFoundError(f"No notices: {folder}/{pattern}")
        for file in files:
            if not file.name.startswith("Godot-"):
                yield file, prefix + file.name
    for name in ("LICENSE", "COPYING.LGPLv2.1", "NOTICE.txt"):
        yield project / "addons/ffmpeg" / name, "ffmpeg/" + name
    for name in ("LICENSE.txt", "COPYRIGHT.txt"):
        yield engine / name, "Godot-" + name


def portable(path):
    text = path.read_text(encoding="utf-8-sig")
    text = re.sub(r"[A-Za-z]:/Users/[^/\n]+/Downloads/", "", text)
    text = text.replace("E:/GameDevelop/Library", "Library")
    if re.search(r"[A-Za-z]:[/\\]Users|\.codex[/\\]", text, re.I):
        raise ValueError(f"Personal path in {path.name}")
    return text


def write_notices(project, engine, dist):
    credits = dist / "ASSET_CREDITS.md"
    folder = dist / "licenses"
    if credits.exists() or folder.exists():
        raise FileExistsError("Choose a new player directory; existing notices will not be overwritten.")
    files = list(sources(project, engine))
    if len({name.casefold() for _, name in files}) != len(files):
        raise ValueError("Notice filenames overlap")
    for source, _ in files:
        if not source.is_file() or not source.stat().st_size:
            raise FileNotFoundError(source)
    attribution = portable(project / credits.name)
    confirmation = "local-assets-commercial-use.md"
    # Carry provenance and license qualifications, not the transcript
    # of an internal conversation. Third-party notices are copied as-is.
    local = portable(project / "assets/licenses" / confirmation)
    private = "用户在本项目对话中明确说明："
    if private not in local or "据此，本项目" not in local:
        raise ValueError("Review the changed local-asset statement before distribution")
    local = local.split(private, 1)[0] + "本项目" + local.split("据此，本项目", 1)[1]
    folder.mkdir()
    for source, name in files:
        target = folder / name
        target.parent.mkdir(parents=True, exist_ok=True)
        if name == confirmation:
            target.write_text(local, encoding="utf-8")
        else:
            shutil.copy2(source, target)
    credits.write_text(attribution, encoding="utf-8")
    print(f"Included credits and {len(files)} notices.")


if __name__ == "__main__":
    write_notices(*map(Path, sys.argv[1:]))
