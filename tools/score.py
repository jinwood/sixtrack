"""Bake five quiet variations to accompany the shared eight-bar synth loop. Run from the repo root with NumPy and FFmpeg."""
from pathlib import Path
import subprocess
import wave

import numpy as np

RATE = 32000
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
    elif voice == 'amp':
        # Two detuned takes of a root/fifth through saturation and a cabinet roll-off.
        q = p * (1 + pan * .004) - .55 * np.exp(-t * 62)
        raw = sum(np.sin(q * i) / i for i in range(1, 12))
        raw += .72 * np.sin(q * 1.5) + .41 * np.sin(q * 3)
        spectrum = np.fft.rfft(np.tanh(4.2 * raw))
        f = np.fft.rfftfreq(len(t), 1 / RATE)
        spectrum *= (1 - np.exp(-(f / 110) ** 2)) / (1 + (f / 3300) ** 4)
        sound = np.fft.irfft(spectrum, n=len(t)) * np.exp(-t * (.84 if duration > .3 else 10))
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


def drum(layer, beat, kind, gain):
    duration = {'hat': .07, 'open': .21, 'crash': 1.1,
                'snare': .24, 'clap': .23, 'tom': .59, 'kick': .16}[kind]
    t = np.arange(round(RATE * duration)) / RATE
    noise = rng.normal(size=len(t))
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


def xp_suction(pitch=1.):
    """Retune the resonances without moving the intake or closing pop."""
    t = np.arange(round(.212*RATE)) / RATE
    seal = .156
    u = np.minimum(t / seal, 1)
    # Accelerate through filtered noise to lift the resonance of the intake.
    rng = np.random.default_rng(36)
    pos = np.cumsum(.49 + 1.46*u**2)
    hiss = band(rng.normal(size=len(t)), 1450*pitch, 4100*pitch)
    breath = band(rng.normal(size=len(t)), 310*pitch, 830*pitch)
    air = np.interp(pos, np.arange(len(t)), breath + .45*hiss) / np.sqrt(pitch)
    phase = TAU * pitch * np.cumsum(145 + 90*u + 460*u**5 + 10*np.sin(TAU*39*t)) / RATE
    pull = .31*np.sin(phase) + .10*np.sin(phase*2) + 1.7*air
    pull *= (.24 + .76*u**1.55) * np.clip((seal + .002 - t)/.008, 0, 1)
    # Overlap the closing breath with a short downward pitch bend.
    d = np.maximum(t - (seal - .004), 0)
    pop = np.sin(TAU*pitch*(235*d + 2.7*(1-np.exp(-d*175))))*np.exp(-d*85)
    cue = (pull + .85*pop) * envelope(t, .013, .015)
    return .115 * cue / np.max(np.abs(cue))


def xp_bank():
    # 16 steps per semitone gives every pickup a distinct pitch even at 177 XP.
    pitches = 2**(np.arange(193)/192)
    pulls = np.stack([xp_suction(pitch) for pitch in pitches])
    rms = np.sqrt(np.mean(pulls**2, axis=1, keepdims=True))
    pulls *= rms[0]/rms

    # Keep the Antenna and Sustain accents in tune with each pull. The bank
    # stores one mono PCM16 triplet per pitch, in the order used by timbre.gd.
    t = np.arange(round(.22*RATE)) / RATE
    phase = TAU * 110 * pitches[:, None] * t
    fade = envelope(t, 30/22050, 280/22050)
    antenna = .015 * np.exp(-17*t) * np.sin(8*phase + 1.3*np.sin(2*phase))
    sustain = .01 * np.sin(6*phase) * np.sin(np.pi*t/.22)
    return np.concatenate([pulls, antenna*fade, sustain*fade], axis=1).ravel()


