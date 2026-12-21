"""Three standalone 30-second finale studies. Run from the repository root."""
from pathlib import Path
import numpy as np
from score import (RATE, TAU, Groove, band, encode, envelope, phase, rms, roots, sample,
                   stems, synth_layers, synth_texture, times)

LENGTH = RATE*30


class Session:
    def __init__(self, bpm, length=LENGTH):
        self.beat = 60/bpm
        self.rng = np.random.default_rng(630+bpm)
        self.audio = np.zeros((length,2))
        self.room = np.zeros_like(self.audio)
        # Print one-shot versions of the game's kit for the new grids.
        kit = Groove()
        self.kit = {}
        for name, play in [('kick',lambda:kit.kick_at(0,1)),
                           ('snare',lambda:kit.snare(0,1,1.08)),
                           ('metal',lambda:kit.slam(0,1,.86)),
                           ('hat',lambda:kit.hat(0,1,0,34))]:
            stems.fill(0)
            play()
            hit = stems[:,:RATE//2,0].sum(axis=0)
            self.kit[name] = hit/abs(hit).max()

    def put(self, at, x, gain=1, pan=0, send=0):
        start = round(at*self.beat*RATE)
        end = min(len(self.audio),start+len(x))
        if end<=start:
            return
        y = x[:end-start]
        if y.ndim==1:
            y = y[:,None]
        y = y*gain*np.sqrt([1-pan,1+pan])
        self.audio[start:end] += y
        if send:
            self.room[start:end] += y*send

    def drum(self, at, name, gain=1, pan=0, send=.08, speed=1):
        x = self.kit[name]
        if speed!=1:
            x = np.interp(np.arange(0,len(x),speed),np.arange(len(x)),x)
        self.put(at,x,gain,pan,send)

    def lift(self, end, beats):
        t = times(beats*self.beat)
        n = band(self.rng.normal(size=len(t)),450,6100)
        self.put(end-beats,n*(t/t[-1])**3*envelope(t,.02,.008),.28,0,.48)

    def finish(self, decay, reference_rms=None):
        t = times(1.65)
        for side in range(2):
            ir = band(self.rng.normal(size=len(t)),230,4100)*np.exp(-decay*t)*envelope(t,.021,.2)
            size = 1 << (len(self.audio)+len(ir)-2).bit_length()
            response = np.fft.rfft(ir/np.linalg.norm(ir),size)
            self.audio[:,side] += np.fft.irfft(response*np.fft.rfft(self.room[:,side],size))[:len(self.audio)]
        x = self.audio
        x *= envelope(times(len(x)/RATE),.001,.42)[:,None]
        return .75*np.tanh(.32*x/(reference_rms or rms(x)))


def section(s, at, notes, beats, gain, brass=False):
    """Bow noise, independent vibrato and staggered entries across the desks."""
    t = times(beats*s.beat)
    for i,note in enumerate(notes):
        pan = np.linspace(-.68,.68,len(notes))[i] if len(notes)>1 else 0
        for side in (-1,1):
            q = phase(t,note)*(1+.003*side+s.rng.uniform(-.001,.001))
            q += .23*np.sin(TAU*(5.1+.28*side)*t+i)*np.minimum(1,5*t)
            if brass:
                q -= 1.6*(1-np.exp(-33*t))
                buzz = np.sin(q+.86*np.sin(q-.45))
                x = band(np.tanh(2.1*buzz)+.31*np.sin(3*q),73,2200)
                x *= .65+.35*np.exp(-5*t)
            else:
                q += s.rng.uniform(-3,3)
                x = sum(np.sin(q*h+.09*h*h)/h**.93 for h in range(1,19))
                x = band(x,135,4200)+.12*band(s.rng.normal(size=len(t)),1300,5400)
                x *= .69+.31*np.exp(-14*t)
            env = envelope(t,min(.035,t[-1]*.25),min(.21,t[-1]*.38))
            s.put(at+s.rng.uniform(0,.022),x*env,gain*.52,pan+.24*side,.43)


def echoes(s):
    # Peel the kick off Track 1's downbeat to recover its decaying E3.
    source = sample('beat2_0_0')
    drum = sample('beat0_0_0')
    source[:len(drum)] -= drum
    source = band(source,105,2100)
    # Two-bar question, displaced repeat, then a C-major answer.
    # Leave the stutter on beat four and the clean reprise alone.
    for offset, phrase in [
        (0, [(.75,64), (1.5,69), (2.75,67), (5.5,60), (6,64)]),
        (8, [(1.5,64), (2.25,69), (3.5,67), (5,71), (5.75,69)]),
        (16, [(.75,67), (1.5,72), (2.75,71), (4.5,67), (5.25,64), (6,60)])]:
        for j,(off,note) in enumerate(phrase):
            rate = 2**((note-52)/12)
            x = np.interp(np.arange(0,len(source),rate),np.arange(len(source)),source)
            t = np.arange(len(x))/RATE
            tone = np.tanh(52*x)*envelope(t,.008,.04)
            pan = .27*(-1)**j
            for repeat, level in enumerate((1,.33,.13)):
                s.put(32+offset+off+.75*repeat,tone,.265*level,pan*(-1)**repeat,.36)


def bowed_reply(s):
    # A lower solo line with a long rest between each pair of gestures.
    for at,note,dur in [(32.5,57,1.8),(34.25,64,.67),(35,62,1.36),
                        (38,60,1.3),(41.5,57,.69),(42.25,60,.76),
                        (43,64,2.3),(46,59,.82),(48,60,2.15),
                        (50,67,1.36),(52.5,64,1.1),(53.5,62,.52),(54,60,.92)]:
        section(s,at,[note],dur,.116)


def soften_backbeat(drums, kit):
    # Both backbeat samples include the scoring kick. Tame just the
    # extra crack, leaving the shared kick and offbeat hats in place.
    kick = sample('kick')
    for pos in (4,12):
        extra = sample(f'beat0_0_{pos}') - kick
        cut = .44*band(extra,2300,16000)
        for start in range(pos*RATE//8,len(drums),2*RATE):
            drums[start:start+len(cut)] -= cut[:,None]

    # The industrial layer doubles that transient. Round its attack
    # and retain the low shell resonance under the quieter wires.
    metal = kit['metal']
    body = metal-.39*band(metal,1750,16000)
    kit['metal'] = body*np.minimum(1,np.arange(len(body))/(.004*RATE))


def corrupted(voice='echoes'):
    s = Session(120)
    drums,bass,keys = synth_layers()
    soften_backbeat(drums,s.kit)
    pad = synth_texture()
    for bar in range(15):
        b = bar*4
        i = bar%8 if bar<14 else 0
        span = slice(i*2*RATE,(i+1)*2*RATE)
        dry = drums[span]+bass[span]+keys[span]+pad[span]
        if bar<2 or bar==14:
            s.put(b,dry,5.8)
            continue
        # Keep the exact sampled groove. Fold its upper harmonics and
        # retrigger fragments of the pitched hits at the ends of phrases.
        amount = min(1,(bar-1)/4)
        x = (bass[span]+keys[span])[:,0]
        edge = band(np.sin(68*x)+.56*np.tanh(145*x),135,2300)
        s.put(b,dry,5.1)
        s.put(b,edge,.19*amount,0,.13)
        root = roots[i]
        for k in range(4):
            if bar==7 and k>=2:
                continue
            s.drum(b+k,'kick',.78*amount)
            if k%2:
                s.drum(b+k,'metal',.49*amount,-.25,.15)
            for step in ([2,3] if k in (0,2) else [1,2]):
                t = times(.113)
                p = phase(t,root)+.55*(1-np.exp(-65*t))
                raw = np.sin(p)+.37*np.sin(2*p)
                rasp = band(np.tanh(4*raw+.6*np.sin(7*p)),115,1460)
                s.put(b+k+step/4,(raw+.63*rasp)*envelope(t,.003,.022),.26*amount)
        if bar in (3,7,11,13):
            for j in range(8):
                piece = edge[RATE//4:RATE//4+RATE//16].copy()
                if j%2:
                    piece = piece[::-1]
                s.put(b+3+j/8,piece*envelope(times(.0625),.002,.009),.14+.035*j,(-1)**j*.65,.32)
        if bar>=8 and voice=='original':
            chord = {33:[57,60,64],36:[55,60,64]}[root]
            section(s,b,chord,3.9,.092)
            for j,n in enumerate(([76,72,71,69],[72,76,79,76])[bar%2]):
                section(s,b+[0,1.5,2.25,3][j],[n],.67,.133)
        if bar in (3,7):
            s.lift(b+4,1.7)
    if voice=='echoes':
        echoes(s)
    elif voice=='bowed':
        bowed_reply(s)
    # Fixed input level from the original mix, so removing the lead
    # doesn't turn the rest of the song up.
    return s.finish(5, reference_rms=.281166)


def neuro():
    s = Session(174)
    for bar in range(21):
        b = bar*4
        root = [29,29,32,28,29,29,36,31][bar%8]
        if bar==20:
            s.drum(b,'metal',1.15,0,.51,.71)
            s.drum(b,'kick')
            t = times(2.32)
            p = phase(t,29)-TAU*5*t*t
            tail = np.tanh(1.6*np.sin(p)+.4*np.sin(3*p))
            s.put(b,tail*envelope(t,.02,.55)*np.exp(-1.6*t),.38,0,.17)
            break
        sparse = bar in (0,1,10,11)
        if sparse:
            section(s,b,[root+24,root+31,root+37],4,.055)
        for step in ([0,10] if bar%2==0 else [0,7,10]):
            s.drum(b+step/4,'kick',1.13 if step==0 else .92,speed=1.1)
        for step in ([8] if sparse else [4,12]):
            s.drum(b+step/4,'snare',1.28,0,.16)
            s.drum(b+step/4+.029,'snare',.45,.28,.09,1.27)
        if not sparse:
            for step in ([3,6,9,15] if bar%2 else [2,7,11,14]):
                s.drum(b+step/4+.024,'snare',.24,-.39,.08,1.18)
            for step in range(1,16):
                s.drum(b+step/4,'hat',.38 if step%2==0 else .19,.34*(-1)**step,speed=1.24)
        if bar in (1,9,11,19):
            s.lift(b+4,2)
            for j in range(6):
                s.drum(b+3+j/6,'snare',.23+.09*j,-.55+.2*j,.21,.9+.08*j)
        # Clean sub under two independently moving, distorted mid voices.
        patterns = [[(0,1.8,0),(2,.42,12),(2.75,1.1,0)],
                    [(0,.68,0),(.75,.68,7),(1.75,1.17,0),(3.5,.43,-2)],
                    [(0,2.4,0),(2.5,.47,0),(3.25,.7,7)]]
        for off,dur,shift in patterns[bar%3]:
            t = times(dur*s.beat)
            u = t/t[-1]
            p = phase(t,root+shift)+1.1*(1-np.exp(-44*t))-3.8*u**5
            env = envelope(t,.007,.026)
            s.put(b+off,np.sin(p)*env,.38)
            for side in (-1,1):
                q = p*(1+side*.011)
                move = .5+.5*np.sin(TAU*u*(1+bar%3)+bar)
                fm = np.sin(2*q+(1+3*move)*np.sin(3*q))
                raw = np.tanh(2.6*fm+1.3*np.sin(p)+np.sin(q*5))
                growl = band(raw,135,1800)+move*band(raw,650,2900)
                s.put(b+off,growl*env*(.46+.54*move),.079 if sparse else .214,side*.76,.09)
    return s.finish(7)


def orchestra():
    s = Session(132)
    progression = [(33,60,64),(29,57,60),(36,55,64),(31,59,62),
                   (33,60,64),(29,57,60),(26,57,65),(28,56,64)]
    for bar in range(17):
        b = bar*4
        root,third,top = progression[bar%8]
        if bar==16:
            section(s,b,[45,52,57,60,64],1.65,.19,True)
            s.drum(b,'metal',1,0,.46,.75)
            break
        for j,shift in enumerate([12,19,24,19,12,19,24,31]):
            section(s,b+j/2,[root+shift],.48,.18 if j%4==0 else .116)
        section(s,b,[third,top],4.1,.065)
        if bar in (3,7,11,15):
            s.lift(b+4,2)
        if bar in (0,1,8):
            s.drum(b,'metal',.95,0,.52,.68)
            continue
        for step in ([0,6,10] if bar%2==0 else [0,3,7,10,14]):
            s.drum(b+step/4,'kick',1.06)
        for off in [1,3]:
            s.drum(b+off,'snare',1.12,0,.35,.89)
            s.drum(b+off+.028,'metal',.45,.27,.28,1.26)
        for step in (2,5,7,10,13,14,15):
            s.drum(b+step/4,'hat',.34,.48*(-1)**step)
        for off,dur in [(0,1.34),(1.5,.47),(2,1.8)]:
            t = times(dur*s.beat)
            p = phase(t,root)
            s.put(b+off,np.tanh(1.6*np.sin(p))*envelope(t,.02,.09),.29)
        if bar>=4:
            section(s,b,[root+12,root+19,third],1.27,.155,True)
            section(s,b+2.5,[root+19,top],.79,.151,True)
        if bar>=9:
            motif = [(76,72,71),(77,76,72),(79,76,74),(74,71,67)][bar%4]
            for off,n,dur in zip([0,1.5,2],motif,[1.56,.55,2.07]):
                section(s,b+off,[n,n-12],dur,.135)
    return s.finish(3.1)


def compare_endings(out):
    clips = []
    for voice,name in [('original',None),('echoes','Corrupted-Synth'),('bowed','Corrupted-Bowed')]:
        audio = corrupted(voice)*.68
        if name:
            encode(out/f'{name}.mp3',audio,'libmp3lame')
        clips.append(audio[16*RATE:28*RATE]*envelope(times(12),.005,.06)[:,None])
    encode(out/'Corrupted-endings.mp3',np.concatenate(clips),'libmp3lame')


if __name__ == '__main__':
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--endings',action='store_true',help='compare just the Corrupted Synth endings')
    out = Path('build')
    out.mkdir(exist_ok=True)
    if parser.parse_args().endings:
        compare_endings(out)
        raise SystemExit
    clips = []
    for name, compose, start, gain, clip_db in [('Corrupted-Synth',corrupted,16,.68,-1.1),
                                      ('Neurofunk',neuro,12*240/174,.65,0),
                                      ('Orchestral-Breakbeat',orchestra,10*240/132,.65,-.6)]:
        audio = compose()*gain
        encode(out/f'{name}.mp3',audio,'libmp3lame')
        offset = round(start*RATE)
        clips.append(10**(clip_db/20)*audio[offset:offset+8*RATE]*envelope(times(8),.008,.09)[:,None])
    encode(out/'Finale-comparison.mp3',np.concatenate(clips),'libmp3lame')
