"""Original vehicle Foley. Run directly to voice the shared engine bank."""
import base64
import struct
from pathlib import Path

import numpy as np

RATE = 24000


def band(rng, count, low, high):
    freq = np.fft.rfftfreq(count, 1 / RATE)
    noise = np.fft.rfft(rng.standard_normal(count))
    noise *= (1 - np.exp(-(freq / low)**2)) * np.exp(-(freq / high)**2)
    samples = np.fft.irfft(noise, n=count)
    return samples / samples.std()


def engine(rng, rpm):
    count = RATE * 2
    cycles = round(rpm / 120 * count / RATE)
    # Unequal headers: an evenly spaced, equally loud firing train locks
    # almost all of the note to the fourth order (352 Hz on the high loop).
    # Keep a common two-revolution clock, but hear more of the nearer bank.
    timing = [0., 1.18, 2.06, 3.16, 3.96, 5.09, 6.18, 7.02]
    strength = [1., .28, .68, .36, .9, .65, .23, .48]
    wander = .11 * band(rng, count, 1., 4.)[np.arange(cycles) * count // cycles]
    impacts = np.zeros(count)
    for i in range(cycles):
        times = i + (timing + rng.normal(wander[i], .05, 8)) / 8
        impacts[np.round(times * count / cycles).astype(int) % count] = (
            strength * rng.uniform(.78, 1.22, 8))
    freq = np.fft.rfftfreq(count, 1 / RATE)
    transfer = 0
    for resonant, width, gain in [(92, 56, 1.), (168, 66, .95), (273, 72, .53),
                                  (460, 107, .25), (740, 185, .13)]:
        transfer += gain / (1 + 1j*(freq - resonant)/width)**2
    transfer *= 1 - np.exp(-(freq / 61)**2)
    firing = np.fft.irfft(np.fft.rfft(impacts) * transfer, n=count)
    pulse = firing / firing.std()
    air = band(rng, count, 285, 1550)
    body = band(rng, count, 61, 302)
    exhaust = np.tanh(.43*pulse + .24*body + .064*air*(.55 + abs(pulse)))
    # Saturation adds DC and upper harmonics. Filter the full period so
    # the tail wraps into the attack even at non-integer playback rates.
    envelope = (1 - np.exp(-(freq / 40)**2)) * np.exp(-(freq / 1380)**2)
    return np.fft.irfft(np.fft.rfft(exhaust) * envelope, n=count)


def write_engines():
    # Native PCM resources require neither a new car mesh nor an import pass.
    folder = Path(__file__).resolve().parents[1] / "assets" / "rides"
    rng = np.random.default_rng(703)
    for name, rpm in [("low", 1920), ("boost", 5280)]:
        samples = engine(rng, rpm)
        scale = min(.29 / samples.std(), .9 / np.max(abs(samples)))
        pcm = np.round(samples * (32767 * scale)).astype("<i2")
        data = base64.b64encode(pcm.tobytes()).decode("ascii")
        (folder / f"exhaust_{name}.tres").write_text(
            '[gd_resource type="AudioStreamWAV" format=3]\n\n[resource]\n'
            f'format = 1\nloop_mode = 1\nloop_end = {len(pcm)}\nmix_rate = {RATE}\n'
            f'data = PackedByteArray("{data}")\n', encoding="ascii", newline="\n")


def foley(f):
    rng = np.random.default_rng(703)
    count = RATE * 2
    t = np.arange(count) / RATE
    road = .65*band(rng, count, 83, 440) + .46*band(rng, count, 310, 1520)
    road += .14*band(rng, count, 1430, 7100)
    road *= .88 + .075*np.sin(2*np.pi*t*9) + .064*band(rng, count, 2, 18)
    pitch = .8 * band(rng, count, 6, 46)
    slide = band(rng, count, 810, 2190) + .3*band(rng, count, 1600, 7800)
    slide += 1.04*np.sin(2*np.pi*t*937 + pitch*2.5)
    slide += .54*np.sin(2*np.pi*t*1277 + pitch*3)
    slide *= .78 + .13*band(rng, count, 2, 11)

    def knock(at, tone, length):
        u = np.maximum(t - at, 0)
        ring = np.sin(2*np.pi*tone*u) + .25*np.sin(2*np.pi*(tone*2.7)*u)
        body = .5*band(rng, count, 45, tone*2.4)
        attack = .42*band(rng, count, 500, 7500)*np.exp(-130*u)
        return (ring + body + attack) * np.exp(-u/length) * (u > 0)

    hiss = band(rng, count, 480, 4100) * np.sin(np.pi*np.clip(t/.41, 0, 1))**2
    hinge = knock(0, 402, .013) + .72*knock(.046, 211, .023) + .17*hiss
    seal = knock(0, 137, .039) + .68*knock(.028, 76, .087) + .6*knock(.07, 398, .015)
    bump = knock(0, 67, .11) + .81*knock(.014, 174, .052) + .48*knock(.103, 503, .014)
    bump += .37*band(rng, count, 270, 6500)*np.exp(-13*t)
    sounds = {"Asphalt": road, "Slip": slide, "Unlock": hinge[:11040],
              "Seal": seal[:15600], "Impact": bump[:18000]}
    for name, samples in sounds.items():
        peak = np.max(abs(samples))
        pcm = np.round(samples * (28100 / peak)).astype("<i2")
        f.write(struct.pack("<I", len(name)) + name.encode("ascii"))
        f.write(struct.pack("<II", RATE, len(pcm)))
        f.write(pcm.tobytes())


if __name__ == "__main__":
    write_engines()