def chip_kick():
    # Rapid, stepped pitch fall into a short triangle-wave thump.
    t = np.arange(round(.185*RATE)) / RATE
    ticks = np.floor(t*600)/600
    hz = 53 + 144*np.exp(-ticks*43) + 430*np.exp(-ticks*320)
    phase = np.cumsum(hz)/RATE
    tri = np.round(15*abs(2*(phase % 1)-1))/7.5-1
    edge = np.sign(np.sin(TAU*phase*3))*np.exp(-t*128)
    hit = band(np.tanh(1.75*tri + .63*edge), 30, 4700)
    return .105 * hit * np.exp(-t*6) * envelope(t, .0005, .032)


def chip_voice(layer, beat, note, length, gain, duty, pan=0):
    # A clocked pulse channel and a 16-step triangle. Hold each sample for
    # two frames, then soften the highest harmonics to leave room for gunfire.
    t = np.arange(round(length*RATE)) / RATE
    clock = np.floor(t*16000)/16000
    hz = 440*2**((note-69)/12)
    phase = (clock*hz - .074*np.exp(-clock*110)) % 1
    pulse = (phase < duty).astype(float) - duty
    tri = np.round(15*abs(2*phase-1))/7.5-1
    if layer == 0:
        raw = 1.45*tri + 1.1*pulse
        voice = band(np.tanh(raw*1.62), 32, 1450)
        shape = 1-.36*np.minimum(1, t/.15)
    else:
        voice = band(pulse + .26*tri, 115, 2400)
        shape = np.exp(-t*4.2)
    dac = np.round(127*voice*shape)/127
    dry = dac*envelope(t, .002, min(.023, length/3))
    put(layer, beat, dry, gain, pan)
    if layer == 2:
        put(layer, beat+.75, band(dry, 290, 1420), .24*gain, -pan*2)


def machine_drums(b, bar):
    # A clocked noise channel for the ratchet, and a short, dark stereo
    # impulse response for the metal hits. Wrap tails over the loop boundary.
    noise = rng.normal(size=BAR)
    t = np.arange(BAR) / RATE
    held = np.repeat(np.sign(rng.normal(size=BAR)[::5]), 5)
    teeth = band(held, 2300, 6200)
    for i in range(8):
        start = i*BAR//8
        n = RATE//16
        tick = teeth[start:start+n]*np.exp(-t[:n]*68)*envelope(t[:n], .001, .009)
        put(1, b+i/2, tick, .32 if i%2 else .12, .37*(-1)**i)
        if i == 7 and bar%2:
            put(1, b+3.75, tick, .19, -.45)
            put(1, b+3.875, tick, .26, -.45)

    # Inharmonic steel resonances above the bit-crushed noise snare.
    snare = band(noise, 590, 5200) + .58*np.sin(TAU*173*t)
    snare = np.round(15*np.tanh(snare*1.35))/15
    snare *= np.exp(-t*22)*envelope(t, .001, .014)
    clang = sum(np.sin(TAU*f*t)*np.exp(-t*d)
                for f, d in [(236, 13), (401, 18), (719, 26), (1577, 38)])
    clang = (.29*clang + .15*teeth*np.exp(-t*42))*envelope(t, .001, .04)
    for off in (1, 3):
        put(1, b+off, snare, .74)
    for off in (0, 1+2/3, 3):
        put(1, b+off, clang, .88 if off else .65, -.18)
    for pan in (-.85, .85):
        ir = band(rng.normal(size=round(RATE*.64)), 360, 3300)
        ir *= np.exp(-t[:len(ir)]*9)*envelope(t[:len(ir)], .021, .045)
        room = np.fft.irfft(np.fft.rfft(ir/np.linalg.norm(ir), BAR)*np.fft.rfft(clang))
        put(1, b+1+2/3, room, .23, pan)
        put(1, b+3, room, .18, pan)


def industrial(b, root, chord, bar):
    # Trace the opening bass with clocked triangles. Blue Note's three fans
    # trigger quiet pulse echoes of the same chord, including the late second hit.
    for step in (2, 6, 10, 13, 15):
        chip_voice(0, b+step/4, root+(12 if step==13 else 0), .17, 1, .25)
    machine_drums(b, bar)
    for off, i, width in zip((0, 1+2/3, 3), (0, 2 if bar%2 else 1, 1), (.25, .125, .5)):
        chip_voice(2, b+off, chord[i], .22, 1, width, -.16)
    edge = band(sample('chip_kick'), 230, 2400)
    for i in (3, 7, 11, 15):
        put(3, b+i/4, edge, .55 if i==15 else 1, .52 if i%8==3 else -.52)


