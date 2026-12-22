extends RefCounted
## Renders the short cues that src/timbre.gd plays. A recipe mixes one or more
## voices into a single clip at a chamber's pitch.
const RATE:=22050
const LENGTH:=int(.22*RATE)
const NOTES:=[110.,164.81,196.,220.,261.63,329.63]

# One sample's worth of input and output, shared by every voice in the recipe.
class Wave:
	const n:=LENGTH
	var i:=0
	var t:=0. # Seconds.
	var p:=0. # Phase at the chamber's pitch.
	# Envelopes. A quick click, a longer note and a rise for pitch bends.
	var snap:=0.
	var tone:=0.
	var sweep:=0.
	# Voices add to these. Pan is half the difference between the channels.
	var x:=0.
	var pan:=0.
	var noise:=RandomNumberGenerator.new()

	func hiss() -> float:
		return noise.randf_range(-1.,1.)

# Every clip shares the same envelopes, whatever its pitch.
static var snaps:=curve(func(i: int) -> float: return exp(-float(i)/RATE*46.))
static var tones:=curve(func(i: int) -> float: return exp(-float(i)/RATE*17.))
static var sweeps:=curve(func(i: int) -> float: return 1.-exp(-float(i)/RATE*62.))
static var fades:=curve(func(i: int) -> float: return minf(1.,minf(i/30.,(LENGTH-i-1)/280.)))

static func curve(shape: Callable) -> PackedFloat64Array:
	var result:=PackedFloat64Array()
	result.resize(LENGTH)
	for i in LENGTH: result[i]=shape.call(i)
	return result

