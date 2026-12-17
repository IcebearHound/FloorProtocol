"""Stereo effects reel for the 101 hallway camera. NumPy 2.3.5.
Original beds, key, wood and steel impacts; no recordings.
Run from the project root. Voices use the separate dialogue bus.
"""
from pathlib import Path
import wave

import numpy as np

OUT = Path("assets/door101")
RATE = 24000
N = int(14.75 * RATE)
rng = np.random.default_rng(78541)
reel = np.zeros((N, 2))


def field(t, low, high):
    f = np.fft.rfftfreq(len(t), 1 / RATE)
    x = np.fft.rfft(rng.normal(size=len(t)))
    y = np.fft.irfft(x / np.sqrt((1 + (f/high)**6) * (1 + (low / (f+.05))**6)), n=len(t))
    return y / np.std(y)


def pulse(t, fade, attack=.001):
    return (1 - np.exp(-t/attack)) * np.exp(-t/fade)


def place(waveform, at, gain, pan):
    for seconds, level, side in [(0,1,pan),(.027,.18,-pan),(.061,-.121,.24),(.105,.124,-.22),(.161,-.070,.48),(.234,.056,-.30)]:
        for channel in [0, 1]:
            ear = (2 * channel - 1) * side
            pos = round(RATE * (at + seconds + .00037 * (1-ear)))
            n = min(N-pos, len(waveform))
            reel[pos:pos+n,channel] += waveform[:n] * gain * level * np.sqrt(.5 + .5 * ear)


def hit(at, gain, material, pan):
    t = np.arange(int(RATE * 1.32)) / RATE
    modes = {"steel": [48, 57, 101, 117, 237, 278, 381, 399, 732],
             "wood": [91, 147, 190, 318, 366, 514, 881],
             "pin": [420, 657, 892, 1887, 2765, 4129, 5400],
             "heel": [69, 119, 174, 330]}[material]
    metal = material == "steel"
    tiny = material == "pin"
    decay = .235 if metal else .036 if tiny else .072
    moving = field(t, 310 if tiny else 47, 5200 if tiny else 260)
    body = moving * pulse(t, .011 if tiny else .051)
    strike = field(t, 480, 9800 if tiny else 4900)
    body += strike * (.35 if tiny else .21) * pulse(t, .013)
    if metal:
        body += strike * .052 * pulse(t, .145, .023)
        mass = 1. + rng.uniform(-.23, .18)
        body += field(t,38,148) * pulse(t,.099,.004)*mass*1.95
        body += field(t,110,390) * pulse(t,.16,.023)*.6
        body += field(t,372,1000) * pulse(t,.053,.004)*.29
        body += field(t,55,377) * pulse(np.maximum(t-.108,0.),.041)*.55
    for i,freq in enumerate(modes):
        darkness = i*.24 + 1.
        pitch = freq*rng.uniform(.992,1.008)
        phase = t * pitch + .47 * np.exp(-t*86.) if metal else t * pitch
        body += np.sin(np.pi*2*phase) * pulse(t,decay/darkness) * .86/darkness
    place(body, at, gain, pan)
    if metal:
        # The sheet flexes, the handle rattles, then the closer recoils.
        for shift, amp in [(.019,.25),(.057,.17),(.165,.19),(.201,.12)]:
            hit(at+shift, gain*amp, "pin", pan)


def scuff(at, gain, pan, width):
    t = np.arange(round(RATE * width)) / RATE
    texture = field(t, 295, 2400) + .44 * field(t, 90, 425)
    moment = np.sin(t*np.pi/width)**2
    place(texture * moment * (.6+.23*np.sin(t*300.)), at, gain, pan)


t = np.arange(N) / RATE
for ear in [0,1]:
    reel[:,ear] += .0024 * field(t, 1300, 5400)
    reel[:,ear] += .007 * field(t, 62, 280)
    reel[:,ear] += np.sin(2*np.pi*100*t) * (.006+.0015*np.sin(2.*t))
scuff(.004, .056, -.72, .24)
hit(.27, .287, "wood", -.77)
hit(.314, .083, "pin", -.67)
scuff(.417, .059, -.69, .225)
hit(.603, .048, "pin", -.76)
hit(.68, .111, "pin", -.76)
hit(.71, .054, "pin", -.76)
hit(.806, .051, "heel", -.38)
hit(1.02, .048, "steel", .69)
hit(1.29, .039, "steel", .69)
scuff(2.135, .02, -.23, .12)
hit(4.76, .105, "steel", .69)
hit(7.82, .139, "steel", .69)
scuff(9.678, .013, 0., .54)
scuff(10.76, .02, 0., .36)
hit(11.64, .198, "steel", .69)
hit(12.43, .25, "steel", .69)
hit(13.30, .312, "steel", .69)
scuff(13.418, .05, .67, .384)
hit(13.725, .044, "pin", .69)
reel *= np.clip(np.minimum(t,14.75-t)[:,None]/.038,0,1)
reel = np.tanh(reel)
OUT.mkdir(exist_ok=True,parents=True)
with wave.open(str(OUT/"corridor.wav"),"wb") as master:
    master.setnchannels(2)
    master.setsampwidth(2)
    master.setframerate(RATE)
    master.writeframes((reel * (25800 / np.max(np.abs(reel)))).astype("<i2").tobytes())
