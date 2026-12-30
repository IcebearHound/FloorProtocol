"""Floor 07 | Heel, hem, and something wet. One-shot positional Foley.

Rebuild with 'py heels.py' with NumPy, sole_cuts.wav and the game's water treads.
The source edits are isolated from two original Sound effects takes; the
unsliced recordings, private continuation states and previews stay outside
the project. The room and the supporting floor are selected at runtime.
"""
from pathlib import Path
from math import pi
import hashlib
import wave
import numpy as np

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[2] / "Build/floor-protocol"
FOLDER = PROJECT / "assets/audio/footfalls"
REEL = HERE / "sole_cuts.wav"
RATE = 48000
LENGTH = round(.46 * RATE)
T = np.arange(LENGTH) / RATE
F = np.fft.rfftfreq(2 * LENGTH, d=1 / RATE)
# The reels contain four performances per gesture, left-right-left-right.
GESTURES = ("boot", "buckle", "heel", "cloth", "rub", "palm", "shale")
ROLES = ("brute", "listener", "watcher", "stalker", "gaze", "alley", "courier", "visitor")


def read(path):
    with wave.open(str(path), "rb") as f:
        assert f.getsampwidth() == 2 and f.getframerate() == RATE
        data = np.frombuffer(f.readframes(f.getnframes()), "<i2")
        return data.reshape(-1, f.getnchannels()).mean(axis=1) / 32768.


def save(path, signal):
    assert np.max(abs(signal)) < 1
    with wave.open(str(path), "wb") as out:
        out.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        out.writeframes(np.rint(32767 * signal).astype("<i2").tobytes())


def edge(t, start, end):
    return .5 - .5 * np.cos(pi * np.clip((t - start) / (end - start), 0, 1))


def eq(x, low=46, high=15500, presence=0.):
    # Zero phase, with a full slot of guard samples. Preserve the heel transient.
    band = (1 - np.exp(-(F/low)**4)) / np.sqrt(1 + (F/high)**6)
    shelf = 1 + presence * (1 - np.exp(-(F/900)**2))
    return np.fft.irfft(np.fft.rfft(x, 2*LENGTH) * band * shelf)[:LENGTH]


def make_reel(first, second):
    """Optional edit of the two original 18 s Sound recordings."""
    a, b = read(first), read(second)
    assert len(a) == len(b) == RATE*18
    reel = []

    def cut(src, times, low, high, end):
        for start in times:
            j = round(start*RATE)
            x = np.zeros(LENGTH)
            n = round(end*RATE)
            x[:n] = src[j:j+n]
            x = eq(x, low, high)
            x *= edge(T, 0, .004) * edge(T, end, end*.77)
            reel.append(x*.79/np.max(abs(x)))

    cut(a, (.16, 1.34, 2.517, 3.605), 35, 6600, .407)
    cut(a, (.552, 3.019, 5.263, .703), 1650, 12800, .155)
    cut(a, (6.302, 7.648, 9.148, 10.690), 60, 14000, .421)
    cut(a, (12.069, 13.48, 15.034, 16.51), 180, 12200, .450)
    cut(b, (.222, 1.598, 2.351, 4.49), 560, 13800, .368)
    cut(b, (6.172, 7.769, 9.396, 10.912), 78, 13400, .434)
    cut(b, (13.461, 14.336, 15.333, 16.292), 153, 11800, .437)
    save(REEL, np.concatenate(reel))


