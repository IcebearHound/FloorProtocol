"""Original close-miked shoe foley, synthesized with NumPy 2.3.5.

Regenerate from the project root with python dev/make_footfalls.py.
One heel and one rolling toe per sample, not a second walker. No recordings.
"""
import argparse
from pathlib import Path
import wave

import numpy as np


RATE = 44100
DURATION = .395
SIZE = int(RATE * DURATION)
TIME = np.arange(SIZE) / RATE
SPECTRUM = np.fft.rfftfreq(SIZE, 1 / RATE)
SURFACES = ("board", "tile", "tarmac", "water", "soil", "vault")


def decay(start, life, attack=.001):
    t = np.maximum(TIME - start, 0)
    return (1 - np.exp(-t / attack)) * np.exp(-t / life)


def filtered(rng, low, high):
    gain = (1 + (low / np.maximum(SPECTRUM, .1))**4)**-.5
    gain *= (1 + (SPECTRUM / high)**6)**-.5
    raw = np.fft.irfft(np.fft.rfft(rng.normal(size=SIZE)) * gain, n=SIZE)
    return raw / raw.std()


def room(sound, reflections):
    combined = sound.copy()
    for time, strength in reflections:
        offset = int(time * RATE)
        combined[offset:] += strength * sound[:-offset]
    return combined


def particles(rng, start, seconds, count, frequency, life, liquid=False):
    # Local envelopes keep the nameable little impacts out of the bass.
    bed = np.zeros(SIZE)
    for _ in range(count):
        i = int((start + seconds * rng.beta(1.55, 2.1)) * RATE)
        t = TIME[:min(int(7 * life * RATE), SIZE - i)]
        pitch = frequency * rng.uniform(.53, 1.53)
        phase = pitch * t * (1 + (9 if liquid else -.6) * t)
        burst = (1 - np.exp(-t * 7000)) * np.exp(-t / (life * rng.uniform(.5, 1.3)))
        pulse = np.sin(2 * np.pi * phase)
        pulse += rng.normal(size=t.size) * (.33 if liquid else 1.1)
        bed[i:i+t.size] += burst * pulse * rng.uniform(.1, 1.)
    return bed


def step(kind, index):
    rng = np.random.default_rng(8701 + SURFACES.index(kind) * 80 + index)
    roll = rng.uniform(.047, .086)
    # Soft contact (sole and air pushed out under the heel), falling pitch
    # as weight shifts. Each foot loads the surface at a slightly different angle.
    pressure = rng.uniform(86, 102)
    sound = .24 * np.sin(2 * np.pi * (pressure * TIME - 175 * TIME**2)) * decay(.002, .032, .003)
    sound += filtered(rng, 48, 178) * (.25 * decay(.002, .032, .003) + .12 * decay(roll, .027, .004))
    mid = filtered(rng, 195, 800)
    rub = filtered(rng, 790, 3300)
    tip = filtered(rng, 2800, 9750)
    heel = decay(.003, .015)
    toe = decay(roll, .023, .006)
    sound += mid * (.18 * heel + .092 * toe)
    sound += (rub + .22 * tip) * (.049 * heel + .056 * toe)
    if kind == "board":
        # Planks share the same modes, but not the same excitation.
        for centre, gain, life in [(135,.157,.045),(212,.1,.028),(398,.075,.018),(787,.046,.013)]:
            pitch = centre * rng.uniform(.93, 1.07)
            voice = np.sin(2 * np.pi * pitch * TIME)
            sound += gain * voice * (decay(.004, life) + .36 * decay(roll, life))
        sound += mid * .16 * decay(.008,.028)
        sound += .047 * particles(rng, roll-.025, .08, 7, 1260, .004)
        sound = room(sound, [(.009, .22), (.016, -.15), (.024, .094), (.034, .061)])
    if kind == "tile":
        sound += .101 * rub * decay(.004, .008)
        sound += .057 * tip * (decay(.004,.006) + .58 * decay(roll,.006))
        sound += .072 * np.sin(2*np.pi*TIME*rng.uniform(1560, 1770)) * decay(.008, .012)
        sound += filtered(rng, 1020, 1490) * .05 * decay(roll, .037, .013)
        sound = room(sound, [(.008,.22),(.014,-.18),(.029,.17),(.044,.14),(.069,-.1),(.084,.06)])
    if kind == "tarmac":
        sound += rub * (.074 * decay(.002,.024) + .065 * decay(roll,.033,.008))
        sound += .064 * tip * decay(roll-.014, .04, .009)
        sound += .061 * particles(rng, .002, .132, 45, 3340, .0016)
    if kind == "soil":
        sound *= .63
        sound += .116 * mid * decay(.002,.042)
        sound += (.063 * rub + .048 * tip) * (decay(.001,.036,.008) + decay(roll,.054,.022))
        sound += .062 * particles(rng, .005,.198, 63, 2180,.0024)
        sound += .042 * particles(rng, roll,.175, 45, 1060,.0049)
    if kind == "water":
        # Thin film on asphalt, not a deep splash: first outward, then
        # little droplets returning on the lift.
        sound += rub * (.097 * decay(.003,.028,.005) + .13 * decay(roll,.051,.012))
        sound += tip * (.057 * decay(.005,.033,.003) + .082 * decay(roll,.038,.009))
        sound += .096 * particles(rng, .002,.109, 83, 1450,.0029,True)
        sound += .048 * particles(rng, roll,.174, 78, 1850,.0032,True)
        sound += .045 * particles(rng, roll,.106, 16, 745,.005,True)
    if kind == "vault":
        sound += .132 * mid * decay(.002,.026)
        sound += .076 * rub * decay(roll,.039)
        sound += .064 * particles(rng,.002,.11,14,1405,.0023)
        # Concrete service tunnels and the concourse return the same step,
        # not a copy of the phantom's displaced heel.
        sound = room(sound, [(.019,.236),(.032,.18),(.043,-.17),(.068,.14),(.087,.099),(.11,-.085),(.146,.08)])
        sound += filtered(rng,145,1700) * .028 * decay(.037,.081,.015)
    # Soft trouser cuff and leather. A fraction before the heel, the
    # air moves; the step ends on the toe instead of stopping abruptly.
    shift = int(RATE * rng.uniform(.018, .03))
    sound = np.concatenate((np.zeros(shift), sound[:-shift]))
    fabric = (.63 * mid + .37 * rub) * decay(.001, .036, .013)
    fabric += (.41 * mid + .33 * rub + .09 * tip) * decay(roll + .032,.059,.016)
    sound += fabric * rng.uniform(.033, .064)
    sound *= .57 + .43 * np.clip(TIME / .042, 0, 1)
    sound = np.tanh(sound * 1.24)
    sound *= np.clip((DURATION-TIME)/.026, 0, 1)
    sound *= min(.73/np.abs(sound).max(), .056/np.sqrt(np.mean(sound**2)))
    return (sound * 32767).astype("<i2")


def main():
    args = argparse.ArgumentParser()
    args.add_argument("--out", type=Path, default=Path("assets/treads"))
    output = args.parse_args().out
    output.mkdir(parents=True, exist_ok=True)
    for material in SURFACES:
        for index in range(4):
            with wave.open(str(output / f"{material}_{index}.wav"), "wb") as wav:
                wav.setnchannels(1)
                wav.setsampwidth(2)
                wav.setframerate(RATE)
                wav.writeframes(step(material,index).tobytes())


if __name__ == "__main__":
    main()
