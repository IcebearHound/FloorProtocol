"""Legacy rain prototype. Use --out for a scratch folder, not the Sound masters.
Requires NumPy and imageio-ffmpeg. No external audio samples.
"""

import argparse
import subprocess
from pathlib import Path

import imageio_ffmpeg
import numpy as np

rng = np.random.default_rng(231707)
SR = 32_000


def noise(size, low, high, order=2):
    """Periodic bandpass noise, suitable for a gapless loop."""
    freq = np.fft.rfftfreq(size, 1.0 / SR)
    rolloff = (1.0 + (low / np.maximum(0.01, freq)) ** (2 * order)) * (1.0 + (freq / high) ** (2 * order))
    samples = np.fft.irfft(np.fft.rfft(rng.standard_normal(size)) / np.sqrt(rolloff), size)
    return samples / np.std(samples)


def write(out: Path, name, samples, peak):
    samples = samples * peak / np.max(np.abs(samples))
    if samples.ndim == 1:
        samples = samples[:, None]
    print(name, "RMS dB:", round(20 * np.log10(np.std(samples)), 1), "peak", peak)
    subprocess.run(
        [
            imageio_ffmpeg.get_ffmpeg_exe(),
            "-loglevel",
            "error",
            "-y",
            "-f",
            "f32le",
            "-ar",
            str(SR),
            "-ac",
            str(samples.shape[1]),
            "-i",
            "-",
            "-c:a",
            "libvorbis",
            "-q:a",
            "4",
            str(out / (name + ".ogg")),
        ],
        input=samples.astype("<f4").tobytes(),
        check=True,
    )