def metal(b, root, chord, bar):
    # Two short muted takes shadow the bass. Leave open space between chugs.
    for step in (0, 6, 8, 12):
        off = b+step/4
        length = .21 if step==12 else .115
        tone(0, off, 'amp', root, length, 1, -.38)
        tone(2, off, 'amp', root+12, length, .8, .48)
    for step in (2, 3, 9, 10, 14):
        drum(1, b+step/4, 'hat', .34)
    for i in (1, 3):
        drum(1, b+i, 'snare', .68)
    for step in (2, 10, 14):
        tone(3, b+step/4, 'amp', root+7, .095, .4, .23, True)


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


def encode(path, sound, codec):
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-f', 'f32le', '-ar', str(RATE),
                    '-ac', '2', '-i', '-', '-c:a', codec, '-q:a', '5', str(path)],
                   input=sound.astype('<f4').tobytes(), check=True)


def sample(name):
    with wave.open(f'audio/{name}.wav') as file:
        data = np.frombuffer(file.readframes(file.getnframes()), '<i2') / 32768
        return np.interp(np.arange(0, len(data), file.getframerate()/RATE), np.arange(len(data)), data)


if __name__ == '__main__':
    out = Path('audio/score')
    out.mkdir(exist_ok=True)
    Path('build').mkdir(exist_ok=True)
    for name, sound in [('trance_kick', trance_kick()), ('chip_kick', chip_kick()), ('xp', xp_bank())]:
        with wave.open(f'audio/{name}.wav', 'wb') as wav:
            wav.setparams((1, 2, RATE, 0, 'NONE', ''))
            wav.writeframes(np.round(sound*32767).astype('<i2').tobytes())
    # Mirror the full-density sequencer and play_voice balance for the previews.
    for i in range(128):
        if i % 16 not in (1, 9):
            key = f'beat2_{(i//32)%4}_{i%16}'
            dry = sample(key if Path(f'audio/{key}.wav').exists() else f'beat2_0_{i%16}')
            put(0, i/4, dry, 1)
            if i%16 in (4, 12):
                put(1, i/4, sample('kick'), 10**(-6/20))
            else:
                put(1, i/4, dry, 1 if i%4==0 else 10**(-12/20))
    opening = stems[0].copy()
    dub_opening = stems[1].copy()
    mixes = [opening]
    for level, compose in enumerate([trance, industrial, metal, dubstep, orchestra], 2):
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
            targets = [.0395, .011, .006, .0045]
            low_cuts = [26, 45, 145, 145]
            high_cuts = [4600, 4600, 1350, 1550]
        for layer, track in enumerate(stems):
            for channel in range(2):
                track[:, channel] = band(track[:, channel], low_cuts[layer], high_cuts[layer])
            track *= targets[layer] / np.mean(track**2)**.5
            encode(out / f'{level}_{layer}.ogg', track, 'libvorbis')
        accents = stems.sum(axis=0) * (.56 / 10**(-3/20))
        print(compose.__name__, 'accents vs synth %.1f dB' % (10*np.log10(np.mean(accents**2)/np.mean(base**2))))
        mixes.append(base + accents)
    for mix in mixes:
        print('RMS %.3f  peak %.3f' % (np.mean(mix**2)**.5, abs(mix).max()))
        mix[-(RATE//3):] *= np.linspace(1, 0, RATE//3)[:, None]
    encode('build/Prism.mp3', mixes[1]*1.7, 'libmp3lame')
    encode('build/Blue-Note.mp3', mixes[2]*1.7, 'libmp3lame')
    encode('build/Aftershock.mp3', mixes[4]*1.7, 'libmp3lame')
    encode('build/Sixtrack-sampler.mp3', np.concatenate(mixes)*1.7, 'libmp3lame')
