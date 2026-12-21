"""Riot. A choir canon over hard trance, for Track 6 in Soundcheck.

The leader sings a tune built from the six chambers (A E G A C E). Two more
sections sing the same line one and two bars later. Bakes the five loop parts
and, with --song, a two-minute listening copy. Needs NumPy, FFmpeg and a C++
compiler for riot_dsp.cpp. Run from the repository root.
"""
import argparse
from concurrent.futures import ProcessPoolExecutor
import ctypes
import functools
import os
from pathlib import Path
import subprocess
import tempfile
import wave

import numpy as np

SR = 48000            # Render rate. The game's loops are stored at 32 kHz.
GAME_RATE = 32000
BEAT = SR//2          # 120 BPM
TAU = 2*np.pi
STEMS = ['pulse', 'drums', 'bass', 'part', 'lead']
KEYS = dict(pulse='pulse', drums=1, bass=0, part=2, lead=3)
TRIM = .110/.56       # Matches Overdrive, Pressure, Rivet and Furnace: about -33 LUFS in game.
ROOTS = [33, 33, 33, 33, 36, 36, 31, 31]
CHORDS = [(57,60,64), (57,60,64), (57,60,65), (57,60,64), (55,60,64), (55,59,64), (55,59,62), (55,59,62)]
CHORALE = [(45,57,64,72), (45,57,64,71), (45,57,65,72), (45,57,64,76),
           (48,55,67,76), (48,59,67,79), (43,59,67,74), (43,60,67,74)]
DESCANT = [88, 86, 89, 88, 91, 88, 86, 83]
THEME = [(0,69,1.5), (1.5,76,1.5), (3,79,1), (4,81,3.2),
         (8,84,1.5), (9.5,81,1.5), (11,79,1), (12,76,3.2),
         (16,76,1.5), (17.5,79,1.5), (19,84,1), (20,83,2), (22,79,1.8),
         (24,81,1.5), (25.5,79,1.5), (27,74,1), (28,71,2), (30,74,1.8)]
GATE = np.array([1, 0, .8, 1, 0, .85, 1, 0, .9, 0, 1, .8, 0, 1, .7, 1])
GAINS = dict(pulse=1., drums=1., bass=.661, part=.495, lead=.355)
SPACE = dict(drums=(1.1, 6000, .75, .01), bass=(2.4, 2600, 1.1, .03),
             part=(2.6, 5600, 1.25, .03), lead=(3., 6500, 1.35, .035))
PUMP = dict(bass=.85, part=.55, lead=.38)
SOPRANO, ALTO, TENOR, BASS = range(4)
VOWELS = dict(u=0., o=1., a=2., e=3.)
KICK_LEVEL = 0.6902
SONG_BARS = 60


@functools.lru_cache(None)
def dsp():
    """Compile the kernel once per run. Worker processes reuse the same file."""
    path = os.environ.get('RIOT_DSP')
    if not path:
        path = os.environ['RIOT_DSP'] = str(Path(tempfile.mkdtemp(prefix='riot-'))/'riot_dsp.so')
        source = Path(__file__).with_name('riot_dsp.cpp')
        subprocess.run([os.getenv('CXX', 'c++'), '-O3', '-ffast-math', '-shared', '-fPIC', '-o', path, source], check=True)
    lib = ctypes.CDLL(path)
    audio = np.ctypeslib.ndpointer(np.float64, flags='C')
    kinds = dict(a=audio, i=ctypes.c_int, f=ctypes.c_double)
    for name, args in dict(saws='aiiffiaa', svf='aafiiia', ladder='aaffia', choir='aaiiiffffiaa',
                           verb='aaiffffaa', glue='aaiffff', limit='aaif').items():
        getattr(lib, name).argtypes = [kinds[c] for c in args]
        getattr(lib, name).restype = None
    return lib


# Helpers

counter = [0]


def seed():
    counter[0] += 1
    return counter[0]


def noise(n):
    return np.random.default_rng(seed()).normal(size=n)


def hz(note):
    return 440*2**((np.asarray(note, float)-69)/12)


