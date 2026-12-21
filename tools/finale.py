"""Three Soundcheck-only arrangements of the last eight bars."""
import argparse
from pathlib import Path
import numpy as np

from score import (Groove, BAR, TAU, RATE, LENGTH, band, chords, encode, envelope,
                   master_groove, phase, put, rms, roots, stems, stereo_space, times, tone)


def pressure_bass(t, note, gate, voice):
    p = phase(t, note)
    if voice == "original":
        p += 1.9*(1-np.exp(-45*t))
        growl = np.sin(2*p + (1+4*gate)*np.sin(3*p))
        mouth = band(np.tanh(2.6*growl + np.sin(p)), 125, 1750)
        return .86*np.sin(p)+.29*np.sin(2*p), mouth*(.14+.86*gate)

    # Hold the fundamental steady. Move the filter over the upper partials
    # instead of bending every attack and sweeping the FM sidebands.
    sub = np.sin(p)+.16*np.sin(2*p)
    if voice == "velvet":
        return sub, (.76*np.sin(3*p)+.24*np.sin(4*p)+.12*np.sin(5*p))*(.38+.62*gate)
    if voice == "rubber":
        cutoff, resonance = 2.6+6*gate, 1.6
    elif voice == "grit":
        cutoff, resonance = 3.5+11*gate, .65
    else:
        raise ValueError(voice)
    body = np.zeros_like(t)
    for h in range(3, 23):
        ratio = h/cutoff
        weight = (1+resonance*np.exp(-((ratio-.85)/.21)**2))/np.sqrt(1+ratio**8)
        body += weight*np.sin(h*p)/h
    if voice == "grit":
        body = band(np.tanh(2.8*body), 120, 1350)
    return sub, body*(.35+.65*gate)


