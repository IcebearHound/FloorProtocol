"""Non-musical cloth, glass, water and larynx effects for the Inhale sequence.

Python 3.14, NumPy 2. Use an empty scratch folder, then pass its absolute
path to res://dev/bake_airless.gd, res://dev/bake_filament.gd and
res://dev/bake_contact_sounds.gd as --foley=... . Only .res files ship.
"""
import argparse
import wave
from pathlib import Path

import numpy as np

RATE = 32000
rng = np.random.default_rng(40717)


def clock(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def envelope(t, *points):
    return np.interp(t, *zip(*points))


def filter_band(source, center, width):
    bins = np.fft.rfftfreq(len(source), 1 / RATE)
    weights = np.exp(-0.5 * ((bins - center) / width) ** 2)
    weights *= np.clip((bins - 26) / 38, 0, 1)
    y = np.fft.irfft(np.fft.rfft(source) * weights, n=len(source))
    return y / (y.std() + 1e-9)


def air(t, center, width):
    return filter_band(rng.standard_normal(len(t)), center, width)


def pulse(t, at, attack, fall):
    d = np.maximum(0, t - at)
    return (1 - np.exp(-d / attack)) * np.exp(-d / fall)


def pipe(t, pitch):
    return np.sin(np.cumsum(np.broadcast_to(pitch, t.shape)) * (2 * np.pi / RATE))


def flutter(t, rate, depth):
    return np.interp(t * rate, np.arange(int(t[-1] * rate) + 2),
                     rng.normal(0, depth, int(t[-1] * rate) + 2))


def clack(t, at, pitch, length=0.03):
    body = pipe(t, pitch * (1 + 0.05 * np.exp(-np.maximum(0, t - at) / 0.003)))
    return (body + air(t, pitch * 2, pitch) * 0.42) * pulse(t, at, 0.00035, length)


def larynx(t, fundamental, rasp, formants):
    # Aperiodic glottal pulses through three resonators and an air leak.
    jitter = flutter(t, 37, 0.042) + flutter(t, 170, 0.017)
    phase = np.cumsum(fundamental * (1 + jitter)) / RATE
    glottis = np.maximum(0, np.sin(phase * 2 * np.pi)) ** 9
    glottis *= (0.68 + 0.32 * np.sin(phase * np.pi)) * (1 + flutter(t, 20, 0.23))
    raw = glottis + rng.normal(0, rasp, len(t))
    return sum(gain * filter_band(raw, f, width) for f, width, gain in formants)


def flow(t, count):
    y = air(t, 610, 370) * 0.22 + air(t, 3200, 2400) * 0.17
    for _ in range(count):
        at = rng.uniform(0, t[-1])
        i = int(at * RATE)
        dt = t[:min(len(t) - i, 3700)]
        p = rng.uniform(215, 3100)
        drop = pipe(dt, p * (1 + np.minimum(0.8, dt * 34)))
        y[i:i+len(dt)] += drop * pulse(dt, 0, 0.001, 0.012) * rng.uniform(0.3, 1.0)
    return y


def save(folder, name, y, decay):
    t = clock(len(y) / RATE)
    for delay, gain in [(0.034, 0.28), (0.057, 0.23), (0.119, 0.21), (0.177, 0.17)]:
        d = int(delay * RATE)
        y[d:] += y[:-d] * gain * decay
    y = np.tanh(0.39 * y / (np.std(y) + 1e-9))
    y *= np.minimum(1, np.minimum(t / 0.003, (t[-1] - t) / 0.055))
    y *= 0.83 / np.max(np.abs(y))
    with wave.open(str(folder / (name + ".wav")), "wb") as out:
        out.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        out.writeframes((y * 32767).astype("<i2").tobytes())


def bake(folder):
    t = clock(1.28)
    v = larynx(t, envelope(t, (0, 68), (.14, 147), (.26, 87), (.69, 53), (1.2, 43)), .06,
               [(110, 69, .87), (660, 130, .83), (1160, 210, .52), (2640, 300, .22)])
    hiss = air(t, 2400, 700) * pulse(t, .005, .025, .087)
    save(folder, "throat", v * pulse(t, .048, .061, .254) + hiss * .73, .8)
    t = clock(.84)
    y = sum(clack(t, at, hz) for at, hz in [(0, 490), (.039, 740), (.063, 810), (.217, 258), (.22, 118), (.29, 1440)])
    y += air(t, 86, 47) * pulse(t, .202, .008, .115) * 1.52
    save(folder, "teeth", y, .45)
    t = clock(2.6)
    y = air(t, 137, 59) * .79 + flow(t, 96) + air(t, 590, 80) * flutter(t, 7, .32)
    save(folder, "wash", y * envelope(t, (0, 0), (.22, .12), (1.13, .89), (1.42, .07), (2.32, 0)), 1)
    t = clock(.77)
    y = sum(clack(t, at, pitch, .055) for at, pitch in [(0, 225), (.047, 382), (.17, 131), (.22, 714)])
    save(folder, "shutter", y + air(t, 1291, 210) * pulse(t, .012, .024, .1) * .38, .54)
    t = clock(1.65)
    y = (air(t, 404, 229) + air(t, 1234, 430) * .44) * (1 + flutter(t, 27, .22))
    y += pipe(t, 270 + flutter(t, 31, 14) + t * 119) * .32
    save(folder, "drag", y * pulse(t, 0, .43, .27), .77)
    t = clock(4.95)
    whine = larynx(t, 82 + flutter(t, 2, 6) + t * 4, .18, [(179, 28, .44), (392, 49, .27), (790, 63, .21)])
    rain = flow(t, 620)[::-1] + air(t, 105, 66) * .7 + whine
    skin = envelope(t, (0, 0), (.38, .29), (1.4, .46), (2.48, 1), (2.78, .09), (3.28, .37), (4.88, 0))
    y = rain * skin * (1 + flutter(t, 4, .13)) + air(t, 75, 32) * pulse(t, 2.58, .027, .43)
    save(folder, "squall", y, .9)
    t = clock(2.44)
    wail = larynx(t, 41 + t * 29, .08, [(319, 83, .65), (1073, 132, .35), (1800, 95, .14)])
    y = wail * pulse(t, .019, .58, .42)
    y += larynx(t, 109 - t * 31, .1, [(112, 28, .76), (830, 56, .35)]) * pulse(t, .63, .14, .38)
    save(folder, "tangle", y, 1.0)
    t = clock(2.36)
    y = air(t, 239, 118) * .81 + air(t, 822, 205) * .45 + air(t, 1931, 313) * .19
    y *= envelope(t, (0, 0), (.63, .28), (1.55, .76), (1.69, .1), (2.12, 0))
    save(folder, "draw", y + clack(t, 1.68, 98, .088), .85)
    t = clock(1.05)
    y = flow(t, 70) * pulse(t, .072, .034, .18) + air(t, 98, 65) * pulse(t, .03, .051, .12)
    save(folder, "spit", y, .9)
    t = clock(1.35)
    y = sum(clack(t, at, hz, .063) for at, hz in [(.013, 763), (.11, 1047), (.65, 421)])
    save(folder, "drip", y, 1)
    # The bottom board flexes first, followed by the ceramic socket.
    # Two irregular, dull, closely spaced blows rather than a click track.
    t = clock(1.35)
    thud = pipe(t, 57 + 65 * np.exp(-t * 24) + flutter(t, 39, 3))
    y = (thud * 1.12 + air(t, 99, 56) * .57) * pulse(t, .019, .012, .143)
    y += (.57 * thud + air(t, 155, 83) * .38) * pulse(t, .261, .019, .126)
    y += .17 * clack(t, .327, 429, .044) + .15 * flow(t, 21) * pulse(t, .165, .056, .298)
    save(folder, "chest", y, .27)
    t = clock(3.37)
    bent = (116 - 34*t + 72*np.sin(1.24*t) + flutter(t, 14, 4)).clip(58, 159)
    stress = larynx(t, bent, .021, [(183, 120, 1.), (552, 51, .35), (1377, 106, .22)])
    y = stress * envelope(t, (0, 0), (.27, .16), (.89, .67), (1.01, .32), (1.61, .57), (2.24, .11), (3.2, 0))
    y += air(t, 74, 52) * pulse(t, .027, .27, 1.23)
    for at in [.27, .33, .364, .981, 1.715, 1.824, 1.948, 2.39]:
        y += clack(t, at, rng.uniform(128, 403), .061) * rng.uniform(.32, .89)
    save(folder, "joists", y, .72)
    t = clock(1.11)
    crackle = air(t, 1968, 1549) * (.32 + flutter(t, 120, .26))
    y = crackle * pulse(t, .084, .019, .117)
    y += air(t, 454, 39) * pulse(t, .025, .092, .245) * .25
    for at in [.074, .203, .217, .288, .328, .409]:
        y += clack(t, at, rng.uniform(514, 1151), .008) * .26
    save(folder, "filament", y, .57)
    # A jammed label printer tears a long strip out of the lid.
    t = clock(1.69)
    speed = envelope(t, (0, 58), (.22, 141), (.49, 55), (.73, 146), (1.27, 165), (1.43, 49))
    drive = pipe(t, speed + flutter(t, 44, 3.4))
    y = (.33 * drive + air(t, 3900, 1750) * .39 + air(t, 954, 419) * .58) * np.maximum(drive, 0)**3
    y *= envelope(t, (0, 0), (.11, 1.), (.45, .2), (.59, .36), (1.26, .93), (1.44, 0))
    y += .26 * air(t, 4191, 2147) * pulse(t, .29, .26, .42)
    y += .66 * clack(t, .041, 201) + .52 * clack(t, 1.347, 156)
    y += air(t, 621, 311) * pulse(t, 1.343, .004, .05)
    save(folder, "parcel", y, .75)


def contacts(folder):
    # Only the first few hundred milliseconds are foreground. Release
    # tails can spill into the room, never into the next attack window.
    def throat(t, low, high, peak, formants, rasp=.052):
        f = envelope(t, (0, low), (.084, peak), (.21, high),
                     (.53, low*.79), (.78, low*.58), (1, low*.96))
        return larynx(t, f, rasp, formants)

    # The lamp strings tighten unevenly. A high cry strains against three
    # short lengths of wire; each one takes a different time to break.
    t = clock(1.15)
    cry = throat(t, 271, 321, 455, [(513, 197, .7), (1276, 96, .63), (2350, 377, .17)])
    y = cry * envelope(t, (0, .04), (.109, .36), (.16, .21), (.232, .83), (.426, .33), (.722, 0))
    for at, tension in [(.04, 595), (.126, 1262), (.328, 367)]:
        bend = np.minimum(.9, np.maximum(0, t-at)*5)
        y += .53 * pipe(t, tension*(1.091-bend*.63)+flutter(t, 72, 3)) * pulse(t, at, .003, .056)
        y += clack(t, at, tension*.41, .014)
    save(folder, "guywire", y, .85)

    # A valve takes a breath through the teeth of a loose ratchet.
    t = clock(.89)
    y = air(t, 2050, 1180)*.44*pulse(t, .033, .063, .132)
    for at in [.008, .095, .147, .18, .202, .223, .237, .254, .489]:
        y += .63*clack(t, at, rng.uniform(269, 471), .028)
        y += .29*clack(t, at+.007, rng.uniform(1211, 1532), .055)
    y += (air(t, 94, 46) + .37*air(t, 338, 136))*pulse(t, .231, .003, .078)
    save(folder, "ratchet", y, .73)

    # Fluid inside the throat, rather than the room's external wash.
    t = clock(1.14)
    gullet = throat(t, 74, 153, 121, [(120, 51, 1.), (324, 75, .66), (603, 91, .56)], .106)
    y = gullet * pulse(t, .008, .074, .249) * (1.+flutter(t, 39, .38))
    bubbles = filter_band(flow(t, 186)[::-1], 730, 517)
    y += bubbles * (.57*pulse(t, .012, .06, .126) + .81*pulse(t, .37, .066, .175))
    save(folder, "gulp", y, .72)

    # Rain keeper: the ribs snap open right beside the listener.
    t = clock(1.08)
    skin = air(t, 438, 221)+air(t, 2628, 1231)*.34
    y = skin*envelope(t, (0, 0), (.064, .12), (.166, .8), (.194, .09), (.32, .37), (.76, 0))
    for at in [.138, .165, .186, .189, .205, .229, .484, .61]:
        y += clack(t, at, rng.uniform(351, 770), .026)*.69
    y += (flow(t, 65)+air(t, 77, 61)*.86)*pulse(t, .18, .015, .169)
    save(folder, "silk", y, .8)

    # Negative gust. A fast rise falls into sudden near-silence.
    t = clock(1.03)
    gust = air(t, 198, 97) + air(t, 928, 517)*.49 + flow(t, 140)[::-1]
    y = gust*envelope(t, (0, 0), (.076, .43), (.195, .88), (.27, .75), (.288, .003), (.493, .011), (.524, .47), (.86, 0))
    y += .67*pipe(t, 150+t*1240+flutter(t, 27, 31))*pulse(t, .028, .074, .095)
    save(folder, "vacuum", y, .22)

    # Up to eight chests, each at a different distance. Neither a pitched
    # chord nor a loop: they shush one another, almost in unison.
    t = clock(1.34)
    y = np.zeros_like(t)
    for i in range(8):
        at = rng.uniform(.0, .139)
        f = rng.uniform(103, 313)
        lips = [(f, f*.39, .63), (650+i*70, 310, .68), (2150+i*224, 620, .31)]
        v = larynx(t, f+flutter(t, 13, f*.19), .236, lips)
        y += v*pulse(t, at, rng.uniform(.03, .159), rng.uniform(.139, .333))
    y += .54*air(t, 107, 46)*pulse(t, .075, .084, .249)
    save(folder, "hush", y, 1.21)

    # The light in a borrowed face comes on a fraction of a second late.
    t = clock(1.01)
    voice = throat(t, 127, 192, 89, [(384, 57, 1.), (814, 159, .64), (3090, 327, .23)], .033)
    wide = throat(t, 123, 194, 97, [(412, 52, 1.), (781, 117, .57), (2787, 314, .18)], .042)
    y = voice*pulse(t, .002, .038, .16) + wide*pulse(t, .168, .03, .18)
    y *= 1+.26*flutter(t, 37, .44)
    y += .38*air(t, 1890, 482)*pulse(t, .462, .08, .14)
    save(folder, "other", y, .67)

    # An empty platform slams shut. A screech runs down the metal seal.
    t = clock(1.29)
    y = (.38*air(t, 1333, 773)+.51*air(t, 138, 75))*pulse(t, 0, .067, .188)
    squeal = pipe(t, 1270-713*t+flutter(t, 33, 84))
    y += .29*squeal*pulse(t, .067, .01, .133) * (.5 + .4*air(t, 310, 163))
    for at in [.171, .253]:
        y += (air(t, 73, 39) + .29*air(t, 510, 227))*pulse(t, at, .007, .091)
        y += clack(t, at, 181, .104)*.62
    save(folder, "rail", y, 1.29)

    # Receiver feedback: a sharp fork of static, then a breath chopped
    # into the narrow bandwidth of a bad handset.
    t = clock(1.13)
    call = throat(t, 209, 121, 346, [(694, 129, 1.), (1043, 113, .41), (2107, 214, .28)], .065)
    gate = (np.sin(t*46.+flutter(t, 23, .23))>-.61).astype(float)
    y = np.tanh(call*1.6)*gate*pulse(t, .016, .072, .235)
    y += air(t, 2374, 1478)*.47*pulse(t, .062, .032, .067)
    y += .26*clack(t, .352, 1215, .046)+.32*clack(t, .482, 255, .021)
    save(folder, "receiver", y, .56)

    # The heavy coat exhales twice. First dull upholstery, then the
    # deadbolt and a much heavier second bite.
    t = clock(1.32)
    grind = throat(t, 61, 66, 95, [(104, 43, .89), (228, 81, .44), (701, 153, .64), (1200, 301, .31)], .086)
    y = grind*(pulse(t, 0, .036, .149)+.81*pulse(t, .314, .025, .218))
    y += air(t, 112, 89)*.95*pulse(t, .414, .008, .115)
    y += clack(t, .418, 223, .061)+clack(t, .438, 190, .048)
    save(folder, "bolt", y, .96)

    # The camera's motor racks through focus, overshoots, comes back.
    t = clock(.97)
    drive = envelope(t, (0, 73), (.138, 341), (.192, 271), (.243, 121), (.359, 72), (.41, 289), (.51, 160))
    ring = pipe(t, drive+flutter(t, 61, 5.6))
    click = np.maximum(0, ring)**7
    y = (air(t, 1112, 545)*.82+.94*ring)*click
    y *= envelope(t, (0, 0), (.143, .93), (.231, .01), (.305, .08), (.412, .81), (.597, 0))
    y += .41*air(t, 170, 108)*pulse(t, .024, .054, .227)
    save(folder, "motor", y, .58)

    # Carbon paper peels away; something scratches from behind it.
    t = clock(1.24)
    y = air(t, 264, 95)*pulse(t, .029, .081, .21)
    for i in range(7):
        at = .07 + i*.031 + rng.uniform(-.011, .011)
        tear = air(t, 2360, 1430)+air(t, 596, 391)*1.56
        y += .65*tear*pulse(t, at, .009, .039) * (.67+flutter(t, 127, .32))
        y += clack(t, at+.063, rng.uniform(500, 1164), .017)*.68
    y += air(t, 843, 155)*.37*pulse(t, .326, .19, .142)
    save(folder, "carbon", y, .8)

    # A finger against glass on the other side of the door. The turn of
    # the brass barrel brings a much closer, breathy sound to this side.
    t = clock(1.23)
    y = air(t, 180, 91)*pulse(t, 0, .071, .092)
    for at, level in [(.024, .48), (.114, .7), (.219, 1.)]:
        y += level*(clack(t, at, 482, .033)+.44*clack(t, at+.004, 1249, .078))
        y += level*air(t, 175, 75)*pulse(t, at+.009, .004, .064)
    squeak = envelope(t, (0, 499), (.232, 715), (.282, 1740), (.383, 1046), (.458, 282))
    y += pipe(t, squeak+flutter(t, 143, 71))*pulse(t, .226, .036, .083)*.69
    throat_air = larynx(t, 51+79*t, .19, [(176, 96, .88), (620, 165, .56), (1750, 420, .41)])
    y += throat_air[::-1]*pulse(t, .269, .155, .177)*1.74
    y += (air(t, 84, 39)+.39*air(t, 1463, 581))*pulse(t, .457, .002, .113)
    y += .38*clack(t, .717, 346, .081)
    save(folder, "pinhole", y, .62)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("folder", type=Path)
    args = parser.parse_args()
    args.folder.mkdir(parents=True, exist_ok=False)
    bake(args.folder)
    contacts(args.folder)
