"""Nightline: edit the eight Sound scores and 24 prop recordings for E-02."""
import argparse
from pathlib import Path
import subprocess
import wave

import imageio_ffmpeg
import numpy as np

from countertone import RATE, TAPES, encode, gain, import_card, splice


def frames(seconds):
    return round(seconds * RATE)


def read(path, channels, speed=1., eq="anull"):
    with wave.open(str(path)) as wav:
        if wav.getparams()[:3] != (2, 2, RATE) or (channels == 2 and wav.getnframes() != RATE*42):
            raise ValueError(f"Expected the original stereo PCM16 48 kHz take: {path}")
    filters = f"asetrate={round(RATE * speed)},aresample={RATE},{eq}"
    result = subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), "-v", "error",
                             "-i", str(path), "-af", filters, "-ac", str(channels),
                             "-f", "f32le", "pipe:1"], stdout=subprocess.PIPE, check=True)
    return np.frombuffer(result.stdout, "<f4").reshape(-1, channels).astype(np.float64)


def save(key, x, loop):
    path = TAPES / ("rail_" + key + ".ogg")
    if not np.isfinite(x).all() or np.max(np.abs(x)) < .01:
        raise ValueError(f"Invalid or silent take: {key}")
    if not loop:
        x = np.repeat(x, 2, axis=1)
    encode(x, path, "-ac", "2" if loop else "1", "-c:a", "libvorbis", "-q:a", "6")
    import_card(path)
    sidecar = path.with_suffix(".ogg.import")
    data = sidecar.read_text("utf8")
    expected = "loop=" + str(loop).lower()
    if expected not in data:
        data = data.replace("loop=" + str(not loop).lower(), expected)
        if expected not in data:
            raise ValueError("Missing loop flag: " + str(sidecar))
        sidecar.write_text(data, encoding="utf8", newline="\n")
    print(f"{key:10} {len(x)/RATE:6.2f} s   peak {abs(x).max():.3f}   "
          f"RMS {10*np.log10(np.mean(x*x)):5.1f} dB")


# In, length, overlap and first downbeat in source seconds. Bring later
# motifs into the playable first 12 seconds. Keep complete pulse groups:
# ten crossings at 3.93 s; nine foundry cycles at 4.35 s.
MUSIC = {
    "switch": (.10, 80*60/122, 1.81, 15.52, (80*60/122)/39.30,
               "bass=f=85:g=-2.7,treble=f=260:g=2"),
    "kiln": (.17, 36*60/55, 1.90, 3.74, (36*60/55)/39.15,
             "equalizer=f=175:t=q:w=1.2:g=2.6,treble=f=400:g=4.8"),
    "claim": (.31, 72*60/112, 2.86, 21.21, .91, "bass=f=115:g=2.1"),
    "hooks": (.21, 60*60/94, 3.13, 17.67, 1., "bass=f=118:g=-1.7"),
    "veil": (.06, 38.16, 3.60, 13.15, 1., "equalizer=f=635:t=q:w=1.3:g=-2.1"),
    "print": (1.83, 36.50, 3.42, 11.72, 1., "bass=f=108:g=-3,treble=f=320:g=2.7"),
    "flood": (.31, 38.80, 2.77, 23.52, 1.,
              "highpass=f=39:p=2,equalizer=f=136:t=q:w=1:g=5.9,treble=f=250:g=5.6"),
}


def fade(x, attack, release):
    x[:frames(attack)] *= np.linspace(0, 1, frames(attack))[:, None]
    x[-frames(release):] *= np.linspace(1, 0, frames(release))[:, None]
    return x


def ward(path):
    # There are 15 s of near-silence between the piano and low bows.
    # Slip the same cellos under the rests; leave the glints exposed.
    x = read(path, 2, eq="highpass=f=30:p=2,treble=f=480:g=2")
    bows = splice(x, 28.08, 41.91, 13.83-15*60/72)
    x[frames(1.5):frames(26.5)] += fade(np.tile(bows, (2, 1)), 3., 2.) * .43
    # Drop a small handling noise before the first note. Fold the last
    # bow under a held breath just before the loop returns to the piano.
    length = frames(.91)
    lead = fade(x[frames(.25):].copy(), .05, .64)
    lead[:length] += lead[-length:]
    return lead[:-length]


def score(folder):
    x = ward(folder / "ward.wav")
    save("ward", gain(np.tanh(x * 15.), -20.), True)
    for key, (start, length, overlap, first, speed, eq) in MUSIC.items():
        x = read(folder / (key + ".wav"), 2, speed, "highpass=f=26:p=2," + eq)
        x = splice(x, start/speed, (start+length+overlap)/speed, overlap/speed)
        x = np.roll(x, -frames((first-start-overlap)/speed), axis=0)
        # Give deep, almost sinusoidal submerged bass a little presence
        # on small drivers. Do this before the final level adjustment.
        if key == "flood":
            x = np.tanh(3.7*x)
        save(key, gain(x, -19.5), True)