def pressure(kit, bar, root, voice="original"):
    b = 4*bar
    kit.snare(b+2, 1.22, .88)
    kit.snare(b+2.034, .46, 1.18, -.45)
    kit.kick_at(b+(2.75 if bar%2 else 1.5), .69)
    for i in range(8):
        kit.hat(b+i*.5+.045*(i%2), .24 if i%2 else .12, .38, 22 if i==5 else 60)
    if bar%2:
        for i in range(3):
            kit.hat(b+3.5+i/6, .22, -.6, 58)
        kit.snare(b+3.76, .29, 1.14)

    # Bass calls in straight eighths, answers in triplets. Leave a hole
    # around the clap and cut the last response short before the loop.
    figures = [
        [(0, 1.42, 0, 2), (1.52, .38, 12, 1), (2.75, 1.18, 0, 3)],
        [(0, .65, 0, 1), (.78, 1.1, 7, 3), (2.26, .4, 7, 1), (2.77, .92, 0, 1)],
        [(.25, 1.64, 0, 4), (2.5, .42, 12, 1), (3, .94, 0, 2)],
        [(0, 1.85, 0, 1), (2.25, .98, 0, 3)],
    ]
    for off, beats, shift, cycles in figures[bar%4]:
        t = times(beats/2)
        gate = (.5+.5*np.cos(TAU*cycles*t/(beats/2)-.82))**1.6
        sub, body = pressure_bass(t, root+shift, gate, voice)
        put(1, b+off, sub*envelope(t,.009,.04), 1)
        put(2, b+off, body*envelope(t,.005,.032), 1)
    if bar%2==0:
        for n in chords[bar//2][:3]:
            tone(3, b+2.51, 'keys', n, .32, .24, -.4, True)
    else:
        # Short falling siren, fed back across the bar line.
        t = times(.39)
        ping = np.sin(phase(t, root+36)+53*(1-np.exp(-9*t)))*np.exp(-7*t)
        for i in range(4):
            put(3, b+1.5+i*.75, ping*envelope(t,.006,.05), .36*.51**i, (-1)**i*.72)


def rivet(kit, bar, root):
    b = 4*bar
    for off in (1, 3):
        kit.snare(b+off, 1.12, 1.07)
        kit.snare(b+off+.021, .42, .78, .35)
    for i in range(8):
        kit.hat(b+i*.5, .32 if i%2 else .19, -.42, 20 if i%2 else 49, 3900)
    # Two takes through a clipped amp and a dark cabinet. Shorter
    # notes are palm-muted. Sustained fifths ring across the backbeat.
    riffs = [
        [(0,1,0),(2,1,0),(3,1,0),(6,2,3),(8,1,0),(10,1,0),(13,3,5)],
        [(0,1,0),(2,1,0),(3,1,0),(6,2,3),(9,1,0),(10,1,0),(12,2,-2),(15,1,0)],
        [(0,4,0),(6,1,0),(7,1,0),(8,3,7),(11,1,0),(14,2,5)],
        [(0,1,0),(2,1,0),(3,1,0),(6,2,5),(8,4,0)],
    ]
    for step, length, shift in riffs[bar%4]:
        at = b+step/4
        if step%4: kit.kick_at(at, .58 if length==1 else .8)
        t = times(.125*length-.018)
        env = envelope(t,.0018,.019)
        p = phase(t,root+shift) + .9*(1-np.exp(-55*t))
        put(1, at, np.tanh(1.6*np.sin(p)+.56*np.sin(2*p))*env, 1)
        for side in (-1,1):
            pick = kit.noise.normal(size=len(t))*np.exp(-110*t)
            string = pick*.25
            for ratio in (1,1.498,2.003):
                q = p*ratio*(1+side*.003)
                string += sum(np.sin(h*q)*np.exp(-h*t*3)/h for h in range(1,13))
            amp = np.tanh(4*band(string, 83, 4800))
            cab = band(amp, 110, 3350)+.47*band(amp, 930, 2050)
            put(2, at+.009*side, cab*env*np.exp(-t*(9 if length==1 else 1)), 1, side*.91)
    for step in ([2, 6, 11, 14] if bar%4!=3 else [12, 13, 14, 15]):
        t = times(.16)
        clang = np.sin(phase(t,root+36)+3*np.sin(phase(t,root+43)*1.04))
        put(3,b+step/4,clang*envelope(t,.001,.03)*np.exp(-29*t),1,(-1)**step*.55)


def overdrive(kit, bar, root):
    b = 4*bar
    # The scoring kick stays in the break. Strip the rolling pickup and
    # open hats for two beats, then accelerate the snare into the return.
    for i in range(4):
        beat = b+i
        if bar == 5:
            for j in range(2 if i < 2 else 4):
                kit.snare(beat+j/(2 if i < 2 else 4), .22+.14*i+.05*j, .8+.1*i+.035*j)
            if i >= 2:
                continue
        elif i%2:
            for lag, gain in [(0,.72),(.024,.33),(.049,.24)]:
                kit.snare(beat+lag, gain, 1.23, lag*10-.2)
        kit.hat(beat+.5, .47, .23, 17, 3900)
        kit.hat(beat+.25, .16, -.42, 72)
        kit.hat(beat+.75, .24, -.3, 56)
        # A reversed amp swell meets a pitched, clipped offbeat. A short
        # octave pickup gives the bass a second attack before the next kick.
        t = times(.37)
        x = t-.125
        p = phase(x, root)+.24*np.tanh(60*x)
        raw = np.sin(p)+.33*np.sin(2*p-.7)+.14*np.sin(3*p)
        crunch = band(np.tanh(4.5*raw), 118, 920)
        shape = np.exp(-np.abs(x)*np.where(x<0, 21, 5))
        put(1,beat+.25,(np.sin(p)+.67*crunch)*shape*envelope(t,.014,.032),1)
        if i in (0,2) or bar in (3,6,7):
            t = times(.102)
            put(1,beat+.75,np.tanh(2*np.sin(phase(t,root+12)))*envelope(t,.003,.035),.39)

    # A short, sliding acid phrase. Respond an octave higher on the return.
    calls = [(0,0,2),(3,0,1),(6,7,2),(9,0,1),(11,12,2),(14,7,1)]
    answers = [(1,0,1),(3,12,2),(6,7,1),(8,0,3),(12,7,1),(15,0,1)]
    for step, shift, length in (answers if bar%2 else calls):
        if bar==5 and step>=8:
            break
        note = root+12+shift
        if bar==6 and step in (0,9):
            note += 12
        t = times(.12*length)
        bend = .027*(1-np.exp(-t/.027))
        p = phase(t,note)+phase(bend,note-5)-phase(bend,note)
        sweep = (5,8,7,12,6,4,14,11)[bar]
        cutoff = 1.6+sweep*np.exp(-t*(11 if length>1 else 22))
        signal = np.zeros_like(t)
        for h in range(1,29):
            r = h/cutoff
            signal += np.sin(h*p)*(1+7*np.exp(-((r-.91)/.14)**2))/(h*(1+r**5))
        pulse = band(np.tanh(1.9*signal),160,2900)*envelope(t,.002,.017)
        put(2,b+step/4,pulse,1 if length>1 else .7)
        put(2,b+step/4+.75,band(pulse,370,1600),.28,.68 if step%2 else -.68)

    # Wide, detuned saw stabs with a dotted delay above the mono riff.
    accents = [[(0,12),(1.5,7)], [(2,12),(2.75,7),(3.5,0)], [(0,12),(1.5,7)], [(2,0)]]
    for off, shift in ([] if bar==5 else accents[bar%4]):
        t = times(.34)
        for side in (-1,1):
            p = phase(t,root+24+shift)*(1+.005*side)
            saw = sum(np.sin(h*p)/h for h in range(1,15))
            stab = band(np.tanh(1.6*saw),240,3200)*np.exp(-6*t)*envelope(t,.004,.05)
            put(3,b+off,stab,1,.85*side)
            put(3,b+off+.75,stab,.36,-.75*side)
    if bar==5:
        kit.sweep(b+4,.94,1.25)
    if bar in (0,6):
        t = times(.86)
        crash = band(kit.noise.normal(size=len(t)),3200,10200)
        put(0,b,crash*np.exp(-5*t)*envelope(t,.002,.05),.29)


def overdrive_preview(layers):
    # Eight bars building, eight breaking down, eight at full density.
    pulse, drums, bass, acid, lead = layers
    beats = (np.arange(LENGTH)/RATE*2)[:,None]
    rise = np.clip((beats-12)/4,0,1)
    drop = np.clip((beats-23.75)*4,0,1)
    intro = pulse+drums+bass*np.clip((beats-7.5)*2,0,1)+acid*rise
    breakdown = pulse*(1-.72*rise)+drums*(1-.8*rise)+bass*(1-rise)+acid+lead
    full = sum(layers)
    return np.concatenate([intro,breakdown*(1-drop)+full*drop,full])


def render(compose, voice="original"):
    stems.fill(0)
    kit = Groove()
    dub = compose == pressure
    accents = {pressure:[1,.39,.62,.4], rivet:[1,.82,1,.82], overdrive:[1]*4}
    pulse, notes = kit.backing(accents[compose], 1.25, .08)
    for bar, root in enumerate(roots):
        if dub:
            pressure(kit, bar, root, voice)
        else:
            compose(kit, bar, root)
    stereo_space([(0,.12), (2,.09), (3,.46)])
    pump = 1-.76*np.exp(-18*(np.arange(LENGTH)/RATE % .5))[:,None]
    base = rms(stems[0]+notes)
    stems[0] /= base
    stems[1] *= pump
    growl = {"original":.55, "velvet":.32, "rubber":.46, "grit":.48}
    levels = {pressure:(.98,growl[voice],.23), rivet:(.66,.76,.23), overdrive:(.95,.49,.35)}
    for part, gain in zip(stems[1:], levels[compose]):
        part *= gain/rms(part)
    stems[1] += notes/base
    return master_groove(pulse/base)


def compare_bass():
    excerpts = []
    for voice, gain in [("original", .82), ("velvet", .82), ("rubber", .82), ("grit", .82)]:
        mix = sum(render(pressure, voice))*gain
        print(voice, abs(mix).max())
        encode(Path(f"build/pressure-{voice}.mp3"), mix, "libmp3lame")
        excerpts.append(mix[:4*BAR])
    encode(Path("build/pressure-bass.mp3"), np.concatenate(excerpts), "libmp3lame")


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bass", action="store_true", help="preview Pressure bass tones without changing game assets")
    parser.add_argument("--overdrive", action="store_true", help="only bake the hard trance finale")
    Path("build").mkdir(exist_ok=True)
    args = parser.parse_args()
    if args.bass:
        compare_bass()
        raise SystemExit
    arrangements = [(overdrive, .125)]
    if not args.overdrive:
        arrangements.extend([(pressure, .133), (rivet, .126)])
    for compose, trim in arrangements:
        layers = render(compose)
        for key, layer in zip(['pulse', 1, 0, 2, 3], layers):
            encode(Path(f'audio/score/{compose.__name__}_{key}.ogg'), layer*trim/.56, 'libvorbis')
        encode(Path(f'build/{compose.__name__}.mp3'), sum(layers)*trim*7, 'libmp3lame')
        if compose == overdrive:
            encode(Path('build/overdrive-song.mp3'), overdrive_preview(layers)*trim*7, 'libmp3lame')
