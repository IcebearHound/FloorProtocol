"""Original mono vehicle Foley. Periodic spectra keep variable-rate loops seamless."""
import struct

import numpy as np

RATE = 24000


def band(rng, count, low, high):
    freq = np.fft.rfftfreq(count, 1 / RATE)
    noise = np.fft.rfft(rng.standard_normal(count))
    noise *= (1 - np.exp(-(freq / low)**2)) * np.exp(-(freq / high)**2)
    samples = np.fft.irfft(noise, n=count)
    return samples / samples.std()


def engine(rng, rpm):
    count = int(RATE * 1.5)
    cycles = round(rpm / 120 * 1.5)
    # Left/right exhaust travel differs; the two banks mix at the listener.
    phases = np.array([0, 1.05, 2.055, 2.996, 4.06, 5.00, 6.006, 7.051])
    strength = np.array([1., .68, .77, .85, .72, .81, .97, .64])
    impacts = np.zeros(count)
    for i in range(cycles):
        times = i + (phases + rng.normal(0, .023, 8)) / 8
        impacts[np.round(times * count / cycles).astype(int) % count] = (
            strength * rng.uniform(.87, 1.13, 8))
    freq = np.fft.rfftfreq(count, 1 / RATE)
    transfer = 0
    for resonant, width, gain in [(86, 76, 1.1), (189, 120, 1.3), (375, 126, .72),
                                  (695, 207, .42), (1180, 242, .21), (1970, 391, .118)]:
        transfer += gain / (1 + 1j*(freq - resonant)/width)
    transfer *= (1 - np.exp(-(freq / 47)**2)) * np.exp(-(freq / 3900)**2)
    firing = np.fft.irfft(np.fft.rfft(impacts) * transfer, n=count)
    pulses = firing / firing.std()
    air = band(rng, count, 350, 4200)
    low = band(rng, count, 50, 380)
    return np.tanh(.54*pulses + .062*air*(.7 + abs(pulses)) + .23*low)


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
    sounds = {"Low": engine(rng, 1920), "Boost": engine(rng, 5280),
              "Asphalt": road, "Slip": slide, "Unlock": hinge[:11040],
              "Seal": seal[:15600], "Impact": bump[:18000]}
    for name, samples in sounds.items():
        peak = np.max(abs(samples))
        pcm = np.round(samples * (28100 / peak)).astype("<i2")
        f.write(struct.pack("<I", len(name)) + name.encode("ascii"))
        f.write(struct.pack("<II", RATE, len(pcm)))
        f.write(pcm.tobytes())
