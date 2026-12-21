"""Bake the menu, boss cues and variations on the eight-bar synth loop with NumPy and FFmpeg."""
import argparse
from pathlib import Path
import subprocess
import wave

import numpy as np

RATE = 32000
DUBSTEP_DB = 3.  # Match the track gain in src/score.gd for listening copies.
SYNTH_BASS_DB = 5.
BAR = RATE * 2
LENGTH = BAR * 8
TAU = 2 * np.pi
rng = np.random.default_rng(610)
# The beat samples sustain A for four bars, then C and G for two bars each.
roots = [33, 33, 33, 33, 36, 36, 31, 31]
chords = [(57, 60, 64, 71), (57, 60, 64, 67), (55, 60, 64, 67), (55, 59, 62, 69)]
stems = np.zeros((4, LENGTH, 2))


def put(layer, beat, signal, gain, pan=0):
    """Time in quarter notes. Wrap releases and delay tails across the loop seam."""
    start = round(beat * RATE / 2) % LENGTH
    pan = np.sqrt([1 - pan, 1 + pan])
    sound = signal[:, None] * gain * pan
    count = min(len(sound), LENGTH - start)
    stems[layer, start:start + count] += sound[:count]
    stems[layer, :len(sound) - count] += sound[count:]


def envelope(t, attack, release):
    return np.minimum(1, t / attack) * np.minimum(1, (t[-1] - t) / release)


def tone(layer, beat, voice, note, duration, gain, pan=0, echo=False):
    t = np.arange(round(RATE * duration)) / RATE
    freq = 440 * 2 ** ((note - 69) / 12)
    p = TAU * freq * t
    env = envelope(t, .004, min(.034, duration / 4))
    if voice == 'pluck':
        sound = np.sin(p + 1.3 * np.sin(2 * p) * np.exp(-t * 21)) * np.exp(-t * 9)
    elif voice == 'keys':
        bell = 1.1 * np.sin(3*p) * np.exp(-t*9)
        sound = (np.sin(p + bell) + .48*np.sin(1.003*p + bell)) * np.exp(-t*2.7)
        env = envelope(t, .013, min(.19, duration / 3))
    elif voice == 'strings':
        env = envelope(t, min(.12, duration / 4), min(.19, duration / 3))
        sound = sum(np.sin(p * i * detune + i * .18 * np.sin(t * 32 + detune * 420))
                    / i ** 1.18 for detune in (.996, 1, 1.004) for i in range(1, 13)) / 2
    else:
        raise ValueError(voice)
    put(layer, beat, sound * env, gain, pan)
    if echo:
        for i in range(1, 4):
            put(layer, beat + i * .75, sound * env, gain * .38 ** i, (-1) ** i * .64)


def drum(layer, beat, kind, gain, noise_rng=None):
    duration = {'hat': .07, 'open': .21, 'crash': 1.1,
                'snare': .24, 'clap': .23, 'tom': .59, 'kick': .16}[kind]
    t = np.arange(round(RATE * duration)) / RATE
    noise = (rng if noise_rng is None else noise_rng).normal(size=len(t))
    high = np.diff(noise, prepend=0) * .55
    if kind in ('tom', 'kick'):
        sound = np.sin(TAU * (65 if kind == 'tom' else 53) * t - 11 * np.exp(-51 * t))
        sound += noise * .28 * np.exp(-t * 145)
    elif kind in ('snare', 'clap'):
        sound = .61 * noise + np.sin(TAU * 183 * t - 2 * np.exp(-60 * t)) * np.exp(-t * 15)
        if kind == 'clap':
            sound = noise * (.36 + np.exp(-np.mod(t, .012) * 260) * (t < .04))
    else:
        sound = high + .18 * np.sin(TAU * t * 5127 + 2 * np.sin(TAU * t * 3191))
    put(layer, beat, sound * np.exp(-4 * t / duration) * envelope(t, .0006, .012), gain,
        .31 if kind in ('hat', 'open') else 0)


def band(signal, low, high):
    """Rounded bandpass for the distortion returns and percussion."""
    f = np.fft.rfftfreq(len(signal), 1 / RATE)
    shape = (1 - np.exp(-(f / low)**4)) / (1 + (f / high)**6)
    return np.fft.irfft(np.fft.rfft(signal) * shape, n=len(signal))


def trance_kick():
    # Short crack, then a saturated body that settles just below the bass.
    t = np.arange(round(.193 * RATE)) / RATE
    p = TAU * (51*t - 2.26*np.exp(-t*47) - .64*np.exp(-t*385))
    skin = np.sin(p) + .28*np.sin(2*p+.3)*np.exp(-t*24)
    bite = band(np.tanh(5.2*skin), 190, 2900)
    click = np.random.default_rng(12).normal(size=len(t))
    crack = band(click, 1200, 6800)*np.exp(-t*290)
    hit = np.tanh(1.8*skin + .79*bite + 1.35*crack)
    return .106 * hit * np.exp(-t*5.7) * envelope(t, .00045, .043)


def reverse_bass(beat, root, drive):
    # Pull into the offbeat, hit it hard, then duck out before the next kick.
    t = np.arange(round(.354*RATE)) / RATE
    x = t - .125
    p = TAU*440*2**((root-69)/12)*x
    raw = np.sin(p) + .41*np.sin(2*p-.6) + .19*np.sin(3*p+.4)
    mid = band(np.tanh(drive*raw), 133, 1060)
    grit = .28 + .72*np.exp(-abs(x)*15)
    body = np.tanh(.96*raw + 1.06*mid*grit)
    shape = np.where(x<0, np.exp(25*x), np.exp(-4.6*x))
    put(0, beat+.25, body*shape*envelope(t, .025, .039), 1)


