"""Bake the five eight-bar arrangements. Run from the repo root with NumPy and FFmpeg."""
from pathlib import Path
import subprocess
import wave

import numpy as np

RATE = 32000
BAR = RATE * 2
LENGTH = BAR * 8
TAU = 2 * np.pi
rng = np.random.default_rng(610)
# All voices sit around the A minor scale of the player's six chambers.
roots = [33, 33, 29, 29, 36, 36, 31, 31]
chords = [(57, 60, 64, 71), (53, 57, 60, 64), (55, 60, 64, 67), (55, 59, 62, 69)]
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


def tone(layer, beat, voice, note, duration, gain, pan=0, echo=False, rate=2):
    t = np.arange(round(RATE * duration)) / RATE
    freq = 440 * 2 ** ((note - 69) / 12)
    p = TAU * freq * t
    env = envelope(t, .004, min(.034, duration / 4))
    if voice == 'pluck':
        sound = np.sin(p + 1.3 * np.sin(2 * p) * np.exp(-t * 21)) * np.exp(-t * 9)
    elif voice == 'saw':
        # Detuned oscillators with a low-pass envelope.
        sound = sum(np.sin(p * i * detune) * np.exp(-t * (i + 3)) / i
                    for detune in (.993, 1, 1.007) for i in range(1, 14)) / 3
    elif voice == 'upright':
        q = p + .32 * (1 - np.exp(-t * 65))
        sound = (np.sin(q) + .59 * np.sin(q * 2) + .3 * np.sin(q * 3) +
                 .21 * np.sin(q * 5) * np.exp(-t * 19)) * np.exp(-t * 4)
        sound += .13 * rng.normal(size=len(t)) * np.exp(-t * 130)
    elif voice == 'keys':
        sound = np.sin(p + .64 * np.sin(p * 3.005) * np.exp(-t * 8)) * np.exp(-t * 3)
        sound *= .87 + .13 * np.sin(TAU * 5 * t)
    elif voice == 'brass':
        q = p + .36 * np.sin(t * 34) - 2.4 * (1 - np.exp(-t * 70))
        sound = sum(np.sin(q * i) / i ** .79 for i in range(1, 10))
        env = envelope(t, .04, min(.09, duration / 3))
    elif voice == 'amp':
        # Two detuned takes of a root/fifth through saturation and a cabinet roll-off.
        q = p * (1 + pan * .004) - .55 * np.exp(-t * 62)
        raw = sum(np.sin(q * i) / i for i in range(1, 12))
        raw += .72 * np.sin(q * 1.5) + .41 * np.sin(q * 3)
        spectrum = np.fft.rfft(np.tanh(4.2 * raw))
        f = np.fft.rfftfreq(len(t), 1 / RATE)
        spectrum *= (1 - np.exp(-(f / 110) ** 2)) / (1 + (f / 3300) ** 4)
        sound = np.fft.irfft(spectrum, n=len(t)) * np.exp(-t * (.84 if duration > .3 else 10))
    elif voice == 'wobble':
        sweep = (.5 + .5 * np.cos(TAU * t * rate)) ** 2
        sound = np.sin(p) + .55 * np.sin(p * 2 + (1 + sweep * 7) * np.sin(p * 3))
        sound = np.tanh(sound * 1.7) * (.44 + .56 * sweep)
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
    duration = {'hat': .07, 'open': .21, 'ride': .51, 'crash': 1.1,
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
        .31 if kind in ('ride', 'hat', 'open') else 0)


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


def reverse_bass(beat, drive):
    # Pull into the offbeat, hit it hard, then duck out before the next kick.
    t = np.arange(round(.354*RATE)) / RATE
    x = t - .125
    p = TAU*55*x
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


def acid_gate(beat, cutoff, length, pan):
    # One pitch throughout. The resonant filter creates the moving accent.
    t = np.arange(round(length*RATE)) / RATE
    p = TAU*110*t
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


