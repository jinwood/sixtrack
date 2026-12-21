"""Orbit. Standalone finale with a gated octave pulse and a broken beat."""
from pathlib import Path
import numpy as np
from finale_demos import Session
from score import RATE, TAU, band, encode, envelope, phase, times

BPM = 138
BEAT = 60/BPM
BARS = 40


def pulse(s, at, note, accent, cutoff, pan):
    # Two oscillators with a soft filter pluck and dotted stereo repeats.
    t = times(.195)
    p = phase(t,note)
    x = np.sin(p)+.34*np.sin(2.004*p)+.24*np.sin(3*p+.4)
    snap = sum(np.sin(p*h)/h for h in range(1,15))
    x += band(snap,440,cutoff)*np.exp(-21*t)*1.85
    x *= envelope(t,.003,.033)*np.exp(-13*t)
    s.put(at,x,accent,pan,.24)
    for j in (1,2):
        s.put(at+.75*j,x,accent*.39**j,(-1)**j*.71,.19)


def cloud(s, at, notes, gain):
    # A slow stereo chord breathes on the spaces between the kicks.
    t = times(BEAT*4.5)
    shape = envelope(t,.38,.47)*(.72-.28*np.cos(TAU*t/BEAT))
    for side in (-1,1):
        y = np.zeros_like(t)
        for note in notes:
            p = phase(t,note)*(1+side*.004)+s.rng.uniform(-3,3)
            p += .24*np.sin(12*t+side)
            y += np.sin(p)+.32*np.sin(p*2)+.19*np.sin(p*3)
        s.put(at,shape*y,gain,side*.91,.46)


def reply(s, at, note, beats, pan, down):
    # A short glide into a resonant pulse, answered by a filtered echo.
    t = times(BEAT*beats)
    u = t/t[-1]
    p = phase(t,note)+phase(.037*(1-np.exp(-t/.037)),note)*(.36 if down else -.22)
    sweep = 1.6+9*(1-u)**3+1.3*np.sin(TAU*u)
    x = np.zeros_like(t)
    for h in range(1,16):
        r = h/sweep
        x += np.sin(h*p)*(1+4*np.exp(-((r-.86)/.19)**2))/(h*(1+r**5))
    x = band(np.tanh(x),200,3900)*envelope(t,.004,.024)
    s.put(at,x,.162,pan,.27)
    for j in (1,2,3):
        s.put(at+.5*j,band(x,390,2100),.14*.43**j,(-1)**j*.64,.18)


def low(s, at, note, duration, gain):
    t = times(duration*BEAT)
    p = phase(t,note)-.58*np.exp(-81*t)
    y = np.sin(p)+.37*np.sin(2*p+.25)+.24*np.sin(4*p)*np.exp(-16*t)
    s.put(at,np.tanh(1.42*y)*envelope(t,.009,.034)*np.exp(-2*t),gain)


def breaks(s, b, bar, full):
    # Offset the ghost snares and shakers a few milliseconds behind the bass.
    for step in ([0,3,6,10,14] if bar%2 else [0,6,9,10]):
        if not full and step in (3,9,14):
            continue
        s.drum(b+step/4,'kick',.76 if step==0 else (.34 if step==9 else .61),speed=1.14)
    for step in (4,12):
        s.drum(b+step/4,'snare',.85 if full else .66,0,.16,1.07)
        s.drum(b+step/4+.032,'snare',.25,-.26,.14,.88)
    for step in ([2,7,11,13,15] if bar%2 else [3,6,9,14]):
        s.drum(b+step/4+.014,'snare',.21 if full else .105,-.27,.08,1.26)
    for step in range(16):
        if step%2==1 and not full:
            continue
        level = [.105,.16,.36,.19][step%4]
        s.drum(b+step/4+.014*(step%2),'hat',level,.38*(-1)**step,speed=1.19 if step%2 else .94)
    if full:
        t = times(.14)
        for off in (.5,1.75,2.5,3.5):
            y = band(s.rng.normal(size=len(t)),1750,8650)
            s.put(b+off,y*envelope(t,.008,.025)*np.exp(-21*t),.163,-.45,.17)
    if bar%4==3:
        for j in range(4):
            s.drum(b+3.5+j/8,'snare',.19+.095*j,-.48+.27*j,.14,1.18-.07*j)


