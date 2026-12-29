"""Mix a mono car loudspeaker into a stereo train, desk, dining hall and room.
All incidental sounds are original noise, impacts and decays. No score.
"""
import argparse
import json
import subprocess
import wave
from pathlib import Path
import numpy as np

RATE = 48000
FPS = 24
CUT = json.loads(Path(__file__).with_name("cut.json").read_text("utf-8"))
EDGES = np.cumsum([0] + [shot["frames"] for shot in CUT]) / FPS
RNG = np.random.default_rng(7020)
MIX = np.zeros((round(EDGES[-1] * RATE), 2), "float32")


def seconds(duration):
    return np.arange(round(RATE * duration), dtype="float32") / RATE


def stamp(start, signal, gain, pan=0):
    at = round(start * RATE)
    signal = signal[:len(MIX)-at]
    left, right = (gain * np.sqrt(1 - pan), gain * np.sqrt(1 + pan))
    MIX[at:at+len(signal), 0] += signal * left
    MIX[at:at+len(signal), 1] += signal * right


def noise(t, frequency):
    # Interpolated noise. A slow bed under the shots has no repeating loop.
    length = round((len(t) / RATE) * frequency) + 2
    return np.interp(t * frequency, np.arange(length), RNG.uniform(-1, 1, length))


def hush(start, duration, frequency, gain, pan=0, curve=1):
    t = seconds(duration)
    shape = np.maximum(0, np.sin(t * (np.pi / duration))) ** curve
    stamp(start, noise(t, frequency) * shape, gain, pan)


def knock(at, hz, gain, pan=0, life=.065):
    t = seconds(life * 6)
    wood = sum(np.sin(2 * np.pi * hz * f * t) * weight
               for f, weight in [(1, .72), (1.74, .49), (2.35, .17), (4.71, .058)])
    hit = (wood * np.exp(-t/life) + noise(t, 6800) * np.exp(-t/.009))
    stamp(at, hit * np.minimum(1, t/.0014), gain, pan)


def room():
    # Blower/fan. Two dim reflections of the PA break up the dead center.
    duration = EDGES[-1]
    for x in [-.85, .85]:
        hush(.12, duration-.4, 7800, .0028, x, .16)
        hush(.12, duration-.3, 315, .007, x, .28)
    hush(.02, EDGES[2], 145, .030, .2, .38)
    hush(.06, .5, 2360, .028)
    knock(.27, 476, .066, -.24, .022)
    knock(.34, 274, .043, .24, .019)
    # Rail joints. Space them out as the train comes to a stop.
    for i in range(7):
        at = .55+i*.85+.067*i*i
        for delta in [0., .092]:
            knock(at+delta, 87, .029-i*.002, -.46, .051)
    # Passing mullion, carbon paper and door jamb.
    for i in [1, 3, 6]:
        hush(EDGES[i]-.09, .36, 920, .024, .18)
        hush(EDGES[i]+.05, .25, 3800, .014, -.46)
    # Match timing to each camera's local exposure.
    def at(i, u):
        return EDGES[i] + (EDGES[i+1]-EDGES[i]) * u

    for i in range(2):
        t = seconds(.185)
        grip = np.sin(2*np.pi*138*t) + .23*np.sin(2*np.pi*287*t)
        stamp(at(1, .66)+i*.26, grip * np.sin(t*np.pi/.185)**2, .043, .65)
    # Conveyer rollers; the tiny last impact is on the wrong side of the latch.
    hush(at(2, .05), at(2, .66)-at(2, .05), 284, .046)
    for i in range(16):
        knock(at(2, .1+i*.032), 191, .019, -.67+i*.08, .035)
    hush(at(2, .584), .69, 2100, .054, .55)
    for u, hz, level in [(.7, 99, .123), (.717, 324, .048), (.76, 419, .078), (.8, 165, .049)]:
        knock(at(2, u), hz, level, .52)
    # Signature, rubber stamp, carbon.
    for i, u in enumerate([.5, .537, .574, .592]):
        hush(at(3, u), .12, 7200, .038 if i%2 else .025, .3)
    knock(at(3, 4.54/6.6), 163, .16, .32)
    knock(at(3, 4.54/6.6)+.013, 419, .07, .32, .034)
    hush(at(3, .79), .71, 4190, .041, .18)
    hush(at(4, .365), .88, 5400, .037, .3)
    knock(at(4, .707), 261, .043, -.24)
    # Crockery and ticket punch.
    for u, hz, amp in [(.36, 256, .079), (.366, 1181, .056), (.38, 1582, .029), (.42, 594, .038)]:
        knock(at(5, u), hz, amp, .25, .077)
    for u in [.454, .706]:
        knock(at(5, u), 352, .066, -.54, .034)
        hush(at(5, u), .32, 3905, .046, -.4)
    hush(at(6, .417), 1.6, 221, .038, .55)
    knock(at(6, 3.99/5.36), 102, .129, .53, .108)
    knock(at(6, 4.12/5.36), 334, .079, .59, .027)
    # The dormitory answers exactly as safe07_knock.gd does: wait .96 s,
    # repeat both taps at the same spacing, then add one after another .64 s.
    # Let the extra knock light the thirteenth window.
    second = at(7, 2.42/3.48) - (.96+.35+.64)
    for tap in [second-.35, second]:
        knock(tap, 184, .106, -.49, .052)
    for offset in [.96, .96+.35, .96+.35+.64]:
        knock(second+offset, 159, .106 if offset<1.9 else .125, .6, .085)
    knock(duration-.59, 432, .045, -.2, .021)