def build(tape, role, n):
    out = np.zeros(LENGTH)
    right = n % 2
    trim = (1., .98, 1.03, 1.02)[n]

    def mix(name, gain, speed=1., delay=0., low=38., high=14000., pick=0, presence=0., length=.46):
        slot = tape[GESTURES.index(name), (n + pick) % 4]
        voice = eq(slot, low, high, presence)
        voice = np.interp((T-delay)*speed*trim, T, voice, left=0., right=0.)
        voice *= edge(T, delay, delay+.003) * edge(T, length, length*.70)
        # Preserve crest factor differences without letting a single short
        # click dwarf all four weights of the heel.
        norm = np.sqrt(np.mean(voice**2)) + .033 * np.max(abs(voice))
        out[:] += voice * gain / max(.0001, norm)

    if role == "brute":
        mix("boot", .94, .87, presence=1.12)
        mix("boot", .38, .92, .007, high=380., pick=2)
        mix("shale", .129, 1.38, .007, high=3900., length=.17)
        mix("heel", .31, .83, .033, high=2660., pick=1)
        mix("buckle", .158 if right else .046, .95, .051)
        if right:
            mix("buckle", .091, 1.24, .116, pick=1)
    elif role == "listener":
        mix("heel", .98, .98, high=2180.)
        mix("rub", .118 if right else .078, 1.06 if right else 1.22, .024, high=5700.)
        mix("cloth", .108, 1.51, .048, high=6000.)
    elif role == "watcher":
        mix("heel", .97, 1.09, presence=1.27, length=.19)
        mix("heel", .34, 1.21, .004, high=3400., pick=2)
        mix("boot", .34, 1.33, .036, high=1880., pick=1)
        mix("palm", .088, 1.43, low=1150., length=.057)
        # A little spring closes behind the right heel, not another step.
        mix("buckle", .086 if right else .029, 1.78, .06, low=2200.)
    elif role == "stalker":
        mix("heel", .98, .81, presence=.78)
        mix("cloth", .102, 1.38, .048, high=3950.)
        if right:
            mix("shale", .438, 1.11, .05, high=4270.)
            mix("rub", .066, 1.17, .104)
        else:
            mix("boot", .29, .82, .013)
    elif role == "gaze":
        # Press and peel are two parts of a single short, wet contact.
        mix("palm", .31, 1.1, high=2850., length=.112)
        mix("heel", .82, .75, high=1000.)
        mix("rub", .12, .86, .033, high=5190.)
        # Steal just the water leaving the sole, not the original heel.
        water = read(PROJECT / f"assets/treads/water_{n}.wav")
        peel = np.interp(T*.82, np.arange(len(water))/RATE, water, right=0.)
        peel *= edge(T, .038, .075) * edge(T, .24, .157)
        peel = eq(peel, 235, 6800)
        out += peel * (.288 / np.sqrt(np.mean(peel**2)))
    elif role == "alley":
        mix("boot", .92, 1.21, presence=1.)
        mix("shale", .123, 1.82, .004, high=6800., length=.148)
        mix("heel", .46, 1.36, .021, high=3400.)
        mix("cloth", .104, 1.88, .041)
    elif role == "courier":
        mix("heel", .92, 1.14, presence=.62)
        mix("rub", .073, 1.46, .034)
        mix("cloth", .233, 1.32, .016, high=7120.)
        if not right:
            mix("buckle", .128, 1.14, .042)
    elif role == "visitor":
        mix("heel", .86, .94, high=3940.)
        mix("palm", .202, 1.22, .032, low=300., high=3750., length=.099)
        mix("cloth", .093, 1.8, .057, high=3670.)
    else:
        raise ValueError(role)

    # Printed early reflections from the wall behind the performer. The
    # longer decay belongs to the space, not to these short source clips.
    dry = out.copy()
    for delay, scale in ((.020, .099), (.034, -.083), (.058, .061), (.083, .038)):
        j = round((delay + n*.0007)*RATE)
        out[j:] += dry[:-j]*scale
    out *= edge(T, 0., .003) * edge(T, .446, .282)
    out = np.tanh(out * (.071/np.sqrt(np.mean(out**2))))
    return out * (.614 / max(.46, np.max(abs(out))))


def import_card(path, ordinal):
    template = PROJECT / "assets/audio/field/handset.wav.import"
    src = "res://" + path.relative_to(PROJECT).as_posix()
    # Godot stores the URI-derived key in both fields of a WAV sidecar.
    key = hashlib.md5(src.encode(), usedforsecurity=False).hexdigest()
    dest = f"res://.godot/imported/{path.name}-{key}.sample"
    uid = f"uid://cn3b76jq7r4{ordinal//8}{ordinal%8}"
    params = template.read_text(encoding="utf-8").split("[params]")[1]
    params = params.replace("compress/mode=2", "compress/mode=0")
    text = (f'[remap]\n\nimporter="wav"\ntype="AudioStreamWAV"\nuid="{uid}"\npath="{dest}"\n'
            f'\n[deps]\n\nsource_file="{src}"\ndest_files=["{dest}"]\n\n[params]{params}')
    path.with_suffix(".wav.import").write_text(text, encoding="utf-8", newline="\n")


def main():
    FOLDER.mkdir(parents=True, exist_ok=True)
    tape = read(REEL).reshape(len(GESTURES), 4, LENGTH)
    for i, role in enumerate(ROLES):
        for j in range(4):
            path = FOLDER / f"{role}_{j}.wav"
            save(path, build(tape, role, j))
            import_card(path, i*4 + j)


if __name__ == "__main__":
    main()