# Each layer: original, in/out, tape speed, delay, relative peak in dB.
# All material comes from the isolated recordings, including
# the safety pawl under the bogie and the metal jaw under the water.
FOLEY = {
    "nurse": (1.81, ("nurse", .307, 1.79, .86, 0, 0)),
    "castor": (1.19, ("castor", .208, 1.51, 1.23, 0, 0),
               ("pawl", .268, .52, .62, .016, -6), ("press", .104, .36, 1.55, .206, -13)),
    "foundry": (2.49, ("foundry", .052, 1.61, .63, 0, -2),
                ("foundry", .066, .89, .32, .021, -1), ("press", .096, .80, .73, .018, -4)),
    "heat": (1.12, ("heat", .219, 1.22, 1.04, 0, 0), ("silk", .369, .81, 1.33, 0, -7)),
    "pawl": (1.19, ("pawl", .245, .58, .72, 0, 0), ("pawl", .254, .52, .88, .455, -2),
             ("pawl", .28, .58, 1.09, .795, -4)),
    "press": (1.72, ("press", .084, 1.29, .81, 0, 0), ("pawl", .324, .60, .55, .079, -4),
              ("foundry", .087, .65, .45, .193, -14)),
    "horn": (1.77, ("horn", .322, 1.82, .89, 0, 0), ("horn", .343, 1.26, .67, .051, -6)),
    "train": (1.64, ("trainwheel", 3.68, 5., 1.16, 0, 0), ("heat", .19, 1.1, .79, .096, -3),
              ("press", .09, .39, 1.1, .183, -2), ("press", .09, .42, 1.2, .33, -4),
              ("pawl", .25, .55, .72, .431, -6), ("trainwheel", 3.92, 5., .82, .33, -4)),
    "reel": (1.64, ("reel", .311, 2.57, 1.44, 0, 0)),
    "shutter": (1.17, ("shutter", .23, .53, .68, 0, 0),
                ("shutter", .64, .99, .56, .137, -1), ("press", .097, .43, 1.16, .198, -18)),
    "chain": (1.30, ("chain", .106, .65, .47, 0, 0), ("drag", .415, .88, .55, .068, -9),
              ("chain", .315, .54, .33, .685, -3)),
    "drag": (3.71, ("drag", .285, 2.68, .702, 0, -4), ("chain", .117, .60, .39, 0, -4),
             ("chain", .199, .59, .31, 1.175, -3), ("chain", .136, .61, .373, 2.43, -2)),
    "chime": (1.55, ("chime", .28, .99, .525, 0, 0), ("chime", .286, .78, .34, .031, -4)),
    "silk": (1.23, ("silk", .299, 1.55, 1.22, 0, 0),
             ("press", .093, .393, 1.42, .133, -6), ("drag", .39, 1.1, 1.12, .11, -13)),
    "suck": (1.22, ("suck", .661, 1.616, .843, 0, 0), ("suck", .76, 1.21, .54, .039, -6)),
    "jaw": (2.47, ("jaw", .05, 2.02, .81, 0, -1),
            ("press", .097, .46, .78, .282, -1), ("pawl", .266, .55, .49, .291, -5)),
    # Distant set pieces. Let the shutter precede the flash reflection;
    # cut the rail crash to the end of the car's 1.16 s turn.
    "ironlung": (3.65, ("ironlung", .216, 4.61, 1.21, 0, 0)),
    "furnace": (1.97, ("furnace", .146, 3.24, 1.61, 0, 0)),
    "luggage": (2.58, ("luggage", .197, 1.18, .99, 0, -2),
                ("luggage", 1.592, 2.136, .92, .87, -2), ("luggage", 2.125, 3.34, 1.02, 1.406, 0)),
    "points": (2.56, ("points", .086, 2.47, .94, 0, 0)),
    "flash": (2.72, ("flash", .128, 2.17, .853, .197, 0),
              ("bow", .314, 2.176, 1.16, .361, -10), ("foundry", .27, 3.18, 1.56, .336, -16)),
    "inversion": (2.69, ("inversion", .242, 1.686, 1.19, 0, 0),
                  ("inversion", 3.07, 5.19, 1.19, .813, .5)),
    "bow": (1.26, ("bow", .324, 1.453, 1.22, 0, -2), ("bow", .733, 1.83, .938, .047, -3),
            ("silk", .265, .904, .91, .036, -4), ("bow", .59, 1.53, 1.46, .248, -3)),
    "reflux": (2.98, ("reflux", .842, 4.158, 1.13, 0, 0)),
}


def props(folder):
    for key, (duration, *layers) in FOLEY.items():
        x = np.zeros((frames(duration), 1))
        for name, start, end, speed, at, db in layers:
            raw = read(folder / (name + ".wav"), 1, speed,
                       "highpass=f=37:p=2,lowpass=f=10500:p=2")
            clip = raw[frames(start/speed):frames(end/speed)]
            if np.max(np.abs(clip)) < .001:
                raise ValueError(f"Silent source: {name}")
            fade(clip, .003, .047)
            i = frames(at)
            n = min(len(clip), len(x)-i)
            x[i:i+n] += clip[:n] * (10**(db/20) / np.max(np.abs(clip)))
        direct = x.copy()
        for delay, level in ((.041, .13), (.086, -.078), (.149, .059), (.256, -.043), (.387, .025)):
            i = frames(delay)
            x[i:] += level * direct[:-i]
        fade(x, .125 if key == "train" else .002, .68 if key == "train" else .19)
        # Leave room for intersample peaks in the very bright sprocket
        # clicks. The mono stream plays at both ears at close range.
        x = gain(np.tanh((5.1 if key in ("reel", "bow") else 1.77)*x), -23.)
        save(key, x * min(1., .397 / np.max(np.abs(x))), False)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("masters", type=Path, help="directory of original Sound WAVs")
    args = parser.parse_args()
    score(args.masters)
    props(args.masters)
