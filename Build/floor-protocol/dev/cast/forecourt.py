"""Cut the 03 call and print the distant voices into eight directional stems.

Run with the same offline Python + NumPy as speech.py. The original shouter
is the only voice. One dry hero and the first eight taxis play at their own
3-D positions; every more distant taxi has its own pitched take printed at
its lamp cue. Don't spend thousands of hardware voices on the horizon.
"""
from pathlib import Path
import json
import wave

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
DEST = ROOT / 'assets/forecourt'
RATE = 24000
RINGS = 24
SECTORS = 8


def read(path):
    with wave.open(str(path)) as w:
        assert (w.getframerate(), w.getnchannels(), w.getsampwidth()) == (RATE, 1, 2)
        return np.frombuffer(w.readframes(w.getnframes()), '<i2') / 32768.


def write(name, x):
    with wave.open(str(DEST / (name + '.wav')), 'wb') as w:
        w.setparams((1, 2, RATE, 0, 'NONE', 'not compressed'))
        w.writeframes(np.rint(x.clip(-1, 1) * 32767).astype('<i2').tobytes())


def shift(x, speed):
    return np.interp(np.arange(0, len(x), speed), np.arange(len(x)), x)


def layer(track, at, x, gain=1.):
    i = int(at * RATE)
    n = min(len(x), len(track) - i)
    if n > 0:
        track[i:i+n] += x[:n] * gain


def smooth(x):
    a = np.clip(x, 0., 1.)
    return a*a*(3.-2.*a)


def echo(x, decay, seed):
    # Dense air, gradually losing the top end. Keep the consonant dry.
    rng = np.random.default_rng(seed)
    t = np.arange(2*RATE) / RATE
    ir = rng.normal(size=len(t)) * np.exp(-t / decay) * smooth((t-.032)/.09)
    ir = np.convolve(ir, np.hanning(12), 'same')
    ir /= np.linalg.norm(ir)
    n = len(x) + len(ir)
    return np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)[:len(x)]


def bake(folder):
    entries = json.loads((folder/'manifest.json').read_text(encoding='utf8'))['lines']
    asset = next(v['file'] for v in entries.values()
                 if v['name'] == '检修位 · 未核验的声音' and v['text'] == '这儿漏了！来个人！')
    voice = read(folder/asset)[int(.884*RATE):]
    voice[-180:] *= np.linspace(1., 0., 180)
    # Steal a breath from the end, then let the dry mouth cut through it.
    mouth = np.zeros(int(1.47*RATE))
    layer(mouth, .012, shift(voice[-2700:][::-1], .8) * np.linspace(0., .39, 3375))
    layer(mouth, .084, voice)
    layer(mouth, .097, shift(voice, .552), .42)
    layer(mouth, .188, shift(voice, .934), .19)
    mouth += .116 * echo(mouth, .185, 101)
    write('bay_mouth', mouth * .81 / abs(mouth).max())

    horizon = np.zeros((SECTORS, int(9.82*RATE)))
    t = np.arange(horizon.shape[1]) / RATE
    for sector, track in enumerate(horizon):
        rng = np.random.default_rng(13100+sector)
        for ring in range(2, RINGS+1):
            # Same angular index and leading edge as forecourt_procession.gd.
            for lane in range(ring):
                i = sector*ring+lane
                reach = 8.36*(ring/RINGS)**.78 + .084*((i*.618034+ring*.37) % 1.)
                pitch = rng.uniform(.57, 1.09) * (1.-.16*ring/RINGS)
                take = shift(voice, pitch)
                level = rng.uniform(.44, 1.1) / ring**.62
                layer(track, reach + .084, take, level)
                layer(track, reach + rng.uniform(.14, .28), shift(take, .747), level*.28)
        # Early distinct voices, then a pressure front. The same mouth a
        # full octave down disappears abruptly before the glass takes over.
        track += .19 * echo(track, .36, 57216+sector)
        track *= smooth((9.19-t)/.45) * (.61+.39*smooth((t-1.)/6.8))
    horizon *= .65/abs(horizon).max()
    for i, track in enumerate(horizon):
        write(f'bay_horizon_{i}', track[:round(9.2*RATE)])

    # Two frequencies of glass above the project's own knuckle strikes.
    knocks = read(ROOT/'assets/after_hours/cinder_signal.wav')
    frame = np.zeros(int(1.54*RATE))
    for at, speed, volume in [(.012, .84, .46), (.458, 1.03, .83), (.654, 1.01, .69), (1.201, 1., .50)]:
        tap = shift(knocks[:5750], speed)
        layer(frame, at, tap, volume)
        dt = np.arange(8400) / RATE
        for freq in [385., 960., 1430.]:
            layer(frame, at+.011, np.sin(dt*freq*speed*2*np.pi)*np.exp(-dt*23.), volume*.062)
    write('bay_glass', frame + .13*echo(frame, .153, 300))


if __name__ == '__main__':
    bake(ROOT/'assets/voice/qwen')
