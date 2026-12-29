"""The station PA, original foley and the bedroom's own knock recordings.
The voice at the bedside is clipped from the instruction to close the door.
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
IN, OUT = EDGES[7] + np.array(CUT[7]["insert"]) / FPS
RIGHT, LEFT = EDGES[7] + np.array(CUT[7]["brace"]) / FPS
LAUNCH = EDGES[7] + CUT[7]["launch"] / FPS
STRIKE = EDGES[7] + CUT[7]["contact"] / FPS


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


def insert(at, clip, gain, pan, speed=1., reverse=False):
    src = clip[::-1] if reverse else clip
    t = seconds((len(src) - 1) / speed / RATE)
    sampled = np.interp(t * RATE * speed, np.arange(len(src)), src)
    edge = np.minimum(1, np.minimum(t/.003, (t[-1]-t)/.026))
    stamp(at, sampled * edge, gain, pan)


def decode(ffmpeg, src, filters="anull"):
    result = subprocess.run([ffmpeg, "-nostdin", "-loglevel", "error", "-xerror",
                             "-i", str(src), "-af", filters,
                             "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-"],
                            stdout=subprocess.PIPE, check=True)
    return np.frombuffer(result.stdout, dtype="<f4")


def bedroom_sounds(project, ffmpeg):
    # The five taps have to be identifiable the next morning, not just
    # a similar cadence played on another surface. Use the very same takes.
    tracks = {}
    folders = {
        project / "assets/night_round": ["room_knock", "room_answer", "room_extra",
                                         "paper_throat", "drawer_catch", "foil_press"],
        project / "assets/audio": ["attack_breath", "attack_hit", "cloth"],
        Path(__file__).with_name("plates"): ["intake"],
    }
    for src in (folder / (name + ".wav") for folder, names in folders.items() for name in names):
        with wave.open(str(src), "rb") as file:
            if file.getsampwidth() != 2 or file.getnchannels() != 1 or file.getframerate() != RATE:
                raise ValueError(f"Expect mono 48 kHz PCM16: {src}")
            sound = np.frombuffer(file.readframes(file.getnframes()), "<i2").astype("float32")
        tracks[src.stem] = sound / max(1., np.abs(sound).max())
    tracks["wire"] = decode(ffmpeg, project / "assets/audio/through_wall/wire.ogg")
    return tracks


def whisper(line):
    # Keep the exact syllables of '从里面'. Replace the periodic source
    # with air, following the local spectral envelope of the PA recording.
    syllables = line[round(4.053 * RATE):round(4.467 * RATE)]
    span, stride = 1536, 240
    win = np.hanning(span)
    pad = np.pad(syllables, span//2)
    duration = .716
    layer = np.zeros(round(duration*RATE) + span)
    kernel = np.hanning(13)
    kernel /= kernel.sum()
    rng = np.random.default_rng(13)
    for pos in range(0, round(duration * RATE), stride):
        source = int(pos * len(syllables) / (duration * RATE))
        segment = pad[source:source+span] * win
        power = np.abs(np.fft.rfft(segment))**2
        tube = np.sqrt(np.convolve(power, kernel, mode="same"))
        air = np.fft.rfft(win * rng.normal(size=span))
        air /= np.sqrt(np.sum(win**2))
        layer[pos:pos+span] += win * np.fft.irfft(tube * air)
    layer = layer[span//2:-span//2]
    voice = np.interp(np.linspace(0, len(syllables)-1, len(layer)), np.arange(len(syllables)), syllables)
    tail = np.minimum(1., np.minimum(seconds(duration)/.019, (duration-seconds(duration))/.044))
    layer = (layer + .39*voice) * tail
    layer = .31 * np.tanh(layer*.246/np.sqrt(np.mean(layer**2)))
    stamp(IN+2.234, layer, 1., .59)
    stamp(IN+2.261, layer, .29, -.86)


def impact(tracks):
    # The ticket falls. Everything, including the carriage fan, holds
    # still while she draws back her shoulders. No cut to the card.
    quiet = round((LAUNCH-.23)*RATE)
    cut = round((LAUNCH-.057)*RATE)
    MIX[quiet:cut] *= np.linspace(1, 0, cut-quiet)[:, None]
    MIX[cut:round(OUT*RATE)] = 0.

    # Her hands let go of the quilt three frames apart. The springs
    # unload on the way in, before the weight hits the pillow.
    insert(LAUNCH+.035, tracks["cloth"], .162, .63, 1.21)
    insert(LAUNCH+.17, tracks["cloth"], .137, -.76, 1.08)
    wire = tracks["wire"][round(.112*RATE):round(1.19*RATE)]
    insert(LAUNCH+.14, wire, .37, .22, .82)
    hush(LAUNCH+.052, .466, 212, .111)
    insert(STRIKE-.027, tracks["attack_hit"], .36, -.06, .79)
    insert(STRIKE+.014, tracks["room_extra"], .255, .34, .87)
    knock(STRIKE, 65, .18, 0, .14)
    # Reverse the wet intake so it catches at the teeth on contact. The two
    # speeds drift apart on the way in; a second dry rasp follows the lens.
    intake = tracks["intake"][round(.208*RATE):round(.984*RATE)]
    insert(STRIKE-.119, intake, .406, -.31, .883, True)
    insert(STRIKE+.013, intake, .29, .46, .587, True)
    insert(STRIKE+.056, tracks["attack_breath"], .228, -.16, 1.1)
    insert(STRIKE+.396, tracks["cloth"], .174, .42, 1.20)
    strain(STRIKE+.23, .47, .095, .04)

    # The image closes over the lens two frames before the card comes back.
    left, right = round((OUT-6/FPS)*RATE), round((OUT-2/FPS)*RATE)
    MIX[left:right] *= np.linspace(1, 0, right-left)[:, None]
    # Round off coincident transients locally. Do not duck the instructions.
    hit = MIX[cut:right]
    hit[:] = .78*np.tanh(hit/.847)
    MIX[right:] = 0.
    knock(OUT+.07, 476, .052, -.24, .025)
    knock(OUT+.14, 274, .047, .24, .025)


def strain(start, length, level, pan):
    # Weight shifting on a cot: aperiodic stick/slip, then the slats settling.
    t = seconds(length)
    tension = noise(t, 15)
    phase = np.cumsum((113 + tension * 34 + 23*t) / RATE * (2*np.pi))
    strain = np.sin(phase) + .46*np.sin(2.18*phase) + .27*np.sin(4.3*phase)
    shape = np.sin(t*np.pi/length)**1.6
    rub = np.maximum(0., .37 + noise(t, 76) + tension*.21)
    stamp(start, (strain + .13*noise(t, 3500))*shape*rub, level, pan)


def room(tracks):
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

    # Tunnel rumble, then a few sounds that do not belong in the tour.
    hush(at(1, .54), 2.98, 84, .098, -.11)
    for i in range(3):
        insert(at(2, .75)+.119*i, tracks["drawer_catch"], .079, .56, 1.27-.18*i)
    insert(at(2, .854), tracks["cloth"], .083, .55, .88)
    insert(at(5, .875), tracks["paper_throat"], .194, -.72, 1.03)
    insert(at(6, .318), tracks["drawer_catch"], .136, .75, 1.16)
    hush(at(6, .3), 2.4, 135, .094, .42)
    strain(at(6, .391), 1.45, .032, .57)
    insert(at(6, .74), tracks["drawer_catch"], .136, .51)
    # Match safe07_knock.gd: wait .96 s, copy the two taps, add an extra
    # after .64 s. The last hit is on our side of the locked door.
    second = EDGES[7] + 63/FPS - (.96+.35+.64)
    for i in range(2):
        insert(second-.35+i*.35, tracks["room_knock"], .35, -.63, 1.-.036*i)
        insert(second+.96+i*.35, tracks["room_answer"], .365, .64, .99+.025*i)
    insert(second+1.95, tracks["room_extra"], .419, -.09, .88)

    insert(IN+.155, tracks["drawer_catch"], .182, -.68, .62)
    insert(IN+.604, tracks["paper_throat"], .196, -.33, .726)
    insert(IN+.922, tracks["cloth"], .091, -.52, .91)
    insert(RIGHT-.55, tracks["attack_breath"], .103, .8, .83, True)
    insert(RIGHT-.042, tracks["foil_press"], .078, .51, .74)
    for grab, pan, pitch in [(RIGHT, .52, 73), (LEFT, -.36, 62)]:
        insert(grab-.142, tracks["cloth"], .106, pan, .84)
        knock(grab+.022, pitch, .112, pan, .092)
        strain(grab, .58, .068, pan)
    hush(RIGHT-.46, 1.81, 140, .04, .64)
    insert(LAUNCH-.708, tracks["paper_throat"], .173, -.63, 1.21)
    strain(LAUNCH-.79, .62, .039, .11)
    impact(tracks)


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
        sample = decode(ffmpeg, src, ",".join(filters))
        speech = np.nonzero(np.abs(sample) > np.abs(sample).max()*.015)[0]
        sample = sample[max(0, speech[0]-2160):speech[-1]+4320]
        at = EDGES[i]+clip["lead"]
        slack = EDGES[i+1]-at-len(sample)/RATE
        print(f"{i}: start {at:.3f} duration {len(sample)/RATE:.3f} spare {slack:.3f}")
        if slack < .05:
            raise ValueError(f"Voice crosses cut {i}")
        sample = sample / np.sqrt(np.mean(sample**2))
        sample = np.tanh(sample * .219) * .58
        if i == 6:
            whisper(sample)
        stamp(at, sample, 1.)
        for delay, gain, pan in [(.026, .097, -.68), (.049, .084, .73), (.081, .048, .35), (.122, .03, -.3)]:
            stamp(at+delay, sample, gain, pan)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ffmpeg")
    ap.add_argument("takes", type=Path)
    ap.add_argument("output", type=Path)
    ap.add_argument("--project", type=Path, default=Path(__file__).resolve().parents[3] / "Build/floor-protocol")
    args = ap.parse_args()
    narration(args.ffmpeg, args.takes)
    room(bedroom_sounds(args.project, args.ffmpeg))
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