def db(x):
    return 10**(x/20)


def rms(x):
    return np.sqrt(np.mean(np.square(x))+1e-20)


def clock(n):
    return np.arange(n)/SR


def fill(value, n):
    return np.ascontiguousarray(np.broadcast_to(np.asarray(value, float), (n,)).copy())


def fades(n, attack, release):
    return np.minimum(1, clock(n)/attack)*np.minimum(1, (n-1-np.arange(n))/SR/release)


def each_side(process):
    @functools.wraps(process)
    def wrapped(x, *args, **kwargs):
        if x.ndim == 2:
            return np.stack([process(np.ascontiguousarray(x[:, c], float), *args, **kwargs) for c in (0, 1)], 1)
        return process(np.ascontiguousarray(x, float), *args, **kwargs)
    return wrapped


@each_side
def filt(x, cutoff, q=.707, mode='lp', poles=1):
    y = np.zeros_like(x)
    dsp().svf(x, fill(cutoff, len(x)), q, len(x), ['lp', 'bp', 'hp'].index(mode), poles, y)
    return y


@each_side
def ladder(x, cutoff, resonance, drive):
    y = np.zeros_like(x)
    dsp().ladder(x, fill(cutoff, len(x)), resonance, drive, len(x), y)
    return y


def saws(freq, n, voices, cents, width):
    left, right = np.zeros(n), np.zeros(n)
    dsp().saws(fill(freq, n), n, voices, cents, width, seed(), left, right)
    return np.stack([left, right], 1)


def drive(x, amount):
    return np.tanh(amount*x)/np.tanh(amount)


def sample(name):
    with wave.open(f'audio/{name}.wav') as file:
        x = np.frombuffer(file.readframes(-1), '<i2').reshape(-1, file.getnchannels()).mean(1)/32768
        rate = file.getframerate()
    return np.interp(np.arange(0, len(x), rate/SR), np.arange(len(x)), x)


# Drums

@functools.lru_cache(None)
def kick(root):
    """One oscillator: a fast knock, a short dive, then the root of the bar.

    It is 16 dB down when the first bass note lands an eighth of a second in.
    """
    t = clock(int(.34*SR))
    p = TAU*(float(hz(root))*t + 1.55*(1-np.exp(-62*t)) + .55*(1-np.exp(-420*t)))
    body = np.tanh(3.6*np.sin(p))/np.tanh(3.6)
    edge = filt(filt(body, 190, mode='hp'), 3000)*np.exp(-t/.03)
    # The tops of the game's own kick, without its 6 ms lead-in.
    knock = sample('kick')
    knock = np.pad(knock/abs(knock).max(), (0, len(t)))[288:288+len(t)]
    knock = filt(knock, 700, mode='hp', poles=2)
    knock = knock/abs(knock).max()*np.exp(-t/.012)
    hold = np.where(t < .062, 1, np.exp(-np.maximum(0, t-.062)/.036))
    return ((filt(body, 150, poles=2)+.42*edge)*hold+.55*knock)*fades(len(t), .0003, .05)*KICK_LEVEL


@functools.lru_cache(None)
def snare(tune=1., wires=1.):
    t = clock(int(.34*SR))
    n = noise(len(t))
    shell = np.sin(TAU*(186*tune*t-1.1*np.exp(-75*t)))*np.exp(-21*t)
    shell += .5*np.sin(TAU*331*tune*t)*np.exp(-30*t)
    rattle = filt(filt(n, 1700, mode='hp'), 9800)*(.7*np.exp(-19*t)+.6*np.exp(-95*t))
    mid = filt(n, 950*tune, 1.2, 'bp')*np.exp(-34*t)
    return np.tanh(1.5*shell+1.05*wires*rattle+1.1*mid)*fades(len(t), .0004, .05)