def iron_drums(beat, index):
    # Dry offbeat hats, with much shorter ghosts on either side.
    noise = rng.normal(size=round(.21*RATE))
    t = np.arange(len(noise))/RATE
    hat = band(noise, 5100, 10300) + .26*band(noise, 3200, 6100)
    hat *= envelope(t, .001, .014)
    put(1, beat+.5, hat*np.exp(-t*(17 if index%4==3 else 26)), .52, .19)
    put(1, beat+.25, hat*np.exp(-t*96), .18, -.48)
    put(1, beat+.75, hat[::-1]*np.exp(-t*72), .23, .44)
    if index%2:
        # A short, hollow metal impact shares the backbeat with the kick.
        t = np.arange(round(.23*RATE))/RATE
        grit = band(rng.normal(size=len(t)), 520, 4600)
        shell = sum(np.sin(TAU*f*t) for f in (192, 313, 487, 823))
        hit = np.tanh(grit*1.15 + .24*shell*np.exp(-31*t))
        put(1, beat, hit*np.exp(-24*t)*envelope(t, .001, .022), .82, -.12)
        put(1, beat+(.75 if index%8==7 else .25), hit*np.exp(-50*t)*envelope(t, .001, .01), .17, -.46)


def acid_gate(beat, root, cutoff, length, pan):
    # Follow the dry bass one octave up. The resonant filter creates the moving accent.
    t = np.arange(round(length*RATE)) / RATE
    p = TAU*440*2**((root+12-69)/12)*t
    peak = 1.35 + cutoff*np.exp(-t*2.8/length)
    raw = np.zeros_like(t)
    for i in range(1, 30):
        resonance = 1 + 6*np.exp(-((i-peak)/(.64+.08*peak))**2)
        raw += np.sin(i*p)*resonance / (i*(1+(i/peak)**4))
    gate = envelope(t, .004, .028) * np.exp(-t*.77/length)
    sound = band(np.tanh(raw*1.45), 174, 2180)*gate
    put(2, beat, sound, 1, pan)
    # Sparse, filtered dotted-eighth reflections leave room for the player's shots.
    tail = band(sound, 320, 1310)
    for i in range(1, 4):
        put(2, beat+i*.75, tail, .43**i, (-1)**i*.7)


def stereo_space(sends):
    # Dark stereo reflections behind the dry parts. Circular convolution
    # carries each tail across the loop point without smearing the kick or sub.
    room = np.random.default_rng(82)
    t = np.arange(RATE) / RATE
    for channel in range(2):
        ir = band(room.normal(size=RATE), 245, 1900)
        ir *= np.exp(-5*t) * envelope(t, .021, .12)
        ir = np.roll(ir, round(.029*RATE))
        response = np.fft.rfft(ir / np.linalg.norm(ir), LENGTH)
        for layer, send in sends:
            source = stems[layer, :, channel]
            source += send * np.fft.irfft(np.fft.rfft(source) * response)


def trance(b, root, chord, bar):
    # A soft reverse swell hits Prism's offbeats. Keep the original downbeat clear.
    for i in range(4):
        reverse_bass(b+i, root, 2.3 + .6*np.sin(TAU*(b+i)/16))
        iron_drums(b+i, b+i)
    for step in ([2, 7, 14] if bar%2 == 0 else [2, 6, 11]):
        sweep = .5 - .5*np.cos(TAU*(bar*16+step)/128)
        acid_gate(b+step/4, root, 2.5 + 4.8*sweep, .13 if step%2 else .19, -.16 if step%2 else .16)
    # Filter the tail of the old kick into a short stereo intake.
    breath = band(sample('trance_kick')[::-1], 140, 1150)
    for i in (1, 3):
        put(3, b+i+.5-2*len(breath)/RATE, breath, 1, .48*(i-2))


def xp_bank():
    """A short, damped tap. Keep the pitch cue without sweeping within a note."""
    # 16 steps per semitone gives every pickup a distinct pitch even at 177 XP.
    pitches = 2**(np.arange(193)/192)
    t = np.arange(round(.1*RATE))/RATE
    phase = TAU*220*pitches[:, None]*t
    fade = envelope(t, .003, .024)
    # A felt strike over a muted wooden body. The noise dies before the tone.
    noise = band(np.random.default_rng(36).normal(size=len(t)), 720, 2300)
    body = np.sin(phase)*np.exp(-43*t)
    strike = (.42*np.sin(2.63*phase) + .55*noise)*np.exp(-130*t)
    taps = (body + strike)*fade
    taps *= .013/np.sqrt(np.mean(taps**2, axis=1, keepdims=True))
    # Keep the Antenna and Sustain accents behind the tap. Store one mono
    # PCM16 triplet per pitch in the order read by timbre.gd.
    antenna = .012*np.sin(3*phase)*np.exp(-55*t)*fade
    sustain = .008*np.sin(1.5*phase)*np.exp(-21*t)*fade
    return np.concatenate([taps, antenna, sustain], axis=1).ravel()


# Beats within a bar, from VOLLEY_TICKS in simulation.gd (60 ticks per beat).
BLUE_HITS = (0, 5/3, 3)
SHREDDER_HITS = (0, 1.5, 2, 3)
DUB_CHORDS = [(52, 55, 60, 71), (52, 55, 60, 71), (48, 55, 59, 64), (50, 55, 57, 59)]


def times(seconds):
    return np.arange(round(seconds*RATE))/RATE


def phase(t, note):
    return TAU*t*440*2**((note-69)/12)


