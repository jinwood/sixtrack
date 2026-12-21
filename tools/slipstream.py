"""Slipstream. A 140 BPM percussion-led finale sketch for listening only."""
from pathlib import Path
import numpy as np
from score import RATE, TAU, band, encode, envelope, phase, times

BEAT = 60/140
BAR = 4*BEAT
BARS = 32


def frame(beats):
    return round(beats*BEAT*RATE)


def render():
    rng = np.random.default_rng(426)
    mix = np.zeros((frame(4*BARS)+2*RATE, 2))

    def place(at, sound, gain, pan=0):
        start = frame(at)
        mix[start:start+len(sound)] += gain*sound[:,None]*np.sqrt([1-pan,1+pan])

    def dust(t, low, high):
        return band(rng.normal(size=len(t)),low,high)

    # Long kick with a short pitched knock. A silent last sixteenth
    # keeps the return sharp, without an offbeat sub filling the gap.
    t = times(.755*BEAT)
    p = TAU*(51*t-3.07*np.exp(-27*t)-.48*np.exp(-362*t))
    click = dust(t,750,4700)*np.exp(-102*t)
    body = np.sin(p)+.2*np.sin(2*p+.6)*np.exp(-21*t)
    kick = np.tanh(1.85*body+.58*click)*np.exp(-5.45*t)*envelope(t,.0004,.029)
    kick_gain = 1.23*10**(-2/20)

    def sweep(at, beats, gain, reverse=False):
        t = times(beats*BEAT)
        u = t/t[-1]
        # Move a narrow resonance through a rough, breath-like carrier.
        freq = 310+1480*(1-u if reverse else u)**2
        q = TAU*np.cumsum(freq)/RATE
        x = np.sin(q+1.36*np.sin(phase(t,38)))+.52*dust(t,520,2800)
        x *= np.sin(np.pi*u)**1.4
        for j in range(4):
            place(at+j*.75,x,gain*.42**j,(-1)**j*.64)

    def strike(at, level):
        t = times(.54)
        shell = np.sin(TAU*(201*t-1.8*np.exp(-48*t)))
        grit = dust(t,470,5400)
        x = np.tanh(1.4*shell+grit)*np.exp(-17*t)+.55*grit*np.exp(-7*t)
        x *= envelope(t,.0008,.045)
        for j in range(4):
            place(at+j*.5,x,level*.38**j,(-1)**j*.3)

    # One continuous resonator across all bars. The moving delay makes
    # the narrow peaks drift while the sixteenth gates stay on the grid.
    t = np.arange(frame(4*BARS))/RATE
    beats = t/BEAT
    b = beats/4
    f = np.fft.rfftfreq(len(t),1/RATE)
    curve = 1/(1+((f-854)/158)**2)+.21/(1+((f-1560)/320)**2)
    curve *= np.minimum(1,(f/620)**4)
    air = np.fft.irfft(np.fft.rfft(rng.normal(size=len(t)))*curve,n=len(t))
    air /= np.std(air)
    drift = .020+.0018*np.sin(TAU*b/8)+.0004*np.sin(TAU*b/3)
    comb = air.copy()
    for tap in range(1,5):
        comb += .78**tap*np.interp(t-tap*drift,t,air,left=0)
    comb /= np.std(comb)
    u = beats*4%1
    gate = .35+.65*(1-np.exp(-35*u))*np.exp(-2.3*u)
    movement = np.interp(b,[0,4,8,13,16,18,20,21,23,24,28,31,32],
                         [1,1,.95,1.14,.92,.65,1.18,.4,1.35,1,1.1,1,0])
    for side in [-1,1]:
        wide = np.interp(t-.012-side*.004,t,comb,left=0)
        x = (comb+.52*wide)*gate*movement*envelope(t,.006,.09)
        place(0,x,.062,.98*side)

    for i in range(BARS*4):
        bar, pos = divmod(i,4)
        fill = bar in (7,15,31) and pos>=2
        broken = 16<=bar<24
        if not fill and (not broken or (bar<20 and pos%2==0)):
            place(i,kick,kick_gain)
        if fill:
            strike(i,.49 if pos==2 else .32)
            sweep(i+.36,.54,.23,pos==3)
            continue
        if bar in (8,16,24) and pos==0:
            sweep(i,1.5,.17,True)
        # Let the previous chord recede, then bring it back as a short
        # percussive response rather than a sustained upper melody.
        if bar<6 or 8<=bar<16 or 24<=bar:
            t = times(.42*BEAT)
            note = 65 if bar<6 else [53,53,60,56][pos]
            p = phase(t,note)
            x = (np.sin(p)+.29*np.sin(2*p))*envelope(t,.007,.048)*np.exp(-9*t)
            gain = .092*np.exp(-i/6) if bar<6 else .113
            place(i,x,gain)
            place(i+.5,x,.52*gain,.35)
        if broken:
            if pos==0:
                sweep(i,3.8 if bar<20 else 1.9,.18,bar%2==0)
            if bar>=20:
                for j in range(2 if bar<22 else 4):
                    at = i+j/(2 if bar<22 else 4)
                    if at<95:
                        strike(at,.06+.17*(at-80)/15)
            continue
        for j in range(4):
            t = times(.109)
            hat = dust(t,1450,6100)+.21*dust(t,5300,11000)
            x = hat*envelope(t,.0006,.011)*np.exp(-t*(23 if j==2 else 41))
            amp = [.032,.065,.089,.061][j]
            place(i+j/4,x,amp*(1.48 if bar>=8 else 1),.32*(-1)**j)
        if bar>=8 and pos%2:
            strike(i,.105 if bar<24 else .15)
        if bar>=24 and pos in (0,2):
            sweep(i+.5,.48,.116,pos==2)
    return .68*np.tanh(1.3*mix)


if __name__ == '__main__':
    out = Path('build')
    out.mkdir(exist_ok=True)
    song = render()
    encode(out/'Slipstream.mp3',song,'libmp3lame')
    encode(out/'Slipstream-groove.mp3',song[:frame(32)],'libmp3lame')