# Look a voice up once per clip. Matching its name on every sample took up to
# five times as long as the synthesis.
static var voices: Dictionary[String,Callable]={
	"install": func(w: Wave) -> void: w.x+=.12*w.tone*sin(w.p)+.12*exp(-absf(w.t-.075)*32.)*sin(2.*w.p),
	"saber": func(w: Wave) -> void:
		var slice:=sin(PI*w.i/w.n)*exp(-w.t*9.)
		w.x+=.14*w.tone*sin(w.p)+.13*slice*sin(4.*w.p+42.*w.sweep)
		w.x+=.04*slice*w.hiss()
		w.pan+=w.x*(2.*w.i/w.n-1.)*.7,
	"lance": func(w: Wave) -> void:
		w.x+=.16*w.tone*sin(w.p-16.*w.sweep)+.09*w.snap*sin(7.*w.p)
		w.x+=.06*exp(-w.t*12.)*sin(3.*w.p),
	"arrival": func(w: Wave) -> void:
		# Rising pair of partials, then a soft latch at the top.
		w.x+=.055*sin(PI*w.i/w.n)*(sin(w.p*(2.+10.*w.t))+.37*sin(w.p*(3.+15.*w.t)))
		w.x+=.034*exp(-absf(w.t-.178)*105.)*sin(8.*w.p),
	"bug": func(w: Wave) -> void: w.x+=.045*w.snap*sin(7.*w.p+3.*w.sweep)+.013*w.snap*w.hiss(),
	"dart": func(w: Wave) -> void: w.x+=.042*w.snap*sin(13.*w.p-11.*w.sweep),
	"tank": func(w: Wave) -> void: w.x+=.075*w.tone*sin(w.p+6.*w.sweep)+.024*w.snap*sin(3.*w.p),
	"gun": func(w: Wave) -> void: w.x+=.038*w.snap*(sin(4.*w.p)+.64*sin(9.3*w.p)),
	"flanker": func(w: Wave) -> void: w.x+=.044*w.tone*sin(3.*w.p+13.*w.sweep)*cos(1.5*w.p),
	"shield": func(w: Wave) -> void: w.x+=.034*w.tone*(sin(6.*w.p)+.56*sin(10.6*w.p)),
	"amp": func(w: Wave) -> void: w.x+=.047*w.tone*sin(2.*w.p+1.8*sin(2.*w.p)),
	"shifter": func(w: Wave) -> void: w.x+=.058*w.tone*sin(5.*w.p+4.*w.sweep)*cos(2.*w.p),
	"one": func(w: Wave) -> void: w.x+=.09*w.tone*(sin(8.*w.p)+.5*sin(12.*w.p)),
	"offbeat": func(w: Wave) -> void: w.x+=.074*w.snap*(sin(11.*w.p)+sin(15.*w.p))+.04*w.tone*sin(6.*w.p),
	"pluck": func(w: Wave) -> void:
		# A short pick attack on the same pitch as the replayed chamber.
		w.x+=.10*w.snap*sin(8.*w.p+2.*w.sweep)+.085*w.tone*(sin(2.*w.p)+.65*sin(3.*w.p)),
	"fork": func(w: Wave) -> void:
		w.x+=.06*w.tone*(sin(1.985*w.p)+sin(2.015*w.p))
		w.pan+=.045*w.tone*(sin(1.985*w.p)-sin(2.015*w.p)),
	"rail": func(w: Wave) -> void: w.x+=.085*w.tone*sin(w.p*4.+3.*sin(w.p*3.)*w.snap)+.04*w.snap*sin(9.*w.p),
	"vinyl": func(w: Wave) -> void: w.x+=.11*sin(w.p+.64*sin(42.*w.t))*sin(PI*w.i/w.n)*exp(-8.*w.t),
	"breakbeat": func(w: Wave) -> void: w.x+=.15*exp(-w.t*13.)*tanh(1.6*sin(.5*w.p+13.*w.sweep)+.5*sin(w.p)),
	"boss": func(w: Wave) -> void:
		w.x+=.073*w.tone*tanh(1.6*sin(w.p+9.*w.sweep)+.55*sin(3.*w.p))
		w.x+=.045*exp(-w.t*12.)*sin(2.*w.p+.55*w.snap*sin(4.*w.p)),
	"heavy": func(w: Wave) -> void: w.x+=.058*w.tone*tanh(2.6*sin(w.p+7.*w.sweep)+sin(2.*w.p)),
	"spread": func(w: Wave) -> void:
		var l:=sin(3.*w.p+14.*w.sweep)
		var r:=sin(4.*w.p+26.*w.sweep)
		w.x+=.034*w.tone*(l+r)
		w.pan+=.018*w.tone*(l-r),
	"double": func(w: Wave) -> void: w.x+=.062*w.snap*sin(6.*w.p+.6*sin(3.*w.p)),
	"auto": func(w: Wave) -> void: w.x+=.07*exp(-absf(w.t-.065)*140.)*(sin(8.*w.p)+.45*w.hiss()),
	"stable": func(w: Wave) -> void: w.x+=.052*w.snap*sin(2.*w.p+4.*w.sweep),
	"bore": func(w: Wave) -> void:
		w.x+=.055*w.tone*sin(2.*w.p+9.*w.sweep)
		w.pan+=.064*w.snap*w.hiss(),
	"lead": func(w: Wave) -> void: w.x+=.09*w.snap*sin(w.p+18.*w.sweep)+.048*w.tone*sin(3.*w.p),
	"battery": func(w: Wave) -> void: w.x+=.038*w.tone*sin(4.*w.p+2.*sin(w.p))+.025*sin(6.*w.p)*sin(PI*w.i/w.n),
	"arc": func(w: Wave) -> void: w.x+=.06*w.tone*sin(12.*w.p+5.*sin(5.1*w.p)+w.hiss()),
	"cross": func(w: Wave) -> void: w.x+=.09*w.snap*(sin(w.p+14.*w.sweep)+.5*w.hiss()),
	"gravity": func(w: Wave) -> void: w.x+=.046*sin(w.p*(1.+21.*w.t))*sin(PI*minf(1.,w.t/.125)),
	"drop": func(w: Wave) -> void: w.x+=.11*sin(.5*w.p+9.*w.sweep)*exp(-w.t*10.),
	"nova": func(w: Wave) -> void: w.x+=.08*sin(w.p+28.*w.sweep)*exp(-absf(w.t-.046)*26.),
	"tap": func(w: Wave) -> void: w.x+=.047*sin((6. if w.t<.08 else 8.)*w.p)*absf(sin(PI*w.t/.08))*exp(-w.t*6.),
	"cut": func(w: Wave) -> void: w.x+=.054*sin(6.*w.p+35.*w.sweep)*w.tone,
	"reach": func(w: Wave) -> void: w.x+=.038*sin(w.p*(1.+12.*w.t))*sin(PI*w.i/w.n),
	"reset": func(w: Wave) -> void: w.x+=.045*sin(6.*w.p)*exp(-absf(w.t-.028)*55.),
	"stride": func(w: Wave) -> void: w.x+=.045*w.tone*sin(2.*w.p+12.*w.sweep),
	"magnet": func(w: Wave) -> void: w.x+=.049*w.tone*sin(4.*w.p-8.*w.sweep),
	"armor": func(w: Wave) -> void: w.x+=.066*w.tone*sin(w.p+1.8*sin(3.5*w.p)),
	"slow": func(w: Wave) -> void: w.x+=.045*sin(w.p*(3.-8.*w.t))*sin(PI*w.i/w.n),
}

static func render(recipe: Array, slot: int) -> AudioStreamWAV:
	var parts: Array[Callable]=[]
	for key: String in recipe: parts.append(voices[key])
	var pcm:=PackedByteArray()
	pcm.resize(LENGTH*4)
	var freq: float=NOTES[slot]
	var gain:=32767./sqrt(recipe.size())
	var w:=Wave.new()
	w.noise.seed=slot+101
	for i in LENGTH:
		var t:=float(i)/RATE
		w.i=i
		w.t=t
		w.p=TAU*t*freq
		w.snap=snaps[i]
		w.tone=tones[i]
		w.sweep=sweeps[i]
		w.x=0.
		w.pan=0.
		for voice in parts: voice.call(w)
		var level:=gain*fades[i]
		pcm.encode_s16(i*4,roundi((w.x+w.pan)*level))
		pcm.encode_s16(i*4+2,roundi((w.x-w.pan)*level))
	return stereo_clip(pcm)

static func stereo_clip(pcm: PackedByteArray, rate:=RATE) -> AudioStreamWAV:
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.stereo=true
	stream.mix_rate=rate
	stream.data=pcm
	return stream