class Groove:
    """Kit for Tracks 3 and 4 and the Synth pad. Each render has its own noise sequence."""

    def __init__(self):
        self.noise = np.random.default_rng(773)
        self.kick = sample('kick')
        t = times(.28)
        body = np.sin(TAU*(49*t - 2.35*np.exp(-44*t) - .56*np.exp(-382*t)))
        crack = band(self.noise.normal(size=len(t)), 1200, 8000)*np.exp(-89*t)
        self.thump = np.tanh(1.9*body + .31*crack)*np.exp(-9*t)*envelope(t, .00055, .04)

    def kick_at(self, beat, gain):
        put(0, beat, self.kick, 5.8*gain)
        put(0, beat+.012, self.thump, .62*gain)  # Match the sample's 6 ms lead-in.

    def backing(self, accents, gain, room):
        # Save the four scoring kicks before adding the break and backbeat.
        for beat in range(32):
            self.kick_at(beat, accents[beat%4])
        pulse = stems[0].copy()
        for step, dry in synth_samples(2):
            if step%4 == 0:
                dry[:len(self.kick)] -= self.kick
            level = .52 if step%16 in (4, 12) else 1
            # Some shared samples contain both a hat and a bass note.
            # Keep only unpitched hits in the drum intro. Process the
            # pitched samples through the same room before adding the bass.
            pitched = step%16 in (0, 2, 5, 6, 8, 10, 13, 15)
            put(int(pitched), step/4, .11*np.tanh(dry/.11), gain*level)
        stereo_space([(1, room)])
        notes = stems[1].copy()
        stems[1].fill(0)
        return pulse, notes

    def snare(self, beat, gain, pitch, pan=0):
        t = times(.26)
        noise = self.noise.normal(size=len(t))
        dust = band(noise, 610, 7900*pitch)
        crack = band(noise, 850, 2750*pitch)
        body = np.sin(TAU*(172*t*pitch - .76*np.exp(-70*t))) + .38*np.sin(TAU*333*t*pitch)
        head = np.tanh((1.54*body + .82*crack)*np.exp(-33*t))
        head += .74*dust*np.exp(-22*t) + .6*crack*np.exp(-17*t)
        put(0, beat, head*envelope(t, .0005, .04), gain, pan)

    def hat(self, beat, gain, pan, decay, low=4700):
        t = times(.17)
        n = band(self.noise.normal(size=len(t)), low, 10500)
        put(0, beat, n*envelope(t, .0005, .008)*np.exp(-decay*t), gain, pan)

    def slam(self, beat, gain, pitch):
        t = times(.46)
        modes = [(109, 1, 10), (185, .81, 14), (294, .7, 19), (511, .56, 23),
                 (973, .26, 22), (1338, .25, 24), (3300, .17, 35)]
        shell = sum(g*np.sin(TAU*f*t*pitch)*np.exp(-d*t) for f, g, d in modes)
        hit = band(self.noise.normal(size=len(t)), 390, 6900)*np.exp(-t*29)
        chop = np.tanh(1.2*shell + 2*hit)*np.exp(-4*t)*envelope(t, .0007, .02)
        put(2, beat, chop, gain)

    def sweep(self, beat, seconds, gain):
        t = times(seconds)
        x = band(self.noise.normal(size=len(t)), 190, 3700)
        put(2, beat-2*seconds, x*(t/seconds)**2*envelope(t, .008, .009), gain)

    def pad(self, beat, notes, duration, gain, cutoff, attack):
        t = times(duration)
        for side in (-1, 1):
            x = np.zeros_like(t)
            for note in notes:
                p = phase(t, note)*(1+side*.003) + self.noise.random()*TAU + .15*np.sin(9*t)
                x += sum(np.sin(p*h)/h for h in range(1, 11))
            x = band(np.tanh(.61*x), 102, cutoff)
            put(3, beat, x*envelope(t, attack, .4), gain, .92*side)


def reese(beat, note, duration, gain, drive):
    # Keep the sub centred. Only detune the two band-limited distortion returns.
    t = times(duration)
    p = phase(t, note)
    sub = np.sin(p + .22*np.sin(p)*np.exp(-8*t))
    swell = .38 + .62*np.sin(np.pi*t/duration)**1.7
    for side in (-1, 1):
        ph = p*(1+side*.009)
        ramp = sum(np.sin(ph*i+.16*i)/i for i in range(1, 23))
        edge = band(np.tanh(2.6*(ramp+sub*.55) + np.sin(p*3)), 130, 2800)
        growl = band(np.tanh(ramp*4 + np.sin(p*4) + .3*edge), 290, 1750)
        y = .78*sub + .56*edge + drive*growl*swell
        put(1, beat, y*envelope(t, .012, min(duration*.3, .067)), gain*.54, .72*side)


def dark_breakbeat(kit, bar, root, boss):
    b = 4*bar
    for step in ([7, 10, 14] if bar%2 else [6, 11]):
        kit.kick_at(b+step/4, .86 if step != 14 else .71)
    for off in (1, 3):
        kit.snare(b+off, .68, .96)
        kit.snare(b+off+.027, .22, 1.15, .23)
    for step in ([2, 5, 9, 15] if bar%2 else [3, 7, 10, 13]):
        kit.snare(b+step/4, .15 if step < 12 else .22, 1.12, -.23)
    for k in (2, 3, 6, 7, 9, 10, 11, 13, 14, 15):
        kit.hat(b+k/4, [0, .28, .64, .27][k%4], .34 if k%2 else -.26, 34 if k in (6, 14) else 93)
    if bar == 3:
        for step in (13, 14, 15, 15.5):
            kit.snare(b+step/4, .3, .88)
        kit.sweep(b+4, .55, .45)

    if boss:
        for off, duration in zip(BLUE_HITS, (.67, .44, .34)):
            kit.slam(b+off, .73, .91)
            reese(b+off, root, duration, .99, 1.2)
        if bar%2:
            reese(b+3.75, root, .12, .75, 1.1)
    else:
        line = ([(0, .34, 1), (.75, .19, .77), (1.75, .62, .88), (3.5, .19, .8)] if bar%2
                else [(0, .69, 1), (1.5, .21, .74), (2.75, .43, .89)])
        for off, duration, gain in line:
            reese(b+off, root, duration, gain, .55 if bar < 2 else .95)
        kit.slam(b+(2.5 if bar%2 else 1.5), .35, .91)
    kit.pad(b, [52, 55, 59] if bar < 6 else [50, 55, 57], 2.13, .31, 890, .54)
    if bar%2 == 0:
        kit.sweep(b+.01, .32, .3)