@functools.lru_cache(None)
def clap():
    t = clock(int(.3*SR))
    n = filt(noise(len(t)), 1350, .9, 'bp')*2.2
    hands = sum(np.where(t >= at, np.exp(-(t-at)*decay), 0)*gain
                for at, decay, gain in [(0, 260, .8), (.011, 260, .8), (.023, 24, 1.)])
    return np.tanh(n*hands)*fades(len(t), .0004, .05)


@functools.lru_cache(None)
def hat(decay, tone=1.):
    t = clock(int(min(.5, 6/decay)*SR))
    metal = sum(np.sign(np.sin(TAU*f*tone*t+f)) for f in (2371, 3517, 4129, 5347, 6421, 7873))/6
    x = filt(.6*metal+.55*noise(len(t)), 7300*tone, .8, 'hp', 2)
    return x*np.exp(-decay*t)*fades(len(t), .0006, .01)


@functools.lru_cache(None)
def snap(take):
    """Filtered noise only. A pitched filler here clashes with the chords and the A3 chamber."""
    t = clock(int(.11*SR))
    n = np.random.default_rng(40+take).normal(size=len(t))
    x = filt(filt(n, 2300, 1.3, 'bp')+.5*filt(n, 5200, .9, 'bp'), 900, mode='hp', poles=2)
    x *= (np.exp(-60*t)+.5*np.exp(-300*np.maximum(0, t-.009))*(t > .009))*fades(len(t), .0004, .02)
    return x/abs(x).max()


@functools.lru_cache(None)
def crash(seconds=2.6):
    t = clock(int(seconds*SR))
    sides = [noise(len(t))+.5*sum(np.sin(TAU*f*t*(1+.002*c)) for f in (3120, 4730, 5210, 6890, 8340)) for c in (0, 1)]
    x = np.stack([filt(side, 3300, .7, 'hp', 2) for side in sides], 1)
    return x*(np.exp(-2.1*t)*fades(len(t), .003, .3))[:, None]*.5


def riser(beats, low, high):
    n = int(round(beats*BEAT))
    u = np.linspace(0, 1, n)
    x = np.stack([filt(noise(n), low*(high/low)**u, 1.6, 'bp', 2) for _ in (0, 1)], 1)
    return x*(u**2.2*fades(n, .05, .012))[:, None]


def boom():
    t = clock(int(2.2*SR))
    return np.tanh(1.6*np.sin(TAU*(33*t-9*np.exp(-5.5*t))))*np.exp(-1.9*t)*fades(len(t), .002, .4)


# Voices

@functools.lru_cache(1024)
def section(part, note, beats, vowels, singers, breath, vibrato, width, pan, attack, release, take):
    n = int(round(beats*BEAT))+int(release*SR)
    t = clock(n)
    points = [VOWELS[c] for c in vowels]
    shape = np.interp(t/(beats*.5), np.linspace(0, 1, len(points)), points) if len(points) > 1 else np.full(n, points[0])
    left, right = np.zeros(n), np.zeros(n)
    dsp().choir(fill(hz(note), n), np.ascontiguousarray(shape, float), n, singers, part,
                breath, vibrato, width, pan, take*31+note, left, right)
    x = np.stack([left, right], 1)
    env = np.minimum(1, t/attack)**1.3*np.clip((n-1-np.arange(n))/SR/release, 0, 1)**1.6
    return x/rms(x)*.2*env[:, None]


def sing(part, note, beats, vowels='a', singers=6, breath=.035, vibrato=17, width=.75, pan=0., attack=.09, release=.28):
    return section(part, note, beats, vowels, singers, breath, vibrato, width, pan, attack, release, seed()%4+1)


def chant(part, notes, beats):
    """A short 'dah': a puff of consonant, then a fast opening vowel."""
    x = sum(sing(part, n, beats, 'oa', 5, .05, 0, .8, attack=.014, release=.1) for n in notes)
    n = int(.035*SR)
    x[:n] += (filt(noise(n), 2600, .9, 'bp')*np.exp(-150*clock(n))*2.1*rms(x))[:, None]
    return x*np.exp(-3.2*clock(len(x)))[:, None]