def render():
    s = Session(BPM,round((4*BARS*BEAT+1.7)*RATE))
    snare = s.kit['snare']
    s.kit['snare'] = (snare-.46*band(snare,2450,15000))*np.minimum(1,np.arange(len(snare))/(RATE*.003))
    chords = {36:[55,60,63,74],32:[56,60,63,70],34:[53,58,62,72],29:[53,60,63,68]}
    for bar in range(BARS):
        b = bar*4
        full = 8<=bar<20 or bar>=28
        space = 20<=bar<24
        root = 36 if bar<6 else [36,36,32,34,36,29,32,34][bar%8]
        if 24<=bar<28:
            root = [32,29,36,34][bar-24]
        cloud(s,b,chords[root],.046 if space or bar>=24 else .033)

        if not space:
            # A two-bar syncopated octave figure leaves slots for the replies.
            steps = [(0,12),(2,24),(3,12),(6,36),(8,12),(9,24),(12,36),(14,24)]
            if bar%2:
                steps = [(0,12),(2,24),(5,36),(6,12),(8,24),(11,31),(13,24),(15,12)]
            for k,octave in steps:
                n = root+octave
                if bar>=24 and k in (6,12):
                    n = chords[root][-1] if k==6 else chords[root][2]+12
                pulse(s,b+k/4,n,.174 if octave>=24 else .129,
                      min(4400,1250+bar*450),.27*np.sin(k+bar))
            for off in (0,1,2,3):
                low(s,b+off,root,.73,.23)
                if full:
                    low(s,b+off+.76,root+12,.21,.135)
            if bar<4 or 24<=bar<26:
                for off in range(4):
                    s.drum(b+off,'kick',.55,speed=1.13)
                    s.drum(b+off+.5,'hat',.26,.33)
            else:
                breaks(s,b,bar,full)

        if space:
            for j,n in enumerate([60,67,74,70]):
                pulse(s,b+[0,.75,2,2.5][j],n,.18,2900,.5*(-1)**j)
            low(s,b,root,1.55,.18)
        if full or space:
            for step,note,dur in [[(3,60,.39),(10,67,.55)],[(2,63,.45),(7,62,.36),(14,55,.42)],
                                  [(6,60,.57),(11,72,.33)],[(3,65,.31),(9,62,.68)]][bar%4]:
                reply(s,b+step/4,note,dur,.36*(-1)**step,step%2)
        if bar in (3,7,15,23,27,35):
            s.lift(b+4,1.65)
        if bar in (4,8,20,28,36):
            t = times(1.1)
            for side in (-1,1):
                crash = band(s.rng.normal(size=len(t)),3200,12000)
                s.put(b,crash*envelope(t,.002,.07)*np.exp(-5.4*t),.118,.8*side,.38)
        if 12<=bar<20 or bar>=32:
            # A higher phrase only enters on the second pass.
            for off,n in zip([.5,1.75,3],[[75,74,67],[70,72,67],[68,70,75],[74,70,65]][bar%4]):
                pulse(s,b+off,n,.15,3900,-.26)
    low(s,BARS*4,36,2,.24)
    pulse(s,BARS*4,72,.25,4200,0)
    return s.finish(4.2)


if __name__ == '__main__':
    out = Path('build')
    out.mkdir(exist_ok=True)
    audio = render()*.69
    encode(out/'Orbit.mp3',audio,'libmp3lame')
    excerpt = audio[round(32*BEAT*RATE):round(64*BEAT*RATE)].copy()
    excerpt[-3200:] *= np.linspace(1,0,3200)[:,None]
    encode(out/'Orbit-break.mp3',excerpt,'libmp3lame')
