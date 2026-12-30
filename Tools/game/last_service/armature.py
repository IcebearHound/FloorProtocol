"""B3 switchboard sound effects. Modal double gong, Bakelite armature,
and the measured feel of two reflections off the outer concrete wall.
No external samples. Run with the same Python/NumPy as countertone.py.
"""
from pathlib import Path
from math import pi
import hashlib
import re
import wave

import numpy as np

GAME = Path(__file__).resolve().parents[3] / 'Build/floor-protocol'
RATE = 48000
STEP = .039
GONGS = [[651, 1109, 1388, 1956, 2885, 3801, 5584],
         [784, 1251, 1576, 2279, 3247, 4328, 6688]]
POWER = [1., .39, .67, .63, .25, .15, .074]
REVERB = [.163, .056, .159, .11, .059, .038, .016]


def rattle(wet, at, length, depth, rnd):
    offset = round(at*RATE)
    clock = np.arange(round(length*RATE))/RATE
    noise = rnd.standard_normal(clock.size)
    tap = np.sin(2*pi*246*clock)+.78*np.sin(2*pi*382*clock)+.74*np.sin(2*pi*114*clock)
    tap = .83*tap+.59*np.convolve(noise, np.ones(5)*.2, mode='same')+.15*noise
    wet[offset:offset+clock.size] += depth*tap*np.exp(-clock*106)


def strike(count):
    rng = np.random.default_rng(7592)
    duration = STEP*count
    clock = np.arange(round((duration+.364)*RATE))/RATE
    track = np.zeros_like(clock)
    rattle(track, .001, .07, .49, rng)
    for i in range(count):
        at = .018+i*STEP+rng.uniform(-.003,.003)
        rattle(track, at, .024, .34, rng)
        t = np.maximum(clock-at, 0.)
        impact = np.minimum(t/.00091,1.)*rng.uniform(.87,1.14)
        for tone,amp,decay in zip(GONGS[i%2], POWER, REVERB):
            hz = tone*rng.uniform(.998,1.002)
            wobble = np.sin(2*pi*(hz*t+.017*np.sin(2*pi*19*t)))
            track += amp*impact*wobble*np.exp(-t/decay)
    stop = duration+.055
    track *= np.exp(-np.maximum(0.,clock-stop)/.042)
    rattle(track, stop, .072, .55, rng)
    rattle(track, stop+.026, .05, .219, rng)
    stem = track.copy()
    for delay, level in [(.014,.25),(.026,-.17),(.043,.135),(.078,-.107),(.101,.075),(.126,.059),(.17,-.034)]:
        first = int(delay*RATE)
        track[first:] += level*stem[:-first]
    track = np.tanh(track*.256)
    track *= np.clip((clock[-1]-clock)/.044,0.,1.)
    return np.round(np.clip(track,-1.,1.)*23800).astype('<i2')


def main():
    base = GAME/'assets/audio/field'
    settings = (base/'handset.wav.import').read_text(encoding='utf8')
    for name, n, uid in [('b3_tap',4,'bgi4rt3l7ae5n'),('b3_burr',19,'cabvtcphs6qt1')]:
        f = base/(name+'.wav')
        with wave.open(str(f),'wb') as wav:
            wav.setparams((1,2,RATE,0,'NONE','not compressed'))
            wav.writeframes(strike(n).tobytes())
        # Required Godot import-cache basename (hash of URI, not the data).
        uri = 'res://'+f.relative_to(GAME).as_posix()
        key = hashlib.md5(uri.encode(),usedforsecurity=False).hexdigest()
        card = re.sub(r'uid://[0-9a-z]+','uid://'+uid,settings)
        card = re.sub(r'handset\.wav-[0-9a-f]+',f.name+'-'+key,card)
        card = card.replace('handset.wav',f.name).replace('compress/mode=2','compress/mode=0')
        f.with_suffix('.wav.import').write_text(card,encoding='utf8',newline='\n')


if __name__=='__main__':
    main()