def stack(notes, beats, cutoff, sweep, release=.12, voices=7, cents=17):
    n = int(beats*BEAT)+int(release*SR)
    x = sum(saws(hz(note), n, voices, cents, .95) for note in notes)
    x = filt(x, np.minimum(cutoff+sweep*np.exp(-5*clock(n)), 16000), .8, poles=2)
    return x*fades(n, .004, release)[:, None]/len(notes)**.5


def gated(x):
    """Chop a sustained sound into sixteenths with soft corners."""
    t = np.arange(len(x))/BEAT*4
    step = t.astype(int)
    age = (t-step)/8
    return x*(GATE[step%16]*np.minimum(1, age/.004)*np.clip((.098-age)/.022, 0, 1))[:, None]


# Mixer

class Buffers(dict):
    def __init__(self, size):
        self.size = size

    def __missing__(self, key):
        self[key] = np.zeros((self.size, 2), 'f4')
        return self[key]


class Track:
    """A circular eight-bar loop, the song, or one slice of the song.

    window keeps one range of bars. extras keeps only the fills between them.
    """

    def __init__(self, bars, loop=False, window=None, extras=False):
        self.loop, self.window, self.extras = loop, window, extras
        self.total = bars*4*BEAT+(0 if loop else 5*SR)
        self.start, self.size, self.inside, self.kicks = 0, self.total, False, []
        if window:
            self.start = max(0, window[0]*4*BEAT-BEAT)
            self.size = min(self.total-self.start, (window[1]-window[0])*4*BEAT+BEAT+6*SR)
        self.dry, self.wet, self.echo = (Buffers(self.size) for _ in range(3))

    def skip(self):
        return (self.window and not self.inside) or (self.extras and self.inside)

    def bar(self, number, chord, parts):
        if self.extras or (self.window and not self.window[0] <= number < self.window[1]):
            return
        self.inside = True
        compose(self, number, chord, parts)
        self.inside = False

    def kick(self, beat, gain):
        if not self.skip():
            self.kicks.append((beat, gain))

    def put(self, stem, beat, x, gain=1., pan=0., room=0., echo=0.):
        if self.skip():
            return
        x = np.repeat(x[:, None], 2, 1)*2**-.5 if x.ndim == 1 else x
        x = x*np.sqrt([1-pan, 1+pan])
        start = int(round(beat*BEAT))-self.start
        for buffers, level in ((self.dry, gain), (self.wet, gain*room), (self.echo, gain*echo)):
            if not level:
                continue
            if self.loop:
                for k in range(0, len(x), self.total):
                    piece = x[k:k+self.total]
                    buffers[stem][(start+k+np.arange(len(piece)))%self.total] += piece*level
            else:
                end = min(self.size, start+len(x))
                buffers[stem][start:end] += x[:max(0, end-start)]*level

    def absorb(self, piece):
        for name in ('dry', 'wet', 'echo'):
            for stem, x in getattr(piece, name).items():
                getattr(self, name)[stem][piece.start:piece.start+piece.size] += x
        self.kicks += piece.kicks

    def shift(self, x, samples):
        if self.loop:
            return np.roll(x, samples, 0)
        return np.concatenate([np.zeros((samples, 2)), x[:-samples]])

    def mix(self):
        """Add echoes and reverb, then duck everything around the kick."""
        duck, t = np.zeros(self.total), clock(int(.42*SR))
        dip = np.minimum(1, t/.004)*np.exp(-np.maximum(0, t-.05)*13)
        for beat, gain in self.kicks:
            hit = stereo_kick(beat)*gain
            index = int(round(beat*BEAT))+np.arange(len(hit))
            self.dry['pulse'][index%self.total] += hit
            index = (int(beat*BEAT)+np.arange(len(dip)))%self.total
            duck[index] = np.maximum(duck[index], dip*min(1, gain))
        out = {'pulse': self.dry['pulse'].astype(float)}
        for stem in STEMS[1:]:
            x, wet = self.dry[stem].astype(float), self.wet[stem].astype(float)
            if stem in self.echo:
                tap = filt(self.echo[stem], 260, mode='hp')
                for i in range(5):
                    tap = self.shift(filt(tap, 5200*.8**i), int(.75*BEAT))
                    pan = .75*(-1)**i
                    repeat = (tap.mean(1, keepdims=True)*.6+tap*.4)*np.sqrt([1-pan, 1+pan])*.55**(i*.75+.4)
                    x += repeat
                    wet += .3*repeat
            # Run a loop twice so the first pass fills the tail across the seam.
            source = np.ascontiguousarray(np.concatenate([wet, wet]) if self.loop else wet)
            left, right = np.zeros(len(source)), np.zeros(len(source))
            dsp().verb(source[:, 0].copy(), source[:, 1].copy(), len(source), *SPACE[stem], left, right)
            x += np.stack([left, right], 1)[-self.total:]
            out[stem] = x*(1-PUMP.get(stem, 0)*duck)[:, None]*GAINS[stem]
        return out


