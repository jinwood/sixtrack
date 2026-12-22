"""Swell, Ratchet, Slide and Chord, the sound modules enemies drop.

Each clip starts from the chamber's own repeat sample, so a module changes the
note without moving it. Writes four WAV banks to audio/, one clip after another
at a fixed length. src/timbre.gd slices them. Needs NumPy and a C++ compiler
for riot_dsp.cpp. Run from the repository root.
"""
import wave

import numpy as np

from riot import SR, TAU, clock, db, drive, fades, filt, hz, ladder, noise, sample

NOTES = [45, 52, 55, 57, 60, 64]  # A2 E3 G3 A3 C4 E4
RATE = 24000
CLIP = .6                         # Seconds per clip. Matches MOD_LENGTH in src/timbre.gd.
STEPS = 4                         # Swell repeats before it holds.


def stereo(x):
    return np.stack([x, x], 1) if x.ndim == 1 else x


def add(*parts):
    out = np.zeros((max(map(len, parts)), 2))
    for x in parts:
        out[:len(x)] += stereo(x)
    return out


def energy(x):
    return np.sqrt(np.sum(filt(stereo(x), 120, mode='hp')**2)+1e-12)


def match(x, reference, gain=0.):
    return x*energy(reference)/energy(x)*db(gain)


def shot(slot):
    """The repeat sample without its silent lead-in, and the length of that lead-in."""
    x = stereo(sample(f'shot{slot}01'))
    lead = np.argmax(abs(x).max(1) > 1e-4)
    return x[lead:], lead


def root(x, f):
    t = np.arange(480, 11000)/SR
    return np.angle(np.sum(stereo(x)[480:11000].mean(1)*np.exp(-1j*TAU*f*t)))


def harmonics(phase, f, top=9000):
    return sum(np.sin(h*phase)/h for h in range(1, int(top/f)))


def swell(slot, step):
    """The same pitch. Each step opens the filter and adds drive."""
    dry, _ = shot(slot)
    n = int(.5*SR)
    t, f, u = clock(n), float(hz(NOTES[slot])), step/STEPS
    env = (np.exp(-t*(9-4*u))*fades(n, .002, .06))[:, None]
    cutoff = f*2+[0, 500, 1300, 2800, 5200][step]*(.35+.65*np.exp(-t*(12-6*u)))

    def voice(shift):
        sides = [harmonics(TAU*f*2**(cents/1200)*t+shift, f, 10000)+.8*harmonics(TAU*f*t+shift, f, 10000)
                 for cents in (-2, 2)]
        x = ladder(np.stack(sides, 1)*.25, cutoff, .05+.12*u, 1+1.5*u)
        return drive(x*1.4, 1+2.5*u)*env

    # Line the root up with the shot's own, or the two cancel and leave its fifth.
    x = voice(root(dry, f)-root(voice(0.), f))
    return match(add(dry*(1-.5*u), match(x, dry, -3+4*u)), dry, .8*step+2.8)


def ratchet(slot):
    """Three 32nds, each a little louder."""
    dry, _ = shot(slot)
    step = SR//16
    out = np.zeros((int(.45*SR), 2))
    for i, gain in enumerate([.75, .85, 1.]):
        n = step if i < 2 else int(.3*SR)
        t = clock(n)
        hit = dry[:n]*(np.exp(-t*(16 if i < 2 else 5))*fades(n, .0008, .008))[:, None]
        click = filt(noise(n), 3200, 1.2, 'bp')*np.exp(-t*170)*.175*abs(dry).max()
        out[i*step:i*step+n] += gain*(hit+stereo(click))
    return match(out, dry, 5.3)


def slide(slot):
    """Bend in from the chamber before, like a tied acid line."""
    dry, _ = shot(slot)
    n = int(.42*SR)
    t, f = clock(n), float(hz(NOTES[slot]))
    before = NOTES[slot-1]
    while before-NOTES[slot] > 12:
        before -= 12
    semitones = (before-NOTES[slot])*(1-np.clip(t/.095, 0, 1)**1.5)
    phase = TAU*np.cumsum(f*2**(semitones/12))/SR
    x = harmonics(phase, max(f, float(hz(before))))*.35
    x = drive(ladder(x, f*2+2600*np.exp(-((t-.09)/.09)**2), .22, 1.8)*1.3, 1.8)
    x = stereo(x*np.exp(-np.maximum(0, t-.09)*6)*fades(n, .003, .06))
    # Keep only the shot's attack. Its steady pitch would smear the bend.
    return match(add(x, match(filt(dry, 700, mode='hp'), x, -10)), dry, 5.5)


def chord(slot, other):
    """One of the other loops joining in. The game adds up to two beside the shot."""
    dry, _ = shot(slot)
    n = int(.5*SR)
    t, note = clock(n), NOTES[other]
    while note < NOTES[slot]:
        note += 12
    f = float(hz(note))
    x = filt(harmonics(TAU*f*t, f)*.3, f*1.6+2200*np.exp(-t*16), .8)*np.exp(-t*7)*fades(n, .004, .08)
    left = (other-slot) % 6 % 2
    return match(x[:, None]*([1, .3] if left else [.3, 1]), dry, -2.9)


def bank(name, clips):
    """The game plays a clip at the gain of the shot it replaces."""
    size = round(CLIP*RATE)
    out = []
    for slot, x in clips:
        x = np.concatenate([np.zeros((shot(slot)[1], 2)), x])
        x = filt(x, 10500, poles=2)
        x = np.pad(x, ((0, int(CLIP*SR)), (0, 0)))[:int(CLIP*SR)][::SR//RATE]
        x[-240:] *= np.linspace(1, 0, 240)[:, None]
        assert len(x) == size
        out.append(x)
    pcm = np.concatenate(out)
    peak = abs(pcm).max()
    assert peak < 1, (name, peak)
    with wave.open(f'audio/mod_{name}.wav', 'wb') as file:
        file.setnchannels(2)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((pcm*32767).round().astype('<i2').tobytes())
    print(f'{name}: {len(out)} clips, peak {peak:.3f}')


if __name__ == '__main__':
    slots = range(6)
    bank('swell', [(s, swell(s, step)) for s in slots for step in range(1, STEPS+1)])
    bank('ratchet', [(s, ratchet(s)) for s in slots])
    bank('slide', [(s, slide(s)) for s in slots])
    bank('chord', [(s, chord(s, (s+i) % 6)) for s in slots for i in range(1, 6)])
