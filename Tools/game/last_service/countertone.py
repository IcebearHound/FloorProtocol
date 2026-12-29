"""Cut the three HY-07 loops from the original 105 s score. No game process."""
import argparse
from pathlib import Path
import hashlib
import random
import re
import subprocess
import wave

import imageio_ffmpeg
import numpy as np

ROOT = Path(__file__).resolve().parents[3]/"Build/floor-protocol"
TAPES = ROOT/"assets/audio/seventh_echo"
RATE = 48000
CUTS = (
    # tape, in, out, equal-power overlap in seconds
    ("countertone", .87, 35.89, 2.34),
    ("halfpitch", 34.19, 70.05, 3.19),
    ("undercopy", 67.21, 103.46, 3.60),
)


def encode(pcm, outfile, *options):
    subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), "-v", "error", "-y",
                    "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "pipe:0",
                    "-map_metadata", "-1", *options, str(outfile)],
                   input=pcm.astype("<f4").tobytes(), check=True)


def import_card(file):
    sidecar = file.with_suffix(".ogg.import")
    if sidecar.exists():
        return
    # Only for the Godot remap cache path; never a content digest.
    uri = "res://"+file.relative_to(ROOT).as_posix()
    cache = hashlib.md5(uri.encode(), usedforsecurity=False).hexdigest()
    rng = random.Random("HY07 score/"+uri)
    uid = "uid://c"+"".join(rng.choice("abcdefghijklmnopqrstuvwxy012345678") for _ in range(12))
    data = (TAPES/"rail.ogg.import").read_text("utf8")
    data = re.sub("uid://[0-9a-z]+", uid, data)
    data = re.sub(r"rail\.ogg-[0-9a-f]+", file.name+"-"+cache, data)
    data = data.replace("/rail.ogg", "/"+file.name)
    sidecar.write_text(data, encoding="utf8", newline="\n")


def master(source):
    with wave.open(str(source)) as original:
        if original.getparams()[:4] != (2, 2, RATE, RATE*105):
            raise ValueError("Use the original 105 s stereo 48 kHz PCM16 take.")
    # Clean the very low ballast offset without thinning out the 55 Hz
    # falling partial. Give the air and the felt attack a little definition.
    out = subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), "-v", "error",
                          "-i", str(source), "-af",
                          "highpass=f=27:p=2,equalizer=f=98:t=q:w=1.1:g=-1.5,treble=f=1200:g=1.8",
                          "-f", "f32le", "-ac", "2", "pipe:1"],
                         check=True, stdout=subprocess.PIPE)
    return np.frombuffer(out.stdout, "<f4").reshape(-1, 2).astype(np.float64)


def gain(x, target):
    rms = np.mean(x**2)**.5
    return x*min(10**(target/20)/rms, .783/np.max(np.abs(x)))


def splice(pcm, start, end, seconds):
    """Turn the tail into the header. There is no inserted silent sample."""
    x = pcm[round(start*RATE):round(end*RATE)]
    n = round(seconds*RATE)
    # Weight both ends towards their native velocities and cross them
    # inside the tape. After the last sample the natural next one is x[-n].
    t = np.linspace(0., 1., n)[:, None]
    taper = (3.-2.*t)*t*t*(np.pi*.5)
    seam = x[-n:]*np.cos(taper) + x[:n]*np.sin(taper)
    result = np.concatenate([seam, x[n:-n]])
    # Make the first attack audible on entry; hide the splice halfway in.
    return np.roll(result, -n, axis=0)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("original", type=Path)
    parser.add_argument("--listening-copy", type=Path)
    args = parser.parse_args()
    piece = master(args.original)
    for name, start, end, overlap in CUTS:
        pcm = gain(splice(piece, start, end, overlap), -21.5)
        path = TAPES/(name+".ogg")
        encode(pcm, path, "-c:a", "libvorbis", "-q:a", "6")
        import_card(path)
        print(name, "%.2f s; peak %.3f" % (len(pcm)/RATE, np.max(np.abs(pcm))))
    if args.listening_copy:
        directory = args.listening_copy
        directory.mkdir(parents=True, exist_ok=True)
        full = gain(piece, -21.5)
        full[:2400] *= np.linspace(0., 1., 2400)[:, None]
        full[-19200:] *= np.linspace(1., 0., 19200)[:, None]
        encode(full, directory/"HY07-Counterfoil.wav", "-c:a", "pcm_s16le")
        encode(full, directory/"HY07-Counterfoil.mp3", "-c:a", "libmp3lame",
               "-b:a", "256k", "-metadata", "title=第二张底联", "-metadata", "album=本层须知")


if __name__ == "__main__":
    main()