def narration(ffmpeg, takes):
    for i, clip in enumerate(CUT):
        src = takes / f"{i}.flac"
        if not src.exists():
            src = takes / f"{i}.wav"
        filters = ["highpass=f=102", "lowpass=f=8200"]
        if clip.get("trim", 0):
            filters.append("atrim=start="+str(clip["trim"]))
        if clip.get("tempo", 1) != 1:
            filters.append("atempo="+str(clip["tempo"]))
        result = subprocess.run([ffmpeg, "-nostdin", "-loglevel", "error", "-xerror",
                                 "-i", str(src), "-af", ",".join(filters),
                                 "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-"],
                                stdout=subprocess.PIPE, check=True)
        sample = np.frombuffer(result.stdout, dtype="<f4")
        speech = np.nonzero(np.abs(sample) > np.abs(sample).max()*.015)[0]
        sample = sample[max(0, speech[0]-2160):speech[-1]+4320]
        at = EDGES[i]+clip["lead"]
        slack = EDGES[i+1]-at-len(sample)/RATE
        print(f"{i}: start {at:.3f} duration {len(sample)/RATE:.3f} spare {slack:.3f}")
        if slack < .05:
            raise ValueError(f"Voice crosses cut {i}")
        sample = sample / np.sqrt(np.mean(sample**2))
        sample = np.tanh(sample * .219) * .58
        stamp(at, sample, 1.)
        for delay, gain, pan in [(.026, .097, -.68), (.049, .084, .73), (.081, .048, .35), (.122, .03, -.3)]:
            stamp(at+delay, sample, gain, pan)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ffmpeg")
    ap.add_argument("takes", type=Path)
    ap.add_argument("output", type=Path)
    args = ap.parse_args()
    narration(args.ffmpeg, args.takes)
    room()
    peak = float(np.abs(MIX).max())
    print("peak", round(peak, 3), "RMS dBFS", round(10*np.log10(np.mean(MIX**2)), 1))
    if not .18 < peak < .96:
        raise ValueError("Unexpected mix level")
    with wave.open(str(args.output), "wb") as dst:
        dst.setnchannels(2)
        dst.setsampwidth(2)
        dst.setframerate(RATE)
        dst.writeframes(np.rint(MIX * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    main()