def pressure(beat, bar):
    # Two long, detuned, grinding voices across the stereo field. Each side
    # beats against itself. A broken gate opens over four bars, then recedes.
    t = np.arange(BAR)/RATE
    clock = t + 2*bar
    rise = .5 - .5*np.cos(TAU*clock/8)
    gate = np.zeros_like(t)
    for step in ([1, 4, 7, 10, 14] if bar%2==0 else [0, 3, 6, 11, 13]):
        x = t - step*.125
        gate += np.exp(-np.maximum(-x, 0)*45 - np.maximum(x, 0)*11)
    duck = 1 - .84*np.exp(-np.mod(t, .5)*15)
    for side in (-1, 1):
        p = TAU*clock*(109.4 + side*.82)
        phase = p + (1.3+rise)*np.sin(1.413*p + np.sin(clock*3.1))
        grind = np.sin(phase) + .61*np.sin(2.015*p) + .44*np.sin(3.98*p)
        steel = band(np.tanh(2.6*grind), 210, 1520)
        wet = steel*(.18 + gate)*(.25+.75*rise)*duck*envelope(t, .024, .045)
        put(3, beat, wet, .79, side*.72)
        put(3, beat+.75, wet, .23, -side*.69)


def trance_space():
    # Dark stereo reflections behind the hats and acid. Circular convolution
    # carries each tail across the loop point without smearing the kick or sub.
    room = np.random.default_rng(82)
    t = np.arange(RATE) / RATE
    for channel in range(2):
        ir = band(room.normal(size=RATE), 245, 1900)
        ir *= np.exp(-5*t) * envelope(t, .021, .12)
        ir = np.roll(ir, round(.029*RATE))
        response = np.fft.rfft(ir / np.linalg.norm(ir), LENGTH)
        for layer, send in [(1, .32), (2, .23)]:
            source = stems[layer, :, channel]
            source += send * np.fft.irfft(np.fft.rfft(source) * response)


def trance(b, _root, _chord, bar):
    for i in range(4):
        reverse_bass(b+i, 3.8 + 1.3*np.sin(TAU*(b+i)/16))
        iron_drums(b+i, b+i)
    # The bass and lead stay on A. Tension comes from syncopation and drive.
    pattern = [(2, .16), (5, .10), (7, .23), (11, .115), (14, .18)]
    if bar%2:
        pattern = [(1, .115), (4, .16), (6, .11), (9, .32), (15, .10)]
    for step, length in pattern:
        sweep = .5 - .5*np.cos(TAU*(bar*16+step)/128)
        cutoff = 3.1 + 7.4*sweep + (2.7 if step in (7, 9) else 0)
        acid_gate(b+step/4, cutoff, length, -.16 if step%2 else .16)
    pressure(b, bar)


def jazz(b, root, chord, bar):
    walk = [[33, 36, 40, 42], [43, 40, 36, 35], [38, 41, 45, 44], [43, 38, 35, 37],
            [36, 40, 43, 47], [45, 43, 40, 39], [38, 41, 45, 41], [40, 38, 35, 32]]
    changes = [(55, 60, 64, 71), (53, 60, 62, 69), (53, 59, 62, 69),
               (52, 59, 62, 67), (56, 62, 65, 71)]
    voicing = changes[[0, 0, 1, 2, 3, 0, 1, 4][bar]]
    for i, n in enumerate(walk[bar]):
        tone(0, b+i, 'upright', n, .46, .6 if i % 2 else .74, -.13)
        drum(1, b+i, 'ride', .28)
        if i % 2:
            drum(1, b+i+2/3, 'ride', .2)
            drum(1, b+i, 'hat', .44)
    for off in ([0, 1+2/3, 3] if bar % 2 == 0 else [2/3, 2+2/3]):
        for i, n in enumerate(voicing):
            tone(1, b+off+i*.009, 'keys', n, .58, .22, -.48+i*.18)
    for off, degree in zip([0, 1+2/3, 3], [1, 3, 2] if bar % 2 else [2, 0, 1]):
        tone(2, b+off, 'brass', voicing[degree]+12, .23 if off else .46, .32, .32)
    drum(3, b+2+2/3, 'snare', .26)
    for i, degree in enumerate([3, 2, 1, 0]):
        tone(3, b+[.66, 1, 2, 3+2/3][i], 'keys', voicing[degree]+12, .46, .31, -.58, True)


def metal(b, root, chord, bar):
    riff = [(0, 0), (2, 0), (3, 0), (6, 3), (8, 0), (9, 0), (10, 0),
            (12, 6 if bar % 2 else 5), (14, 3 if bar % 2 else 7)]
    low = [33, 33, 29, 31, 33, 33, 36, 31][bar]
    for i, delta in riff:
        off = b+i/4
        tone(0, off, 'amp', low+delta, .11 if not delta else .23, .83, -.65)
        tone(0, off, 'pluck', low+delta, .14, .65)
        tone(2, off, 'amp', low+delta+12, .117 if not delta else .24, .79, .76)
        if i % 4:
            drum(1, off, 'kick', .92)
    for i in range(8):
        drum(1, b+i/2, 'open', .24)
    for i in (1, 3):
        drum(1, b+i, 'snare', .88)
    drum(2, b, 'crash', .37)
    for i, n in enumerate([64, 67, 69, 72 if bar % 2 else 71]):
        tone(3, b+i, 'amp', n, .46, .32, .12, True)