def chord_hit(beat, notes, gain, pan, boss=False):
    t = times(.345 if boss else .44)
    cutoff = .55 + .45*np.cos(TAU*beat/11)
    delay = 2/3 if boss else .75
    for side in (-1, 1):
        x = np.zeros_like(t)
        for j, note in enumerate(notes):
            p = phase(t, note)*(1+side*.004) + j*1.67 + .12*np.sin(27*t)
            x += sum(np.sin(p*h)/h**1.28 for h in range(1, 18))
        sat = np.tanh(x*.87)
        edge = band(sat, 480, 2600 if boss else 1980)
        body = band(sat, 118, 590) + edge*np.exp(-t*15)*(.8+cutoff)
        tap = body*envelope(t, .006, .052)*np.exp(-t*7.8)
        position = pan+side*.52
        put(2, beat, tap, gain*.69, position)
        # Alternate sides and narrow the frequency range on each repeat.
        for j in range(1, 5):
            tap = band(tap, 170+38*j, 2300*.74**j)
            put(2, beat+delay*j, tap, gain*.69*.65**j, (-1)**(j+int(position>0))*.73)


def dub_techno(kit, bar, root, boss):
    b = 4*bar
    for i in range(4):
        beat = b+i
        if i in (1, 3):
            drum(0, beat, 'clap', .31, kit.noise)
            kit.snare(beat, .22, .93)
        kit.hat(beat+.5, .52, .29, 26)
        kit.hat(beat+.75, .24, -.35, 109, 2900)
        kit.hat(beat+.25, .14, -.35, 100)
        if i in (1, 3):
            kit.hat(beat, .28, -.21, 36, 3600)
        # Short plucked bass following each kick.
        t = times(.34)
        p = phase(t, root) - .36*np.exp(-50*t)
        x = np.sin(p) + .35*np.sin(2*p+.48) + .18*np.sin(3*p+.12) + .13*np.sin(4*p-.62)*np.exp(-17*t)
        x += .48*band(kit.noise.normal(size=len(t)), 590, 1250)*np.exp(-76*t)
        put(1, beat+.30, x*envelope(t, .003, .07)*np.exp(-1.35*t), [.95, .83, 1, .74][i])
    if bar%2:
        kit.sweep(b+4, .62, .26)
    notes = DUB_CHORDS[bar//2]
    if boss:
        for i, off in enumerate(SHREDDER_HITS):
            chord_hit(b+off, notes, [1.28, .97, .74, 1.04][i], -.16 if i%2 else .16, True)
            kit.slam(b+off, .24, .79)
    else:
        for off in ([1.5] if bar%2 else [.5, 2.75]):
            chord_hit(b+off, notes, 1 if off < 2 else .57, .18 if off > 1 else -.16)
    kit.pad(b, [root+12, root+19, notes[-1]], 2.28, .43, 820, .41)
    t = times(2.)
    hiss = band(kit.noise.normal(size=len(t)), 620, 4800)*envelope(t, .25, .1)
    put(3, b, hiss, .07, (-1)**bar*.49)


def rms(x):
    return np.sqrt(np.mean(x*x))


def groove_layers(compose, boss):
    stems.fill(0)
    kit = Groove()
    if compose == dark_breakbeat:
        accents, gain, room = [1, .42, .62, .43], 1.8, .07
        levels, duck = [.95, .45, .31], .74
        sends = [(0, room), (2, .40), (3, .46)]
    else:
        accents, gain, room = [.94]*4, 3.6, .06
        levels, duck = [.69, .80, .26], .67
        sends = [(0, room), (2, .64), (3, .20)]
    pulse, notes = kit.backing(accents, gain, room)
    for bar, root in enumerate(roots):
        compose(kit, bar, root, boss)
    stereo_space(sends)
    t = (np.arange(LENGTH)/RATE % .5)[:, None]
    stems[1] *= 1-duck*np.exp(-t*14)
    stems[3] *= 1-duck*.85*np.exp(-t*11)
    # Keep the full mix at its original balance while separating the intro.
    backing = rms(stems[0]+notes)
    pulse /= backing
    stems[0] /= backing
    for layer, level in zip(stems[1:], levels):
        layer *= level/rms(layer)
    stems[1] += notes/backing

    # Apply the same parallel saturation to each successive density. Save
    # the difference so the game's faders reconstruct each mastered mix.
    full = stems.sum(axis=0)
    scale = rms(full)
    drive = rms(np.tanh(full*.7/scale))
    mix = np.zeros_like(full)
    previous = np.zeros_like(full)
    layers = []
    for part in (pulse, stems[0]-pulse, stems[1], stems[2], stems[3]):
        mix += part/scale
        sound = .935*np.tanh(.16*(.78*mix + .22*np.tanh(mix*.7)/drive))
        layers.append(sound-previous)
        previous = sound
    return layers


def rage_layer(compose):
    stems.fill(0)
    kit = Groove()
    for bar in range(8):
        b = 4*bar
        if compose == dark_breakbeat:
            # Triplet snare chops answer the fans as the lanes switch axes.
            for off, gain in [(2/3, .62), (7/3, .84), (10/3, .55)]:
                kit.snare(b+off, gain, .84, (-1)**bar*.43)
                kit.hat(b+off+1/6, gain*.6, (-1)**bar*-.52, 49)
        else:
            # A rising return into the charge on each new downbeat.
            chord_hit(b+.75, DUB_CHORDS[bar//2], .84, (-1)**bar*.33, True)
            kit.sweep(b+4, .46, .35)
            kit.slam(b, .37, .78)
    stereo_space([(0, .23), (2, .52)])
    layer = stems.sum(axis=0)
    return layer*(.031/rms(layer))


def bake_groove(out, level, compose):
    # Match the game's normal layer gain and -3 dB boss gain. Keep the
    # listening copies louder than the backing used under combat sounds.
    gain, boss_gain, trim = .56, 10**(-3/20), 1/7.5
    name, boss = ('Dark-Breakbeat', 'blue_note') if level == 3 else ('Dub-Techno', 'shredder')
    layers = groove_layers(compose, False)
    # All five genre arrangements store bass in _0 and drums in _1.
    for key, layer in zip(['pulse', 1, 0, 2, 3], layers):
        encode(out / f'{level}_{key}.ogg', layer*trim/gain, 'libvorbis')
    regular = sum(layers)
    core = sum(groove_layers(compose, True))
    rage = rage_layer(compose)
    encode(out / f'{boss}.ogg', core*trim/boss_gain, 'libvorbis')
    encode(out / f'{boss}_rage.ogg', rage*trim/boss_gain, 'libvorbis')

    # One ordinary loop, then one boss loop with the low-health part
    # fading in over a beat at the start of the fifth bar.
    fade = np.clip((np.arange(LENGTH)-4*BAR)/(RATE/2), 0, 1)
    preview = np.concatenate((regular, core+rage*fade[:, None]))
    preview[-RATE//4:] *= np.linspace(1, 0, RATE//4)[:, None]
    encode(f'build/{name}.mp3', preview, 'libmp3lame')
    return regular*trim/boss_gain


# Sixteenth, length, MIDI pitch, bend into the note (semitones).
# Leave beat three open for the ring. The short pickup on 4-and answers it.
DUB_BASS = [
    [(0, 7, 33, 0), (10, 3, 33, 0), (14, 2, 31, 2)],
    [(0, 4, 33, -2), (6, 2, 36, 0), (9, 4, 33, 3), (14, 2, 28, 0)],
    [(0, 7, 33, 0), (11, 2, 36, 0), (14, 2, 31, 0)],
    [(0, 3, 33, 0), (5, 2, 33, 0), (10, 3, 28, 0), (14, 2, 31, -3)],
    [(0, 7, 36, -5), (10, 3, 31, 0), (14, 2, 33, 0)],
    [(0, 5, 36, 0), (6, 2, 35, 1), (9, 4, 33, 2), (14, 2, 31, 0)],
    [(0, 7, 31, 0), (10, 3, 26, 0), (14, 2, 31, -5)],
    [(0, 3, 31, 0), (5, 3, 35, 0), (14, 2, 28, 3)],
]


def dub_sub(b, step, length, note, bend):
    t = np.arange(length*RATE//8)/RATE
    hz = 440*2**((note-69 + bend*np.exp(-24*t))/12)
    p = TAU*np.cumsum(hz)/RATE
    # A steady fundamental beneath a single, slowly opening filter gesture.
    swell = np.sin(np.pi*t/t[-1])**2
    body = np.sin(p) + .31*np.sin(2*p+.4)
    edge = sum(np.sin(i*p)/(i*(1+(i/(2+4*swell))**4)) for i in range(3, 11))
    sub = np.tanh(1.18*body) + .48*edge
    # Let the scoring kick hit before the sub comes back up.
    since_kick = (step/8+t) % .5
    duck = 1 - .94*np.maximum(np.exp(-since_kick*13), np.exp((since_kick-.5)*120))
    put(0, b+step/4, sub*duck*envelope(t, .016, .056), 1)


def dub_echo(layer, beat, sound, gain, pan):
    put(layer, beat, sound, gain, pan)
    # Dotted eighths alternate sides and lose top end on each trip.
    for i in range(1, 6):
        sound = band(sound, 250, 2450*.8**i)
        put(layer, beat+i*.75, sound, gain*.52**i, (-1)**i*.72)


def dubstep(b, root, chord, bar):
    for note in DUB_BASS[bar]:
        dub_sub(b, *note)

    # Dry centre hit, late clap, shuffled hats and a syncopated low kick.
    drum(1, b+2, 'snare', .85)
    drum(1, b+2.028, 'clap', .58)
    for off, gain in [(.53, .26), (1.29 if bar%2 else 1.53, .17), (2.54, .32), (3.8, .14)]:
        drum(1, b+off, 'hat', gain)
    if bar != 7:
        put(1, b+(2.75 if bar%2 else 1.5), sample('kick'), 5)
    t = np.arange(RATE//8)/RATE
    rim = np.sin(TAU*485*t) + .58*np.sin(TAU*818*t) + .42*np.sin(TAU*1367*t)
    dub_echo(1, b+3.5, rim*np.exp(-47*t)*envelope(t, .001, .01), .36, -.27)

    # Short organ chops with a hollow fifth and a detuned upper manual.
    t = np.arange(RATE//3)/RATE
    organ = np.zeros_like(t)
    for note in chord[:3]:
        p = TAU*440*2**((note-69)/12)*t
        organ += np.sin(p) + .31*np.sin(2.006*p) + .17*np.sin(3*p)
    chop = np.tanh(.56*organ)*np.exp(-13*t)*envelope(t, .006, .06)
    if bar != 7:
        dub_echo(2, b+(.5 if bar%2 else 1.5), chop, 1, .21)
    if bar in (1, 5):
        dub_echo(2, b+2.5, chop, .57, -.32)

    # A bent reed phrase, with a lower answer over the chord change.
    phrases = {0: [(2.5, 76, .32), (3.5, 72, .18)], 1: [(.25, 71, .55)],
               4: [(2.5, 60, .32), (3.5, 55, .18)], 5: [(.25, 57, .63)],
               7: [(.5, 59, .23), (1.5, 55, .34)]}
    for off, note, duration in phrases.get(bar, []):
        t = np.arange(round(RATE*duration))/RATE
        p = TAU*440*2**((note-69)/12)*(t + .0016*np.exp(-34*t)) + .36*np.sin(32*t)
        reed = np.sin(p + (.21+.53*np.exp(-32*t))*np.sin(2*p)) + .2*np.sin(2*p)
        dub_echo(3, b+off, reed*envelope(t, .024, .11)*np.exp(-2*t), 1, -.14)


def orchestra(b, root, chord, bar):
    # Bowed octaves, then a wide sustained harmony around the dry synth.
    for step in (0, 6, 8, 14):
        tone(0, b+step/4, 'strings', root+12, .36, .74 if step%8==0 else .48, -.25)
        drum(1, b+step/4, 'tom', .65 if step%8==0 else .36)
    for i, n in enumerate(chord[:3]):
        tone(2, b, 'strings', n, 2.19, .24, -.65+i*.65)
    for off, i in zip((0, 1.5, 2, 3.5), (0, 2, 1, 2 if bar%2 else 3)):
        tone(3, b+off, 'pluck', chord[i]+12, .36, .41, -.23, True)


def menu_theme():
    # Half-time groove. Let the six pitches of the rack ring over Am9, F, C and G.
    stems.fill(0)
    changes = [(33, (55, 60, 64, 71)), (29, (53, 57, 60, 64)),
               (36, (55, 59, 62, 64)), (31, (55, 59, 62, 69))]
    for bar in range(8):
        b = bar*4
        root, chord = changes[bar//2]
        for i, n in enumerate(chord):
            tone(0, b + i*.025, 'keys', n, 1.9, .24, -.64 + .41*i)
            if bar % 2 == 0:
                tone(0, b+2.75, 'keys', n, .54, .13, .4 - i*.3)
        for off, semitones, length in [(0, 0, .69), (1.75, 12, .2), (2.5, 7, .39)]:
            tone(1, b+off, 'keys', root+semitones, length, .62)
        for off in ([0, 1.5, 3.5] if bar % 2 else [0, 2.75]):
            put(2, b+off, sample('kick'), 5)
        drum(2, b+2, 'clap', .19)
        for i in range(8):
            drum(2, b+i*.5+.04*(i%2), 'hat', .11 if i%2 else .05)
    for beat, pitch in [(0, 45), (1.5, 52), (2, 55), (3.5, 57), (5, 60), (5.75, 64),
                        (9.5, 69), (10.25, 67), (12, 64), (14.5, 60),
                        (16, 64), (17.5, 67), (18, 72), (19.5, 76), (21, 74), (21.75, 72),
                        (24, 71), (25.5, 67), (27, 62), (29.5, 59), (31, 52)]:
        tone(3, beat, 'pluck', pitch, .72, .53, -.12, True)
    stereo_space([(0, .35), (2, .19), (3, .42)])
    return stems.sum(axis=0)


def rolling_bass(bpm=120):
    # Keep the openings for the kick, with a sharp attack on the same grid
    # as the hats. The sampled hits have six milliseconds of lead-in.
    stride = RATE*15/bpm
    count = round(128*stride)
    line = np.zeros(count)
    attack = sample('beat1_0_13')
    accents = [0, .55, 1, .78, 0, .61, .98, .60, 0, .59, 1, .84, 0, .62, .94, .53]
    for bar, root in enumerate(roots):
        octaves = (3, 11, 14) if bar%2 else (7, 11)
        for k, gain in enumerate(accents):
            if not gain or (bar%2 and k == 13):
                continue
            step = bar*16 + k
            hz = 440 * 2**((root + (12 if k in octaves else 0) - 69)/12)
            t = np.arange(round(stride * (.82 if k%4 == 2 else .74))) / RATE
            p = TAU*hz*t - .52*np.exp(-94*t)
            cutoff = 1.4 + .6*np.cos(TAU*step/32 + .4) + (.5 if bar >= 4 else 0)
            color = cutoff*np.exp(-28*t)
            body = np.sin(p) + .5*np.sin(2*p+.5) + .25*np.sin(3*p+.4)
            buzz = sum(np.sin(h*p+.3)/h for h in range(4, 19))
            lead = np.tanh((body + .85*color*buzz)*(1.4+color)) / np.tanh(1.4+color)
            dry = np.interp(t*RATE*hz/110, np.arange(len(attack)), attack)
            note = band(lead, 75, 1450) + .49*band(dry/.036, 64, 820)
            # Saturate the attack, keeping the added harmonics out of the sub.
            edge = band(np.tanh(3.2*lead), 330, 2800)
            note += .70*edge*np.exp(-27*t)
            note *= envelope(t, .001, .021)*np.exp(-6*t)
            start = round(stride*step) + round(.006*RATE)
            line[start:start+len(t)] += note * gain * (.8 if k in octaves else 1.)
    # Keep the direct sound centered and the room short enough to leave
    # a clear gap between successive sixteenths.
    bass = band(line, 70, 2400)
    layer = np.column_stack((bass, bass))
    room = np.random.default_rng(52)
    t = np.arange(RATE//2) / RATE
    for channel in range(2):
        ir = band(room.normal(size=len(t)), 370, 1450)
        ir *= np.exp(-18*t)*envelope(t, .012, .1)
        response = np.fft.rfft(ir / np.linalg.norm(ir), count)
        layer[:, channel] += .065*np.fft.irfft(np.fft.rfft(bass)*response, n=count)
    # Trim the rolling bass by 1 dB before adding the Synth backing.
    target_rms = .0098 * 10**(-1/20)
    return layer * (target_rms / np.mean(layer**2)**.5)


def synth_samples(pattern):
    for step in range(128):
        if step%16 in (1, 9) or (pattern == 1 and step%16 in (3, 7, 11)):
            continue
        key = f'beat{pattern}_{step//32}_{step%16}'
        yield step, sample(key if Path(f'audio/{key}.wav').exists() else f'beat{pattern}_0_{step%16}')


def synth_layers():
    """Keep the entire Synth kit on one clock, even as the mix changes."""
    stems.fill(0)
    # One hat exactly halfway between each pair of kicks. Use the isolated
    # bass notes so denser mixes can't add a second, late hat on the sixteenth.
    for step, dry in synth_samples(2):
        pos = step % 16
        if pos%4 == 0:
            drum_hit = sample(f'beat0_0_{pos}')
            put(0, step/4, drum_hit, 1)
            if pos in (0, 8):
                # The full pattern carries a sustained synth over the kick.
                dry[:len(drum_hit)] -= drum_hit
                put(2, step/4, band(dry, 95, 2800), 1)
        elif pos%4 == 2:
            put(0, step/4, sample('beat0_0_14'), 1)
        if pos in (2, 5, 6, 10, 13, 15):
            bass = sample(f'beat0_{step//32}_{13 if pos == 13 else 15}')
            put(2 if pos == 5 else 1, step/4, bass, 10**(SYNTH_BASS_DB/20))
    return stems[:3].copy()


def bake_synth(out):
    layers = synth_layers()
    # Match the old -3 dB hits when played at the loop mixer's .56 gain.
    for name, layer in zip(('drums', 'bass', 'full'), layers):
        encode(out / f'synth_{name}.ogg', layer*(10**(-3/20)/.56), 'libvorbis')
    encode(out / 'conductor.ogg', layers.sum(axis=0) + rolling_bass(), 'libvorbis')
    return layers.sum(axis=0)


def synth_texture():
    """Sustain the harmony under the player's shots, two bars at a time."""
    stems.fill(0)
    kit = Groove()
    # Am, Am7, C and G over the existing bass. Leave the root to the bass
    # where possible and keep common tones between chord changes.
    voicings = [(52, 57, 60), (52, 55, 60), (48, 55, 64), (50, 55, 59)]
    for i, notes in enumerate(voicings):
        kit.pad(8*i, notes, 4.36, 1, 720, .34)
    stereo_space([(3, .23)])

    # Let the kick through, then swell with the offbeat bass and hats.
    t = times(2.)
    pulse = .32 + .68*np.sin(TAU*t)**2
    # Odd Time can skip to the next bar after five or seven eighths.
    gate = np.minimum(1, np.min(abs(t[:, None]-[0, 1.25, 1.75, 2]), axis=1)/.015)
    pad = stems[3]*np.tile(pulse*gate, len(roots))[:, None]
    return pad*(.008/rms(pad))


def prism(trance_layers):
    """Shutters (V). Keep the change in stereo motion separate from the backing."""
    stems.fill(0)
    voicings = [(45,52,60,59), (45,52,60,59), (45,52,60,59), (45,52,55,60),
                (48,55,64,59), (48,55,62,64), (43,50,59,57), (43,50,59,53)]
    rand = np.random.default_rng(412)
    t = np.arange(BAR + int(RATE*.12))/RATE
    for bar, notes in enumerate(voicings):
        for note, amp in zip(notes, [.93, .72, .65, .58]):
            for side in (-1, 1):
                p = TAU*440*2**((note-69)/12)*t*(1 + side*.0038) + rand.uniform(0, TAU) + .13*np.sin(t*19)
                x = sum(np.sin(k*p + .11*k)/k**1.18 for k in range(1, 14))
                put(0, bar*4 + .012, x*envelope(t, .029, .119), amp, .81*side)
    for channel in range(2):
        stems[0,:,channel] = band(np.tanh(1.1*stems[0,:,channel]), 137, 2100)

    # Gate the chord just behind each sixteenth. The two sides trade off
    # around the offbeat as the reflections move away from the core.
    clock = np.arange(LENGTH)/RATE
    step = (clock - .006)*8
    pulse = step%1
    accents = np.array([.38,.75,1,.48, .30,.62,1,.79, .41,.62,.95,.50, .28,.78,.96,.82])
    gate = np.minimum(1, pulse/.062)*np.minimum(1, (1-pulse)/.26)
    rhythm = accents[np.floor(step).astype(int)%16]*(.095 + gate*(1.1 - .46*pulse))
    stems[0] *= rhythm[:,None]
    stems[1] = stems[0]*(.15 + .84*np.sin(TAU*step/4)[:,None]*np.array([-1, 1]))
    stereo_space([(0, .19), (1, .19)])

    # Match V's chord level (.0078 RMS over the opening eight bars).
    # Both loops play at -3 dB, with the usual .56 gain on the Trance layers.
    pump = 1 - .8*np.exp(-((clock%.5)/.093)**1.68)
    stems[:2] *= (.01557316/10**(-3/20))*pump[:,None]
    stems[0] += trance_layers*(.56/10**(-3/20))
    for step, dry in synth_samples(1):
        put(0, step/4, dry, 1)
    return stems[0], stems[1]


def boss_accent():
    # One low, bowed synth note. Drift down a semitone into A2 as the
    # upper harmonics recede. The player transposes it with the bass.
    stems.fill(0)
    t = np.arange(round(1.45*RATE))/RATE
    bend = 1 - np.clip((t-.08)/.42, 0, 1)
    phase = TAU*np.cumsum(110 * 2**(bend**2/12))/RATE
    shape = envelope(t, .105, .68) * np.exp(-1.4*t)
    for detune, pan in [(.997, -.56), (1.003, .56)]:
        p = phase * detune
        bow = np.sin(p) + .46*np.sin(2*p) + .31*np.sin(3*p+.4)
        growl = np.tanh(bow * (1 + 2.1*np.exp(-5*t)))
        put(0, 0, band(growl, 88, 760)*shape, 1, pan)
    stereo_space([(0, .32)])
    return stems[0, :BAR]


def boss_release():
    stems.fill(0)
    # Brake a spinning chord, then let a bright upward answer ring across
    # the collapse. The beat clock underneath never changes speed.
    t = np.arange(round(.62*RATE))/RATE
    slowed = .21*(1-np.exp(-t/.21))
    brake = sum(np.sin(TAU*hz*slowed) for hz in (220, 330, 440, 660))
    put(1, 0, np.tanh(brake)*envelope(t, .009, .27), .55)
    for i, pitch in enumerate((57, 64, 67, 69, 72, 76)):
        tone(1, .75+i*.25, 'keys', pitch, 1.35, .39, -.65+i*.26)
    stereo_space([(1, .41)])
    return stems[1, :2*BAR]


def encode(path, sound, codec):
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-f', 'f32le', '-ar', str(RATE),
                    '-ac', '2', '-i', '-', '-c:a', codec, '-q:a', '5', str(path)],
                   input=sound.astype('<f4').tobytes(), check=True)


def bake_themes(out):
    # Keep the new percussion independent of the existing arrangements.
    global rng
    rng = np.random.default_rng(120)
    def save(name, track, rms):
        mix = track * (rms / np.mean(track**2)**.5)
        print(name, 'RMS %.3f  peak %.3f' % (rms, abs(mix).max()))
        encode(out / f'{name}.ogg', mix, 'libvorbis')
    save('menu', menu_theme(), .014)
    save('boss_accent', boss_accent(), .0085)
    save('boss_out', boss_release(), .021)


def sample(name):
    with wave.open(f'audio/{name}.wav') as file:
        data = np.frombuffer(file.readframes(file.getnframes()), '<i2') / 32768
        return np.interp(np.arange(0, len(data), file.getframerate()/RATE), np.arange(len(data)), data)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--grooves', action='store_true', help='only render Tracks 3 and 4 and their bosses')
    parser.add_argument('--synth', action='store_true', help='only render the Synth kit, bass, melody and Conductor')
    args = parser.parse_args()
    out = Path('audio/score')
    out.mkdir(exist_ok=True)
    Path('build').mkdir(exist_ok=True)
    if args.synth:
        bake_synth(out)
        raise SystemExit
    if args.grooves:
        bake_groove(out, 3, dark_breakbeat)
        bake_groove(out, 4, dub_techno)
        raise SystemExit
    for name, sound in [('trance_kick', trance_kick()), ('xp', xp_bank())]:
        with wave.open(f'audio/{name}.wav', 'wb') as wav:
            wav.setparams((1, 2, RATE, 0, 'NONE', ''))
            wav.writeframes(np.round(sound*32767).astype('<i2').tobytes())
    # Mirror the full-density sequencer and play_voice balance for the previews.
    for i, dry in synth_samples(2):
        put(0, i/4, dry, 1)
        if i%16 in (4, 12):
            put(1, i/4, sample('kick'), 10**(-6/20))
        else:
            put(1, i/4, dry, 1 if i%4==0 else 10**(-12/20))
    opening = stems[0].copy()
    dub_opening = stems[1].copy()
    # Only Track 1 plays the pad. The other genres use the dry backing.
    texture = synth_texture()
    encode(out / 'synth_texture.ogg', texture, 'libvorbis')
    mixes = [bake_synth(out) + texture*(.56 / 10**(-3/20))]
    for level, compose in enumerate([trance, dark_breakbeat, dub_techno, dubstep, orchestra], 2):
        if compose in (dark_breakbeat, dub_techno):
            mixes.append(bake_groove(out, level, compose))
            # Preserve the later tracks' noise sequence. The former arrangements
            # drew two bars of noise and two room tails, then five hats and two snares.
            count = (2*BAR + 2*round(.64*RATE) if level == 3 else
                     5*round(.07*RATE) + 2*round(.24*RATE))
            rng.standard_normal(len(roots)*count)
            continue
        stems.fill(0)
        for bar, root in enumerate(roots):
            compose(bar*4, root, chords[bar//2], bar)
        if compose == trance:
            stereo_space([(1, .32), (2, .23)])
        base = opening
        targets = [.0078, .0038, .0058, .0036]
        low_cuts = [80, 145, 145, 145]
        high_cuts = [4600]*4
        if compose == dubstep:
            stereo_space([(1, .25), (2, .44), (3, .58)])
            base = dub_opening
            targets = [.032, .011, .006, .0045]
            low_cuts = [26, 45, 145, 145]
            high_cuts = [4600, 4600, 1350, 1550]
        for layer, track in enumerate(stems):
            for channel in range(2):
                track[:, channel] = band(track[:, channel], low_cuts[layer], high_cuts[layer])
            track *= targets[layer] / np.mean(track**2)**.5
            encode(out / f'{level}_{layer}.ogg', track, 'libvorbis')
        accents = stems.sum(axis=0) * (.56 / 10**(-3/20))
        print(compose.__name__, 'accents vs synth %.1f dB' % (10*np.log10(np.mean(accents**2)/np.mean(base**2))))
        gain = 10**(DUBSTEP_DB/20) if compose == dubstep else 1.
        mixes.append((base + accents)*gain)
        if compose == trance:
            core, reflections = prism(stems[:3].sum(axis=0))
            encode(out / 'prism.ogg', core, 'libvorbis')
            encode(out / 'prism_reflections.ogg', reflections, 'libvorbis')
    for mix in mixes:
        print('RMS %.3f  peak %.3f' % (np.mean(mix**2)**.5, abs(mix).max()))
        mix[-(RATE//3):] *= np.linspace(1, 0, RATE//3)[:, None]
    encode('build/Prism.mp3', mixes[1]*1.7, 'libmp3lame')
    encode('build/Aftershock.mp3', mixes[4]*1.7, 'libmp3lame')
    encode('build/Sixtrack-sampler.mp3', np.concatenate(mixes)*1.7, 'libmp3lame')
    bake_themes(out)
