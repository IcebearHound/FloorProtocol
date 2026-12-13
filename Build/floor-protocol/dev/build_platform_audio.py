"""Build the station handset stems with the project's Mandarin voice.
Run with Python 3 on Windows (Huihui Desktop). No external audio or samples.
"""
from array import array
from math import pi, sin, exp
from pathlib import Path
from random import Random
import subprocess
import tempfile
import wave

OUT = Path(__file__).resolve().parents[1] / "assets/five-day/authored"
HZ = 22050
VOICE = r"""
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Speech
$s=New-Object System.Speech.Synthesis.SpeechSynthesizer
$s.SelectVoice('Microsoft Huihui Desktop')
$f=New-Object System.Speech.AudioFormat.SpeechAudioFormatInfo(22050,[System.Speech.AudioFormat.AudioBitsPerSample]::Sixteen,[System.Speech.AudioFormat.AudioChannel]::Mono)
try {
  $s.Rate=$env:CALL_RATE
  $s.SetOutputToWaveFile($env:CALL_FILE,$f)
  $s.Speak($env:CALL_LINE)
  $s.SetOutputToNull()
} finally { $s.Dispose() }
"""
rng = Random(7001)


def write(stem, values):
    with wave.open(str(OUT / ("platform-" + stem + ".wav")), "wb") as out:
        out.setparams((1, 2, HZ, 0, "NONE", ""))
        out.writeframes(array("h", [int(max(-31000, min(31000, s))) for s in values]).tobytes())


def phone(tmp, stem, line, stranger=False):
    import os
    path = str(Path(tmp) / "line.wav")
    subprocess.run(["powershell.exe", "-NoProfile", "-Command", VOICE], check=True,
                   env=dict(os.environ, CALL_FILE=path, CALL_RATE="1" if stranger else "2", CALL_LINE=line))
    with wave.open(path, "rb") as audio:
        pcm = array("h", audio.readframes(audio.getnframes()))
    low = high = 0.
    out = []
    for x in pcm:
        # Narrow the handset's pass band. The second set of steps has a short
        # second reflection whereas the number in the directory is dry.
        low += .084 * (x - low)
        high += .57 * (x - high)
        y = (high - low) * 1.68 + rng.uniform(-88, 88)
        if stranger and len(out) >= 1918:
            y += out[-1918] * .31
        out.append(y)
    write(stem, out)


def redial():
    for i in range(int(HZ * 1.32)):
        t = i / HZ
        j = int(t / .125)
        u = t - j * .125
        click = 9800 * exp(-t * 62) * rng.uniform(-1, 1)
        if j < 4:
            a, b = [(770, 1209), (697, 1477), (941, 1336), (852, 1209)][j]
            env = max(0, min(1, u * 160, (.088 - u) * 110))
            tone = 2700 * (sin(2*pi*a*t) + sin(2*pi*b*t))
        else:
            env = max(0, min(1, (t - .62) * 50, (1.25 - t) * 50))
            tone = 3900 * sin(2*pi*450*t)
        yield click + tone * env + rng.uniform(-65, 65)


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        phone(tmp, "incoming", "你数漏了。黄线外那个，也算上吧？", True)
        phone(tmp, "accepted", "好。我上车了。", True)
        phone(tmp, "reply", "社区值守台。请核对随行人数。")
        phone(tmp, "aboard", "是你让我上来的。", True)
    write("redial", redial())