def dubstep(b, root, chord, bar):
    for off, length, speed, delta in [(0, .93, 4, 0), (2.5, .43, 8, 0), (3.5, .23, 4, 7)]:
        tone(0, b+off, 'wobble', root+delta, length, .84, rate=speed*(1+bar%2))
    drum(1, b+2, 'snare', 1)
    drum(1, b+2.04, 'clap', .71)
    drum(1, b+3.5, 'kick', .75)
    for i in range(8):
        drum(1, b+i/2, 'hat', .37)
    for off in (.5, 1.5, 2.75, 3.25):
        tone(2, b+off, 'wobble', root+24, .19, .54, .35 if off < 2 else -.35, rate=6)
    for i in range(4):
        tone(3, b+2+i/4, 'pluck', chord[3-i]+12, .25, .64, .17, True)
        drum(3, b+1+i/4, 'hat', .43)


def orchestra(b, root, chord, bar):
    # Reprise the opening A minor / C / G harmony and the chamber pitches.
    root = [33, 33, 33, 33, 36, 36, 31, 31][bar]
    chord = chords[[0, 0, 0, 0, 2, 2, 3, 3][bar]]
    for i, n in enumerate([0, 7, 12, 7, 0, 7, 12, 19]):
        tone(0, b+i/2, 'strings', root+n, .24, .74 if i%2 == 0 else .5, -.25)
    for i, n in enumerate(chord):
        tone(1, b, 'strings', n, 2.19, .24, -.73+i*.49)
    for off in (0, 1.5, 2, 3.5):
        drum(1, b+off, 'tom', .65)
    for i, n in enumerate([0, 2, 1] if bar%2 == 0 else [2, 3, 2]):
        tone(2, b+[0, 1.5, 2][i], 'brass', chord[n], [.71, .21, .98][i], .45, .33)
        tone(2, b+[0, 1.5, 2][i], 'strings', chord[n]+12, [.71, .21, .98][i], .26, -.55)
    drum(3, b, 'crash', .34)
    for i, n in enumerate([45, 52, 55, 57, 60, 64, 67, 64]):
        tone(3, b+i/2, 'saw', n+12, .31, .41, -.23, True)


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
    kick = trance_kick()
    with wave.open('audio/trance_kick.wav', 'wb') as wav:
        wav.setparams((1, 2, RATE, 0, 'NONE', ''))
        wav.writeframes(np.round(kick*32767).astype('<i2').tobytes())
    # The pulse remains a simulation event. Add it here only for the listening copy.
    pulses = {}
    for name in ('kick', 'trance_kick'):
        stems.fill(0)
        for i in range(32):
            put(0, i, sample(name), 1)
        pulses[name] = stems[0].copy()
    stems.fill(0)
    for i in range(128):
        if i % 16 not in (1, 9):
            key = f'beat2_{(i//32)%4}_{i%16}'
            put(0, i/4, sample(key if Path(f'audio/{key}.wav').exists() else f'beat2_0_{i%16}'), 1)
    mixes = [stems[0].copy()]
    for level, compose in enumerate([trance, jazz, metal, dubstep, orchestra], 2):
        stems.fill(0)
        for bar, root in enumerate(roots):
            compose(bar*4, root, chords[bar//2], bar)
        if compose == trance:
            trance_space()
            levels = [.026, .010, .009, .008]
        else:
            levels = [.017, .013, .012, .009]
        for layer, track in enumerate(stems):
            track *= levels[layer] / np.mean(track**2)**.5
            encode(out / f'{level}_{layer}.ogg', track, 'libvorbis')
        pulse = pulses['trance_kick' if compose==trance else 'kick']
        mixes.append(stems.sum(axis=0) * (.56 / 10**(-3/20)) + pulse)
    for mix in mixes:
        print('RMS %.3f  peak %.3f' % (np.mean(mix**2)**.5, abs(mix).max()))
        mix[-(RATE//3):] *= np.linspace(1, 0, RATE//3)[:, None]
    encode('build/Prism.mp3', mixes[1]*3, 'libmp3lame')
    encode('build/Sixtrack-sampler.mp3', np.concatenate(mixes)*1.7, 'libmp3lame')