def stereo_kick(beat):
    root = ROOTS[int(beat//4)%8] if beat < 4*(SONG_BARS-4) else 33
    return np.repeat(kick(root)[:, None], 2, 1)*2**-.5


# Arrangement

def canon(chord, delay):
    """Notes starting in this bar for a voice that entered `delay` bars late."""
    first = 4*((chord-delay)%8)
    return [(at-first, note, beats) for at, note, beats in THEME if first <= at < first+4]


def compose(s, bar, i, v):
    """One bar. v maps each active part to its strength."""
    b, root, c, even = 4*bar, ROOTS[i], CHORDS[i], i%2 == 0
    if 'solo' in v:
        many = v['solo'] > 1
        for at, note, beats in canon(i, 0):
            x = sing(SOPRANO, note, beats, 'oa' if beats > 1 else 'a', 8 if many else 1, .05,
                     18 if many else 22, .5 if many else .05, attack=.07)
            s.put('lead', b+at, x, 1.15 if many else .8, 0, 1.6, .22)
    if 'alto' in v:
        for at, note, beats in canon(i, 1):
            s.put('part', b+at, sing(ALTO, note, beats, 'oa', 6, .04, 15, .3, -.55), .85*v['alto'], 0, 1.4)
    if 'tenor' in v:
        for at, note, beats in canon(i, 2):
            s.put('part', b+at, sing(TENOR, note-12, beats, 'oa', 6, .035, 14, .3, .55), .8*v['tenor'], 0, 1.3)
    if 'chorale' in v:
        for part, note, gain in zip((BASS, TENOR, ALTO, SOPRANO), CHORALE[i], (1., .75, .8, .95)):
            x = sing(part, note, 4, 'ooa' if even else 'aa', 9, .035, 15, .85, attack=.16, release=.5)
            s.put('part', b, x, gain*v['chorale'], 0, 1.8)
    accents = [0, 3, 6, 10, 12] if even else [0, 3, 6, 8, 11, 14]
    if 'chant' in v:
        for step in accents:
            gain = (1 if step in (0, 6) else .72)*v['chant']
            s.put('part', b+step/4, chant(BASS, (root+12, c[0]), .34), gain, -.2, .8)
            s.put('part', b+step/4, chant(TENOR, (c[1], c[2]), .3), .7*gain, .3, .8)
            s.put('part', b+step/4, chant(SOPRANO, (c[2]+12,), .28), .55*gain, 0, .9)
    if 'descant' in v:
        s.put('lead', b, sing(SOPRANO, DESCANT[i], 4, 'ua', 6, .06, 20, .9, attack=.35, release=.5), .5, 0, 2.2)
    if 'kick' in v:
        for k in range(4):
            s.kick(b+k, .5+.5*v['kick'])
    if 'top' in v:
        for k in range(4):
            s.put('drums', b+k+.5, hat(13), .62*v['top'], .08, .12)
            s.put('drums', b+k+.25, hat(70, 1.05), .26*v['top'], .4)
            s.put('drums', b+k+.75, hat(70, 1.05), .34*v['top'], -.4)
            if v['top'] > .9:
                s.put('drums', b+k, hat(38, .85), .24, -.2)
    if 'clap' in v:
        for off in (1, 3):
            s.put('drums', b+off, clap(), .62, 0, .7)
            s.put('drums', b+off, snare(1.08), .7, 0, .35)
        for j, (off, gain) in enumerate([(1.75, .2), (3.75, .26)] if even else [(.75, .16), (2.75, .24)]):
            s.put('drums', b+off, snap(j), 3*gain, .3 if j else -.3, .22)
        if not even:
            # Two chopped notes step up into the next bar.
            for off, notes, gain, pan in [(3.5, (c[1]+12, c[2]+12), 1.1, -.25), (3.75, (c[2]+12, c[0]+24), 1.5, .25)]:
                for part, note in zip((ALTO, SOPRANO), notes):
                    x = sing(part, note, .2, 'a', 8, .05, 0, .9, attack=.006, release=.05)
                    s.put('part', b+off, drive(x, 2.6)*.5, gain, pan, .55)
    if 'roll' in v:
        # Rolling sixteenths between the kicks. Distort the mids and leave the sub clean.
        amount, n = v['roll'], int(.24*BEAT)
        t = clock(n)
        for k in range(4):
            for j, gain in ((1, .72), (2, 1.12), (3, .8)):
                octave = 12 if j == 3 and (k+i)%2 else 0
                freq = hz(root+octave)
                move = .5-.5*np.cos(TAU*(4*i+k+j/4)/16)
                raw = saws(freq, n, 3, 10, .5)
                x = ladder(raw, 140+amount*(700+900*move)*np.exp(-15*t), .5, 3.8)
                teeth = filt(filt(np.tanh(8*raw), 260, mode='hp'), 700+1500*move*amount, 1.6)
                x += .72*amount*teeth*np.exp(-12*t)[:, None]
                if not octave:
                    x += (np.sin(TAU*freq*t)*.55)[:, None]
                s.put('bass', b+k+j/4, x*fades(n, .002, .022)[:, None], gain)
    if 'gated' in v:
        # The choir holds the chord. The gate plays the rhythm.
        for part, note, gain in ((ALTO, c[0]+12, .85), (ALTO, c[1]+12, .85), (SOPRANO, c[2]+12, .9), (SOPRANO, c[0]+24, .45)):
            x = sing(part, note, 4, 'aa' if even else 'aea', 8, .05, 8, .95, attack=.02, release=.05)
            s.put('part', b, gated(drive(x, 3)*.5), gain*v['gated'], 0, .75, .1)
        x = stack([n+12 for n in c], 4, 700+2800*v['gated'], 0, .04, 5, 15)
        s.put('part', b, gated(x), .44*v['gated'], 0, .5)
    if 'punch' in v:
        # A clipped power chord under each chant accent.
        n = int(.42*BEAT)
        t = clock(n)
        for step in accents:
            x = sum(saws(hz(root+k)*2**(.4*np.exp(-55*t)), n, 3, 14, .8) for k in (12, 19, 24))
            x = filt(filt(np.tanh(4.6*x), 210, mode='hp'), 900+3400*np.exp(-14*t), 1.1)
            s.put('part', b+step/4, x*(np.exp(-7*t)*fades(n, .002, .03))[:, None], .52*v['punch'], 0, .35)
    if 'acid' in v:
        # Highpass the resonance so the six chamber pitches stay clear.
        amount = v['acid']
        line = ([(0,0,1),(2,12,0),(3,0,1),(5,7,0),(6,12,1),(8,0,0),(9,3,0),(11,12,1),(12,0,0),(14,10,1),(15,12,0)] if even
                else [(1,0,1),(3,12,0),(4,7,1),(6,0,0),(7,12,1),(9,10,0),(10,0,1),(12,7,0),(13,12,1),(15,3,0)])
        for step, shift, accent in line:
            if root != 33 and shift in (3, 10):
                shift = 7  # Stay inside the major chords.
            n = int((.34 if accent else .22)*BEAT)
            t = clock(n)
            x = saws(hz(root+24+shift)*2**(-.25*np.exp(-70*t)), n, 1, 0, 0)
            x = ladder(x, 420+amount*(2300 if accent else 1100)*np.exp(-t*(9 if accent else 17)), .86, 4)
            x = filt(np.tanh(3.5*x), 480, mode='hp', poles=2)*fades(n, .002, .02)[:, None]
            s.put('lead', b+step/4, x, .72*(1 if accent else .7)*min(1, .3+amount), .3*(-1)**step, .35, .12)
    if 'saw' in v:
        for at, note, beats in canon(i, 0):
            x = stack((note, note+12) if v['saw'] > 1 else (note,), beats*.92, 2200, 6500, .14, 7, 21)
            s.put('lead', b+at, drive(x, 2.4), .76, 0, .9, .25)


BEATS = dict(kick=1, top=1, clap=1)
FULL = dict(BEATS, roll=1.4, solo=2, alto=1, tenor=1, gated=1, chant=1, punch=1, saw=2, acid=1, descant=1)


def snare_roll(s, start, beats, gain):
    """Eighths, sixteenths, then thirty-seconds."""
    at = 0.
    while at < beats-1e-6:
        u = at/beats
        s.put('drums', start+at, snare(round(.95+.4*u, 1), .9), gain*(.2+.8*u**1.4), .3*np.sin(9*at), .35)
        at += .5 if u < .5 else .25 if u < .82 else .125


def arrange(s):
    plan = [(range(0, 8), dict(solo=1)),
            (range(8, 16), dict(kick=.8, top=.7, solo=1, alto=.8, roll=.35, acid=.15)),
            (range(16, 24), dict(BEATS, roll=.7, solo=1, alto=.9, gated=.6)),
            (range(24, 32), dict(BEATS, roll=.9, solo=2, alto=1, tenor=1, chant=.85, punch=.8, acid=.55)),
            (range(32, 40), dict()),
            (range(40, 48), dict(BEATS, roll=1.1, solo=2, alto=.9, tenor=.9, gated=1, chant=.9, punch=1, saw=1, acid=.6)),
            (range(48, 56), FULL)]
    for bars, parts in plan:
        for bar in bars:
            v = dict(parts)
            if bar < 8:
                v.update(acid=.03+.02*bar, kick=.3+.06*bar)
            elif bar == 39:
                v = dict(chorale=.7)
            elif 32 <= bar:
                if bar < 40:
                    v['chorale'] = .5+.6*(bar-32)/7
                if 35 <= bar < 40:
                    v.update(gated=.25+.17*(bar-35), acid=.1+.2*(bar-35))
                if 36 <= bar < 39:
                    v['kick'] = .7
            if bar in (15, 31):
                v['roll'] *= .6
            if bar == 47:
                v.pop('clap')
            s.bar(bar, bar%8, v)
    for bar in (8, 16, 24, 40, 48):
        s.put('drums', 4*bar, crash(), .55, 0, .5)
    for bar in (16, 32, 40):
        s.put('drums', 4*bar, boom(), .75)
    s.put('drums', 4*13, riser(12, 250, 8000), .5, 0, .4)
    s.put('drums', 4*36, riser(15.5, 200, 11000), .8, 0, .4)
    for bar, beats, gain in [(14, 8, .4), (30, 8, .45), (36, 14.5, .55), (47, 4, .55), (54, 8, .5)]:
        snare_roll(s, 4*bar, beats, gain)
    # The six chambers climb alone, then leave a hole before the drop.
    for at, note in zip((0, .5, 1, 1.5, 2, 2.75), (69, 76, 79, 81, 84, 88)):
        s.put('lead', 4*39+at, sing(SOPRANO, note, .75, 'a', 8, .05, 12, .8, attack=.02, release=.12), .85, 0, 1.2, .1)
        s.put('lead', 4*39+at, stack((note,), .7, 2000+500*at, 6000, .08), .3, 0, .8)
    # Resolve from A minor to A major.
    end = 4*(SONG_BARS-4)
    s.kick(end, 1)
    s.put('drums', end, crash(3.4), .6, 0, .6)
    for part, note, gain in [(BASS,45,1.), (BASS,52,.7), (TENOR,57,.8), (TENOR,61,.8), (ALTO,64,.8), (ALTO,69,.8),
                             (SOPRANO,73,.8), (SOPRANO,76,.9), (SOPRANO,81,.8)]:
        s.put('part', end, sing(part, note, 9, 'oaa', 8, .035, 16, .85, attack=.05, release=2.4), gain, 0, 2)
    x = stack((69, 73, 76, 81), 8, 5200, 0, .1, 7, 16)
    s.put('part', end, gated(x)*np.linspace(1, 0, len(x))[:, None]**1.4, .4, 0, 1.2, .2)


# Output

def lift(x):
    return x+(db(2)-1)*filt(x, 3800, .6, 'hp')


def save(path, x, rate, *codec):
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-f', 'f32le', '-ar', str(rate), '-ac', '2', '-i', '-',
                    *codec, str(path)], input=x.astype('<f4').tobytes(), check=True)


