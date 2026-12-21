"""Undertow. Standalone Track 6 listening experiment, no campaign assets."""
from pathlib import Path
import numpy as np
from score import RATE, TAU, times, envelope, band, encode, phase


def render(bpm, kick_db=0.0):
    beat = 60/bpm
    rng = np.random.default_rng(68)
    length = round(160*beat*RATE)
    mix = np.zeros((length+3*RATE, 2))
    wet = np.zeros_like(mix)

    def hit(at, x, gain, pan=0, send=0):
        start = round(at*beat*RATE)
        span = slice(start,start+len(x))
        sound = x[:,None]*gain*np.sqrt([1-pan,1+pan])
        mix[span] += sound
        if send:
            wet[span] += send*sound

    def noise(t, lo, hi):
        return band(rng.normal(size=len(t)),lo,hi)

    # Fast knock, then a long rounded pitch drop. Leave the last part
    # of each beat free for the pitched answer.
    t = times(.73*beat)
    p = TAU*(52*t-2.93*np.exp(-27*t)-.42*np.exp(-385*t))
    knock = noise(t,630,4200)*np.exp(-102*t)
    body = np.sin(p)+.21*np.sin(2*p+.6)*np.exp(-21*t)
    kick = np.tanh(1.85*body+.87*knock)*np.exp(-6.3*t)*envelope(t,.0004,.045)
    kick *= 10**(kick_db/20)
    t = times(.51*beat)
    p = phase(t,29)
    bass = np.tanh(1.85*np.sin(p))+.11*np.sin(3*p)
    cross = np.clip((t/beat-.19)/.11,0,1)
    bass = ((1-cross)*bass+.58*cross*np.sin(2*p))*envelope(t,.016,.037)
    # A hollow, vowel-like response whose centre moves independently
    # of the sub. Short slapback keeps it audible between downbeats.
    def bark(at, center, gain, pan):
        t = times(beat*.46)
        angle = TAU*(center*t-3.7*np.exp(-34*t))
        vowel = np.sin(angle+.74*np.sin(phase(t,41)))+.42*np.sin(angle*1.47)
        breath = noise(t,580,2100)
        x = np.tanh(vowel+.62*breath)*envelope(t,.007,.05)*np.exp(-12*t)
        hit(at,x,gain,pan,.35)
        hit(at+.5,x,gain*.32,-pan,.22)

    def crash(at):
        t = times(1.4)
        for side in (-1,1):
            x = noise(t,1100,11400)*np.exp(-5*t)*envelope(t,.001,.06)
            hit(at,x,.19,side*.82,.4)

    def lead(at, note, gate, gain, bright):
        # A steady central saw carries the pitch through the gate. Keep
        # only the quieter outer voices moving so the note doesn't hollow
        # out halfway through. The high notes roll off at the same Hz.
        t = times(gate*beat+.009)
        p = phase(t,note) + TAU*((at*.618)%1)
        hz = 440*2**((note-69)/12)
        partials = np.arange(1, min(20, int(13000/hz)+1))
        weights = partials**(-.88 if note==65 else -.78)
        if note >= 72:
            weights[1:3] *= 1.24
        weights *= 1+.20*np.exp(-((partials*hz-1920)/730)**2)
        weights /= np.sqrt(1+(partials*hz/(bright*.65))**6)
        env = envelope(t,.003,.014)*(.91+.09*np.exp(-32*t))
        def oscillator(q):
            return sum(w*np.sin(h*q) for h,w in zip(partials,weights))
        core = oscillator(p)
        for side in (-1,1):
            # Four phase offsets per side keep the percussion RNG unchanged.
            a,b,c,d = rng.uniform(-np.pi,np.pi,4)
            edge = oscillator(p*(1+side*.004)+a)+oscillator(p*(1-side*.008)+b)
            edge += .45*(np.sin(p*1.012+c)+np.sin(p*.986+d))
            x = (.41*core+.093*edge)*env
            hit(at,x,gain,.87*side,.25)
            hit(at+.5,x,.104*gain,-.8*side,.12)
            hit(at+1.5,x,.09*gain,.74*side,.05)

    # Open with an exposed kick. Build the pitched groove, then strip
    # it back to the chopped voice and a roll before the main hook.
    for i in range(160):
        bar, pos = divmod(i,4)
        gap = 16<=bar<24
        cut = i in (31,63,127,159)
        if not gap and not cut:
            hit(i,kick,1.23)
            if bar>=4:
                hit(i+.46,bass,.49)
        if i in (0,16,32,64,96,128,144):
            crash(i)
        if cut:
            bark(i,660,.48,-.36)
            continue
        if not gap and bar>=2:
            t = times(.155)
            hat = noise(t,4700,11600)*envelope(t,.001,.015)
            hit(i+.5,hat*np.exp(-24*t),.19,.29)
            if bar>=8:
                hit(i+.25,hat*np.exp(-87*t),.12,-.56)
                hit(i+.75,hat*np.exp(-73*t),.14,-.36)
            if pos%2 and bar>=8:
                t = times(.19)
                clap = noise(t,890,4800)*np.exp(-22*t)*envelope(t,.001,.015)
                for j in range(3):
                    hit(i+.022*j,clap,.15-.03*j,-.2,.24)
        if 2<=bar<16 or bar>=32:
            bark(i+.5,810+56*np.sin(i*.41),.25 if bar<8 else .32,.24*(-1)**pos)
        if 16<=bar<23:
            speed = 2 if bar<20 else 4
            for j in range(speed):
                u = (i+j/speed-64)/28
                bark(i+j/speed,420+1210*u*u,.32+.09*u,(-1)**j*.58)
                if bar>=20:
                    t = times(.118)
                    roll = noise(t,620,4400)+np.sin(TAU*(161+88*u)*t)
                    hit(i+j/speed,roll*envelope(t,.001,.014)*np.exp(-28*t),.26*u,.05,.13)
        if bar==23 and pos==0:
            bark(i,437,.56,0)
        if i==94:
            t = times(2*beat)
            hit(i,noise(t,350,7800)*(t/t[-1])**3*envelope(t,.08,.012),.31,0,.12)
        if 8<=bar<16 or 24<=bar<40:
            build = np.clip((i-32)/29,0,1)
            cutoff = 750+4400*build
            gain = .17+.074*build
            if bar>=24:
                gain = .27
            # F minor. A three-note rising answer reverses in the second
            # half, with a clipped sixteenth pickup every other bar.
            high = [(75,77,80,79),(77,72,75,77),(80,82,84,80),(79,75,72,75)][bar%4][pos]
            lead(i,65,.5,gain*.89,cutoff)
            if pos==3 and bar%2:
                lead(i+.5,high,.25,gain,cutoff)
                lead(i+.75,high-2,.25,gain*.85,cutoff)
            else:
                lead(i+.5,high,.5,gain,cutoff)
            if bar>=32 and pos in (0,2):
                lead(i+.25,72,.25,.078,3200)

    # Diffuse stereo tails, followed by a short fade on the listening copy.
    t = times(1.15)
    size = 1 << (len(mix)+len(t)-1).bit_length()
    for side in range(2):
        ir = noise(t,300,4300)*np.exp(-5*t)*envelope(t,.032,.18)
        ir /= np.linalg.norm(ir)
        mix[:,side] += np.fft.irfft(np.fft.rfft(wet[:,side],size)*np.fft.rfft(ir,size))[:len(mix)]
    return .65*np.tanh(mix[:length+RATE]*1.28)


if __name__ == '__main__':
    out = Path('build')
    out.mkdir(exist_ok=True)
    for tempo in [140,120]:
        audio = render(tempo, kick_db=-2.0 if tempo==140 else 0.0)
        if tempo==140:
            encode(out/'Undertow.mp3',audio,'libmp3lame')
        start = round(96*60/tempo*RATE)
        end = round(128*60/tempo*RATE)
        encode(out/f'Undertow-{tempo}.mp3',audio[start:end],'libmp3lame')
