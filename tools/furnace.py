"""Furnace. A hard techno finale built around one overdriven kick.

Bakes the Soundcheck loop at 120 BPM and full listening versions at 120 and 140.
"""
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
import numpy as np
from score import RATE, TAU, band, encode, envelope, phase, rms, roots, times

BEATS = 32
TRIM = .126
# Sixteenths and MIDI notes. Leave every kick clear and stay above the
# player's top chamber (E4). Two bars call, two answer lower down.
RIFFS = [
    [(2,76,1), (3,76,.7), (6,76,1), (10,76,1), (11,76,.7), (14,77,1)],
    [(2,76,1), (3,76,.7), (6,72,1), (9,76,.8), (10,74,1), (14,72,1), (15,74,.7)],
    [(2,76,1), (3,76,.7), (6,76,1), (10,79,1), (11,77,.8), (14,76,1)],
    [(1,69,.8), (2,72,1), (5,69,.7), (6,72,1), (10,74,1), (13,71,.7), (14,72,1)],
]


class Furnace:
    """Four circular stems: drums, bass, riff and heat, plus the solo kick."""

    def __init__(self, bpm):
        self.beat = 60/bpm
        self.length = round(BEATS*self.beat*RATE)
        self.rng = np.random.default_rng(139)
        self.pulse = np.zeros((self.length,2))
        self.stems = np.zeros((4,self.length,2))
        self.clock = np.arange(self.length)/RATE/self.beat

    def put(self, target, at, x, gain=1, pan=0):
        start = round(at*self.beat*RATE)
        index = (start+np.arange(len(x)))%self.length
        target[index] += x[:,None]*gain*np.sqrt([1-pan,1+pan])

    def noise(self, t, low, high):
        return band(self.rng.normal(size=len(t)),low,high)

    def kick(self, note):
        # A steep dive into a tail tuned to the bar's root. Drive it before
        # the fade so the distortion clears as the tail falls away.
        t = times(.64*self.beat)
        hz = 440*2**((note-69)/12)
        p = TAU*(hz*t-2.6*np.exp(-23*t)-3.3*np.exp(-128*t))
        body = np.sin(p)*np.exp(-2.4*t)
        click = self.noise(t,1500,7500)*np.exp(-190*t)
        x = np.tanh(3.1*body+.9*click)
        x += .32*band(np.tanh(9*body),220,1900)*np.exp(-19*t)
        return x*envelope(t,.0005,.2*self.beat)

    def pickup(self, note, beats, drive):
        # Swell towards the next kick and stop just short of it.
        t = times(beats*self.beat)
        p = phase(t,note)
        raw = np.sin(p)+.42*np.sin(2*p+.5)+.2*np.sin(3*p)
        grit = band(np.tanh(drive*raw),150,1100)
        return (np.tanh(1.5*raw)+.5*grit)*(.45+.55*t/t[-1])*envelope(t,.006,.012)

    def stab(self, note, length, mouth):
        # Folded saws through two resonances that open and shut like a jaw.
        t = times(length)
        p = phase(t,note)-.9*np.exp(-60*t)
        hz = 440*2**((note-69)/12)
        x = np.zeros_like(t)
        centre = mouth*(.55+.45*np.exp(-13*t))
        for detune in (.994,1,1.007):
            for h in range(1,13):
                f = h*hz
                peak = np.exp(-((f-centre)/420)**2)+.6*np.exp(-((f-2.1*centre)/560)**2)
                x += np.sin(h*detune*p+h*detune)*(.16+1.5*peak)/h**.7
        x = np.sin(1.7*np.tanh(1.1*x))+.3*np.sin(.5*p)
        return band(x,430,4300)*envelope(t,.002,.022)*np.exp(-5*t)

    def wail(self, length, low, high):
        # A detuned siren whose vowel slides from closed to open.
        t = times(length)
        u = t/t[-1]
        hz = low*(high/low)**(u**1.6)
        p = TAU*np.cumsum(hz)/RATE+.5*np.sin(TAU*6.2*t)*u
        x = np.zeros_like(t)
        for h in range(1,15):
            f = h*hz
            x += np.sin(h*p)*(np.exp(-((f-650-500*u)/230)**2)+.7*np.exp(-((f-1150-1300*u)/380)**2)+.05)
        return np.tanh(1.5*x)*envelope(t,.03,.06)

    def drums(self):
        kit = self.stems[0]
        for i in range(BEATS):
            t = times(.42*self.beat)
            hat = self.noise(t,4300,11500)
            self.put(kit,i+.5,hat*np.exp(-13*t)*envelope(t,.001,.03),.62,.12)
            # A tight sixteenth grind with the weight behind each kick.
            for step, gain in [(1,.34),(2,.2),(3,.46)]:
                t = times(.09)
                x = np.tanh(2*self.noise(t,1700,6200))*np.exp(-44*t)*envelope(t,.001,.01)
                self.put(kit,i+step/4,x,gain,.5*(-1)**(step+i))
            if i%2:
                t = times(.2)
                crack = self.noise(t,700,5200)*np.exp(-23*t)
                shell = np.sin(TAU*(196*t-.8*np.exp(-70*t)))*np.exp(-30*t)
                self.put(kit,i,np.tanh(1.7*crack+shell)*envelope(t,.0006,.02),.86)
        # Struck pipes cut across the bar in threes. Reset every two bars.
        for bar in range(0,8,2):
            for k,step in enumerate(range(3,32,3)):
                if step%4==0:
                    continue
                t = times(.12)
                pipe = sum(np.sin(TAU*f*t*(1+.06*(k%3)))*g for f,g in [(1130,1),(1710,.7),(2890,.5)])
                x = np.tanh(1.8*pipe+.6*self.noise(t,900,4000))*np.exp(-40*t)*envelope(t,.0007,.01)
                self.put(kit,4*bar+step/4,x,.27,.62*(-1)**k)
        # Two beats of roll turn the loop over.
        for k in range(8):
            t = times(.13)
            x = np.tanh(1.8*self.noise(t,600,4800))*np.exp(-31*t)*envelope(t,.0006,.02)
            self.put(kit,30+k/4,x,.2+.075*k,-.35+.1*k)

    def bass(self):
        for i in range(BEATS):
            root = roots[i//4]
            self.put(self.stems[1],i+.75,self.pickup(root,.235,3),.84)
            self.put(self.stems[1],i+.5,self.pickup(root+12,.22,4.6),.4)
            if i%8==7:
                self.put(self.stems[1],i+.25,self.pickup(root+12,.2,4.6),.33)

    def riff(self):
        for bar,root in enumerate(roots):
            for step,note,gain in RIFFS[bar%4]:
                if root==31:
                    note = {76:74,77:76,79:79,72:71,69:67}.get(note,note)
                mouth = 1150+950*(.5-.5*np.cos(TAU*(bar*16+step)/128))
                x = self.stab(note,(.33 if gain==1 else .2)*self.beat,mouth)
                self.put(self.stems[2],4*bar+step/4,x,gain,.1*(-1)**step)
                self.put(self.stems[2],4*bar+step/4+.75,band(x,900,2600),.2*gain,.8*(-1)**step)

    def heat(self):
        # Broken-machine drone on the fifth. A slow filter opens and closes
        # over the full phrase, so the loop seam stays continuous.
        n = self.length
        t = np.arange(n)/RATE
        sweep = .5-.5*np.cos(TAU*self.clock/BEATS)
        chop = .3+.7*(np.sin(TAU*2*self.clock-.9)>-.2)
        kernel = np.hanning(round(.012*RATE))
        chop = np.convolve(np.r_[chop,chop[:len(kernel)-1]],kernel/kernel.sum(),'valid')
        for side in (-1,1):
            x = np.zeros(n)
            for note in (69,76):
                # Round to whole cycles across the loop.
                cycles = round(440*2**((note-69)/12)*(1+.003*side)*n/RATE)
                p = TAU*cycles*t*RATE/n
                x += np.sin(p+1.6*np.sin(1*p)+(.5+2.4*sweep)*np.sin(TAU*round(cycles*1.5)*t*RATE/n))
            dust = band(self.rng.normal(size=n),900,5200)*(.25+.6*sweep)
            self.put(self.stems[3],0,band(np.tanh(1.3*x)+dust,480,3600)*chop,.33,.85*side)
        for at,beats,low,high in [(14,1.9,392,784),(29.5,2.4,440,1175)]:
            x = self.wail(beats*self.beat,low,high)
            self.put(self.stems[3],at,x,.62,-.2)
            for k in (1,2,3):
                self.put(self.stems[3],at+.75*k,band(x,700,2600),.62*.42**k,.75*(-1)**k)

    def room(self, layer, send, decay):
        t = times(1.1)
        for side in range(2):
            ir = self.noise(t,300,3600)*np.exp(-decay*t)*envelope(t,.012,.2)
            wet = np.fft.rfft(ir/np.linalg.norm(ir),self.length)
            dry = self.stems[layer,:,side]
            self.stems[layer,:,side] += send*np.fft.irfft(wet*np.fft.rfft(dry),self.length)

    def layers(self):
        """Mastered layers in fader order: pulse, drums, bass, riff, heat."""
        kicks = {note:self.kick(note) for note in set(roots)}
        for i in range(BEATS):
            self.put(self.pulse,i,kicks[roots[i//4]])
        for compose in (self.drums,self.bass,self.riff,self.heat):
            compose()
        for layer,send,decay in [(0,.1,11),(2,.22,7),(3,.4,4)]:
            self.room(layer,send,decay)
        # Everything breathes around the kick. The bass ducks hardest.
        lag = (self.clock%1)[:,None]
        for layer,depth in enumerate((.45,.95,.6,.8)):
            self.stems[layer] *= 1-depth*np.exp(-(lag/.34)**2)
        self.pulse /= rms(self.pulse)
        for stem,level in zip(self.stems,(.27,.50,.33,.25)):
            stem *= level/rms(stem)
        return self.master([self.pulse,*self.stems])

    @staticmethod
    def master(parts):
        # Saturate each density and keep the differences. The game's faders
        # then add back up to the finished mix, as in score.master_groove.
        scale = rms(sum(parts))
        mix = previous = 0
        out = []
        for part in parts:
            mix = mix+part/scale
            sound = np.tanh(.62*mix)/.62
            out.append(sound-previous)
            previous = sound
        scale = .149/rms(previous)
        return [x*scale for x in out]


def filtered(x, amount):
    """Sweep from a dark to an open copy. amount holds 0 to 1 per sample."""
    cutoffs = [380,900,2000,4500]
    copies = [np.stack([band(c,25,f) for c in x.T],1) for f in cutoffs]+[x]
    position = np.clip(amount,0,1)*(len(copies)-1)
    return sum(c*np.clip(1-abs(position-i),0,1)[:,None] for i,c in enumerate(copies))


def breakdown(track, layers):
    """Eight bars with no kick, then pulses that close in on the drop."""
    pulse,drums,bass,riff,heat = layers
    clock = track.clock
    level = rms(sum(layers))
    ride = np.clip(clock/28,0,1)
    out = heat*(1.1+.7*ride)[:,None]+filtered(riff,.15+.85*ride)*(.5+.8*ride)[:,None]
    out += drums*(np.clip((clock-16)/12,0,1)*.7)[:,None]
    # A low, dark chord fills the space the kick leaves and opens with the riff.
    t = np.arange(track.length)/RATE
    for side in (-1,1):
        chord = np.zeros(track.length)
        for note in (45,52,57,60):
            p = phase(t,note)*(1+.003*side)
            chord += sum(np.sin(h*p+h*side)/h for h in range(1,12))
        chord = filtered(np.tanh(.5*chord)[:,None],.1+.6*ride)[:,0]
        chord *= .62+.38*np.cos(TAU*(clock-.5))
        track.put(out,0,band(chord,110,2400),level*.62,.8*side)
    bursts = np.zeros_like(out)
    at,gap,k = 4.,2.5,0
    while at<30.6:
        u = (at-4)/26.6
        x = track.wail(min(.55,.8*gap)*track.beat,240+260*u,420+1000*u)
        t = np.arange(len(x))/RATE
        thud = np.tanh(2*np.sin(TAU*(55*t-1.6*np.exp(-26*t))))*np.exp(-8*t)*envelope(t,.001,.03)
        track.put(bursts,at,x,.55+.4*u,.45*(-1)**k*(1-u))
        track.put(bursts,at,thud,1.1-.8*u)
        at += gap
        gap = max(.2,gap*.912)
        k += 1
    out += bursts*level*1.05
    # Pull everything out for the last beat so the kick lands in a hole.
    peak = 2.1*level
    return peak*np.tanh(out/peak)*np.clip((31-clock)/.06,0,1)[:,None]


def song(track, layers):
    pulse,drums,bass,riff,heat = layers
    ramp = track.clock/BEATS
    flat = np.ones(track.length)
    full = sum(layers)
    blocks = [
        pulse+filtered(drums,.75*ramp),
        pulse+drums+bass*np.minimum(1,ramp*8)[:,None]+filtered(heat,ramp*.6)*.6,
        pulse+drums+bass+filtered(riff,.1+.8*ramp),
        full,
        breakdown(track,layers),
        full,
        full+.22*np.roll(riff,round(.25*track.beat*RATE),0)[:,::-1],
        pulse+bass+filtered(drums,1-.5*ramp)+filtered(riff,.9-.9*ramp),
        pulse*flat[:,None]+filtered(drums,.5-.5*ramp),
    ]
    end = blocks[-1]
    end[-round(.36*track.beat*RATE):] *= 0
    tail = np.zeros((round(1.5*RATE),2))
    last = track.kick(33)
    tail[:len(last)] = (last*abs(pulse).max()/abs(last).max())[:,None]
    return np.concatenate([*blocks,tail])


def render(bpm):
    track = Furnace(bpm)
    layers = track.layers()
    if bpm==120:
        for key,layer in zip(['pulse',1,0,2,3],layers):
            encode(Path(f'audio/score/furnace_{key}.ogg'),layer*TRIM/.56,'libvorbis')
    loop = sum(layers)
    full = song(track,layers)
    gain = .8/abs(full).max()
    encode(Path(f'build/Furnace-{bpm}.mp3'),full*gain,'libmp3lame')
    if bpm==120:
        encode(Path('build/Furnace-loop.mp3'),loop*gain,'libmp3lame')
    return bpm,rms(loop),abs(loop).max(),abs(full).max(),len(full)/RATE


if __name__=='__main__':
    Path('build').mkdir(exist_ok=True)
    with ProcessPoolExecutor() as pool:
        for bpm,level,peak,song_peak,seconds in pool.map(render,(120,140)):
            print(f'{bpm} BPM  loop RMS {level:.3f}  peak {peak:.3f}  song {seconds:.1f}s, peak {song_peak:.3f}')