def rain():
    n = SR * 19
    t = np.arange(n) / SR
    turn = t * 2 * np.pi / 19
    gust = 1 + 0.17 * np.cos(turn) + 0.10 * np.sin(3 * turn + 0.7) + 0.048 * np.sin(9 * turn)
    wind = noise(n, 80, 308) * 0.68 + noise(n, 390, 1160) * 0.5 + noise(n, 54, 147) * 0.34
    far = (
        noise(n, 35, 87, 5)
        * 1.65
        * np.exp(-np.square((t - 10.4) / 2.3))
        * (0.82 + 0.14 * np.cos(t * 3.12) + 0.09 * np.sin(t * 7.84))
    )
    field = np.stack(
        [
            (wind + noise(n, 820, 2840) * 0.45 + noise(n, 2080, 6240) * 0.31 + noise(n, 223, 1370) * 0.42)
            * gust
            + far
            for _ in range(2)
        ],
        axis=1,
    )
    u = np.arange(SR // 20) / SR

    def drop(i, pan, pitch, amplitude, drip=False):
        a = 2 * np.pi * pitch * u
        # Close impacts are mostly short, filtered noise. Only occasional
        # larger drops resonate in the downpipe on the right.
        s = rng.standard_normal(len(u))
        wash = (s + np.roll(s, 1) + 0.5 * np.roll(s, 2)) * 0.51
        thud = (np.sin(a * 0.31) + np.sin(a * 0.72) * 0.5) * np.exp(-u * 224)
        if drip:
            y = np.sin(a * (1 + u * 3.2)) * np.exp(-u * 98) + 0.41 * thud + 0.26 * wash * np.exp(-u * 245)
        else:
            y = (
                wash * np.exp(-u * rng.uniform(125, 390))
                + 0.32 * thud
                + 0.26 * np.sin(a) * np.exp(-u * 292)
            )
        y *= (1 - np.exp(-u * 3700)) * amplitude
        j = np.arange(i, i + len(u)) % n
        field[j, 0] += y * (1 - pan) ** 0.5
        field[(j + round(12 * (0.5 - pan))) % n, 1] += y * pan**0.5

    for _ in range(19700):
        i = rng.integers(0, n)
        drop(i, rng.random(), rng.uniform(1260, 4400), (0.45 + 2.87 * rng.random() ** 3) * gust[i])
    for start in (1.67, 3.70, 4.04, 8.1, 11.5, 12.2, 13.9, 16.3):
        drop(int(start * SR), 0.88, rng.uniform(690, 865), 7.0, True)
        drop(int((start + 0.058) * SR), 0.78, rng.uniform(1220, 1590), 3.45, True)
    field += (
        0.16 * np.roll(field, 309, axis=0)
        + 0.08 * np.roll(field, 560, axis=0)
        + 0.11 * np.roll(field[:, ::-1], 967, axis=0)
    )
    return np.tanh(field * 0.085)


def knock():
    n = int(SR * 0.68)
    t = np.arange(n) / SR
    # Fingertip strike, flexing glass, a loose frame and early room reflections.
    tap = noise(n, 280, 3950, 3) * np.exp(-t * 493) * 0.85 + noise(n, 106, 630, 4) * np.exp(-t * 88) * 0.64
    for freq, gain, tau in [
        (78, 0.34, 0.065),
        (188, 0.77, 0.041),
        (313, 0.42, 0.059),
        (447, 0.29, 0.036),
        (923, 0.18, 0.063),
        (1853, 0.036, 0.097),
    ]:
        tap += gain * np.sin(2 * np.pi * freq * t + 0.13) * np.exp(-t / tau)
    tap *= (1 - np.exp(-t * 3300)) * (1 - np.exp(-(t[-1] - t) * 75))
    impulse = rng.normal(size=n) * np.exp(-t * 11) * 0.011
    impulse[: round(SR * 0.026)] = 0
    impulse[0] = 1
    for sec, gain in [(0.019, 0.14), (0.046, -0.105), (0.083, 0.058), (0.110, 0.047), (0.153, -0.031)]:
        impulse[round(SR * sec)] += gain
    tap = np.fft.irfft(np.fft.rfft(tap, 2 * n) * np.fft.rfft(impulse, 2 * n), 2 * n)[:n]
    tap[-1600:] *= np.linspace(1, 0, 1600)
    return tap


def door():
    # The low panel thump dies quickly enough to play back a short rhythm.
    n = int(SR * .76)
    t = np.arange(n) / SR
    hit = .67 * noise(n, 380, 3620, 4) * np.exp(-465 * t)
    hit += .55 * noise(n, 80, 580, 4) * np.exp(-54 * t)
    for hz, gain, life in [(79, .62, .076), (126, .77, .052), (154, .48, .042),
                           (257, .36, .065), (421, .19, .028), (799, .09, .105)]:
        hit += gain * np.sin(2 * np.pi * hz * t) * np.exp(-t / life)
    for delay, scale in [(.014, .17), (.037, -.12), (.062, .13), (.093, .06)]:
        hit += scale * np.roll(hit, round(delay * SR))
    return np.tanh(hit * 1.35) * (1 - np.exp(-t * 2100))


def latch():
    # Drag on a dry hinge, settling into a faint double click of the chain.
    n = round(SR * 1.39)
    t = np.arange(n) / SR
    hz = 260 + 82 * np.sin(t * 4.1) + 14 * np.sin(18 * t) + 6 * noise(n, 23, 72)
    phase = np.cumsum(2 * np.pi * hz / SR)
    scrape = .2 * noise(n, 96, 875) + .09 * noise(n, 840, 3030)
    for harmonic, level in [(1, .32), (2.04, .08), (3.16, .055), (5.06, .027)]:
        scrape += level * np.sin(phase * harmonic)
    scrape *= np.exp(-((t - .34) / .19) ** 2) * (.6 + .38 * np.cos(phase * .044))
    result = scrape + .35 * np.roll(scrape, 1440)
    for when, volume in [(.043, .51), (.62, .39), (.655, .65), (.74, .29), (.97, .11)]:
        age = np.maximum(0., t - when)
        ring = noise(n, 850, 4970) * np.exp(-age * 410)
        for hz in [805, 1741, 2793, 3214]:
            ring += .19 * np.sin(age * hz * 2 * np.pi) * np.exp(-age * hz / 95.)
        result += volume * ring * (1 - np.exp(-age * 5300))
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    out = parser.parse_args().out
    out.mkdir(parents=True, exist_ok=True)
    write(out, "eaves", rain(), 0.84)
    write(out, "knuckle", knock(), 0.93)
    write(out, "door", door(), .87)
    write(out, "latch", latch(), .79)
