"""Synthesize the four 07 night shift tells, mono PCM at 32 kHz.

Legacy prototype. Use a scratch directory, not the Sound masters in assets/audio.
One seeded generator feeds all four voices in sequence.
"""
import argparse
from pathlib import Path
import wave

import numpy as np

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("output", type=Path)
wavdir = parser.parse_args().output
wavdir.mkdir(parents=True, exist_ok=True)
rate=32000
rng=np.random.default_rng(731)


def bed(a,b,low,high,gain,attack=.025):
    span=b-a
    t=np.arange(int(span*rate))/rate
    f=np.fft.rfftfreq(len(t),1/rate)
    res=rng.normal(0,1,len(f))+1j*rng.normal(0,1,len(f))
    ret=np.fft.irfft(res*np.exp(-((f-low)/(high-low))**2*1.65 - (low/(f+1e-3))**4*.4),len(t))
    y=ret/np.std(ret)*np.clip(t/attack,0,1)*np.clip((span-t)/.023,0,1)
    return burst(a,y*gain)


def burst(a,s):
    i=round(rate*a)
    n=min(len(data)-i,len(s))
    data[i:i+n]+=s[:n]


def strike(a,hz,decay,gain,bend=0,attack=.002):
    t=np.arange(int(decay*6*rate))/rate
    s=np.sin(2*np.pi*(hz*t+bend*.022*(1-np.exp(-t/.022))))
    burst(a,s*gain*np.exp(-t/decay)*np.minimum(1,t/attack))


def click(a,base,gain,tail):
    for partial,weight in ((1,1),(1.69,.57),(2.54,.43),(3.87,.25),(5.19,.17)):
        strike(a,base*partial,tail/partial**.87,gain*weight*.46,base*.113)
    bed(a,a+.024,base*.50,base*5.,gain*.45,.0012)


def rasp(a,b,base,wt,rattle):
    t=np.arange(int((b-a)*rate))/rate
    noise=rng.standard_normal(len(t))
    wobble=1+.1*np.sin(t*43)+.036*np.sin(t*96)+.25*t/(b-a)
    phase=np.cumsum(wobble*2*np.pi*base/rate)
    air=(np.sin(phase)+np.sin(phase*2.12)*.43+np.sin(phase*3.91)*.34)
    amp=(.55+.28*np.sin(t*rattle)+.04*np.convolve(noise,np.ones(15),mode="same"))*np.sin(np.pi*t/(b-a))**.69
    burst(a,wt*amp*air)


def off():
    global data
    data=np.zeros(int(1.35*rate))


def write(name,seconds):
    audio=data.copy()
    for delay,level in ((.014,.21),(.031,-.15),(.065,.11),(.101,-.071)):
        n=int(rate*delay)
        audio[n:]+=level*data[:-n]
    h=np.arange(int(rate*.31))/rate
    ir=rng.normal(0,1,len(h))*np.exp(-h*14)*np.minimum(1,h/.04)
    reverb=np.fft.irfft(np.fft.rfft(data,len(data)*2)*np.fft.rfft(ir,len(data)*2))[:len(data)]
    audio+=reverb/np.std(reverb)*np.std(audio)*.44
    audio=audio[:int(seconds*rate)]
    audio*=np.minimum(1,np.arange(len(audio))[::-1]/(.063*rate))
    audio=np.tanh(audio*.9)
    audio/=np.max(np.abs(audio))
    audio*=.89
    print(name,len(audio)/rate,round(20*np.log10(np.std(audio)),2))
    save(wavdir/('porter_'+name+'.wav'),audio)


def save(path,audio):
    with wave.open(str(path),'wb') as w:
        w.setparams((1,2,rate,0,'NONE','not compressed'))
        w.writeframes((audio*32760).astype('<i2').tobytes())


# Two impacts and a long intake before the rush.
off()
for a in [.009,.246]:
    strike(a,54,.137,1.,87)
    strike(a,121,.076,.51,114)
    bed(a,a+.103,70,525,.23,.002)
    click(a+.015,237,.35,.106)
    click(a+.046,565,.16,.06)
rasp(.14,.948,61,.74,68)
bed(.116,.963,207,843,.04,.24)
bed(.574,.918,125,466,.094,.139)
click(.84,286,.28,.061)
write('brute',1.06)

# Iris motor, gear train and the final detent.
off()
click(.008,762,.44,.035)
strike(.018,122,.061,.55,135)
click(.033,418,.43,.025)
bed(.018,.38,212,1202,.035,.134)
click(.068,619,.32,.028)
for i in range(13):
    click(.108+.009*i+.00049*i**2,580+26*i,.135,.012)
t=np.arange(int(.375*rate))/rate
p=2*np.pi*(695*t-162*t*t+.03*np.sin(37*t))
burst(.039,(np.sin(p)*.039+np.sin(p*2.01)*.012+np.sin(p*3.17)*.005)*np.sin(np.pi*t/.375))
click(.381,572,.51,.048)
click(.416,558,.25,.047)
bed(.368,.467,130,2200,.099,.002)
strike(.391,96,.067,.45,130)
write('watcher',.62)

# The receiver comes off its hook; the line breaks up.
off()
click(.009,302,.31,.061)
click(.029,421,.28,.039)
for i in range(27):
    a=rng.uniform(.038,.47)
    bed(a,a+rng.uniform(.004,.023),320,3600,rng.uniform(.014,.133),.001)
rasp(.066,.519,118,.23,68)
bed(.05,.51,621,1210,.032,.075)
bed(.26,.49,163,732,.05,.072)
strike(.04,1103,.195,.058,90,.044)
strike(.028,800,.158,.086,120,.041)
click(.477,384,.21,.047)
write('listener',.617)

# A packet of loose slips fans open on the inhale.
off()
for a,ns in ((.012,9),(.183,11),(.325,8)):
    for j in range(ns):
        k=a+rng.exponential(.043)
        bed(k,k+rng.uniform(.005,.067),422,rng.uniform(1998,5571),rng.uniform(.025,.067),.003)
    click(a+.03,rng.uniform(330,455),.238,.03)
rasp(.032,.522,62,.31,55)
bed(.094,.45,107,590,.037,.08)
bed(.31,.48,1625,3760,.04,.07)
strike(.423,72,.067,.31,97)
write('stalker',.62)