def resample_loop(x):
    """The loop is periodic, so trimming its spectrum resamples it without a seam."""
    n = len(x)*GAME_RATE//SR
    return np.fft.irfft(np.fft.rfft(x, axis=0)[:n//2+1], n, axis=0)*n/len(x)


def loop_layers():
    """Save differences on one saturated bus. The faders rebuild every density."""
    s = Track(8, loop=True)
    for i in range(8):
        s.bar(i, i, FULL)
    parts = {stem: lift(x) for stem, x in s.mix().items()}
    scale = .16/rms(sum(parts.values()))
    total = previous = 0
    layers = {}
    for stem in STEMS:
        total = total+parts[stem]*scale
        sound = np.tanh(.9*total)/.9
        layers[stem] = sound-previous
        previous = sound
    return layers


def bake_loop():
    layers = {stem: resample_loop(x*TRIM) for stem, x in loop_layers().items()}
    for stem, x in layers.items():
        save(f'audio/score/riot_{KEYS[stem]}.ogg', x, GAME_RATE, '-c:a', 'libvorbis', '-q:a', '5')
    return f'Loop peak in game {abs(sum(layers.values())).max()*.56:.3f}'


def song_piece(task):
    window, extras = task
    counter[0] = 1000*(window[0] if window else 99)
    s = Track(SONG_BARS, window=window, extras=extras)
    arrange(s)
    return s


def bake_song():
    s = Track(SONG_BARS)
    edges = [0, 16, 27, 35, 43, 49, 55, SONG_BARS]
    with ProcessPoolExecutor(min(7, os.cpu_count() or 1)) as pool:
        for piece in pool.map(song_piece, [(w, False) for w in zip(edges, edges[1:])]+[(None, True)]):
            s.absorb(piece)
    x = sum(s.mix().values())[:round(119.8*SR)]
    x = lift(filt(x*np.clip((len(x)-1-np.arange(len(x)))/SR/2.5, 0, 1)[:, None], 28, mode='hp'))
    left, right = (x/rms(x)*.14).T.copy()
    dsp().glue(left, right, len(left), -20., 1.9, .025, .18)
    x = np.stack([left, right], 1)*1.27
    left, right = (.8*x+.2*np.tanh(1.6*x)/1.3).T.copy()
    dsp().limit(left, right, len(left), db(-1.8))
    x = np.stack([left, right], 1)
    save('build/Riot.mp3', x, SR, '-c:a', 'libmp3lame', '-b:a', '192k')
    return f'Song {len(x)/SR:.1f}s, RMS {rms(x):.3f}, peak {abs(x).max():.3f}'


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('--song', action='store_true', help='also render build/Riot.mp3')
    args = parser.parse_args()
    dsp()
    with ProcessPoolExecutor(1) as pool:
        loop = pool.submit(bake_loop)
        if args.song:
            Path('build').mkdir(exist_ok=True)
            print(bake_song())
        print(loop.result())
