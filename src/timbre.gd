extends Node2D
## Cache short synthesized cues. Weapons share one layer per recipe and
## enemies have their own positional players so a crowd can't cut off a shot.
const RATE:=22050
const NOTES:=[110.,164.81,196.,220.,261.63,329.63]
const CUES:=["arc","cross","gravity","drop","nova","tap","battery","cut","reset","reach","magnet","pickup","sustain","armor","stride","slow","one","breakbeat","offbeat"]
const VOICES:=36 # Six simultaneous pitches, each with a base, an upgrade and up to three modules.
const Sim=preload("res://src/simulation.gd")
const ENEMY_VOICES:=48
var enemies: Array[AudioStreamPlayer2D]=[]
var enemy_cursor:=0
var players: Array[AudioStreamPlayer]=[]
var cursor:=0
var cache: Dictionary={}
var last_cue: Dictionary={}
var xp_sounds: Dictionary={"xp":[],"pickup":[],"sustain":[]}

func _ready() -> void:
	for i in VOICES:
		var a:=AudioStreamPlayer.new()
		add_child(a)
		players.append(a)
	for key in CUES:
		if key not in xp_sounds: cache[key]=synthesize([key],0)
	for i in ENEMY_VOICES:
		var a:=AudioStreamPlayer2D.new()
		a.attenuation=0. # Distance is measured from the ship, not the viewport centre.
		a.max_distance=4096.
		add_child(a)
		enemies.append(a)
	for key in Sim.STATS: cache[key]=synthesize([key],0)
	cache["arrival"]=synthesize(["arrival"],0)
	# Buckshot and Press have dedicated samples. Rattle supplies its own tails.
	for chip in ["fork","rail","vinyl"]:
		for slot in NOTES.size(): cache[chip+str(slot)]=synthesize([chip],slot)

func stop() -> void:
	for a in players: a.stop()
	for a in enemies: a.stop()
	last_cue.clear()

func enemy(event: Dictionary, g: Sim, count: int) -> void:
	var a:=enemies[enemy_cursor]
	enemy_cursor=(enemy_cursor+1)%ENEMY_VOICES
	a.position=event.pos
	a.stream=cache["arrival" if event.arrival else event.voice]
	# Spread simultaneous unisons slightly in pitch. Keep the nearest cues readable.
	var pitch:=lerpf(1.06,.94,a.position.y/g.world_size.y)
	if event.voice=="boss": pitch*=[.8,1.5,1.25,1.,.67,1.12][g.level-1]
	elif event.arrival: pitch*=12./Sim.STATS[event.voice][0]
	a.pitch_scale=pitch
	var proximity:=1.-.6*smoothstep(45.,480.,a.position.distance_to(g.pos))
	a.volume_linear=proximity/pow(count,.72)
	a.play()

func play(stream: AudioStream, gain: float, pitch:=1.) -> void:
	var a:=players[cursor]
	cursor=(cursor+1)%VOICES
	a.volume_db=gain
	a.pitch_scale=pitch
	a.stream=stream
	a.play()

func shatter(stream: AudioStream, largest: Sim.Actor, count: int, streak: int, clock: float) -> void:
	# A volley shares one impact. Let the boss cut through even on a chain hit.
	var boss:=largest.kind=="boss"
	if not boss and clock-last_cue.get("kill",-1.)<.03: return
	last_cue["kill"]=clock
	var pitch:=clampf(12./largest.radius,.75,1.18)
	var semitones:=remap(streak,1.,8.,0.,2.)
	pitch*=pow(2.,semitones/12.)
	var boost:=4.5 if boss else minf(3.,count-1)
	play(stream,-6.+boost,.56 if boss else pitch)

func prepare_xp(bank: AudioStreamWAV) -> void:
	# tools/score.py bakes all three layers at each pitch for normal-speed playback.
	var pcm:=bank.data
	var lengths:={"xp":.212,"pickup":.22,"sustain":.22}
	var offset:=0
	while offset<pcm.size():
		for key in lengths:
			var size:=2*roundi(bank.mix_rate*lengths[key])
			var clip:=AudioStreamWAV.new()
			clip.format=AudioStreamWAV.FORMAT_16_BITS
			clip.mix_rate=bank.mix_rate
			clip.data=pcm.slice(offset,offset+size)
			xp_sounds[key].append(clip)
			offset+=size
	for key in ["pickup","sustain"]: cache[key]=xp_sounds[key][0]

func cue(key: String, clock: float, xp_index:=0) -> void:
	# Simultaneous chain hits and crossings should sound like one accent.
	if clock-last_cue.get(key,-1.)<.075: return
	last_cue[key]=clock
	play(xp_sounds[key][xp_index] if xp_index else cache[key],-5.)

func layer(slot: int, mods: Array, echo: bool, extra: bool, lead: bool, charged: bool) -> AudioStreamWAV:
	var recipe: Array[String]=[]
	if echo:
		if "heavy" in mods: recipe.append("heavy")
		if "spread" in mods: recipe.append("spread")
		if extra: recipe.append("double")
	else:
		for key in ["auto","stable","bore"]:
			if key in mods: recipe.append(key)
		if lead: recipe.append("lead")
		if charged and "battery" in mods: recipe.append("battery")
	if recipe.is_empty(): return null
	var id:=str(slot)+"/"+",".join(recipe)
	if not cache.has(id): cache[id]=synthesize(recipe,slot)
	return cache[id]

# Pay the synthesis cost at the choice screen, never on a crowded downbeat.
# The player can lead with any loaded chamber.
func prepare(mods: Array) -> void:
	for slot in NOTES.size():
		for lead in [false,true]:
			if lead and "lead" not in mods: continue
			layer(slot,mods,false,false,lead,false)
			if "battery" in mods: layer(slot,mods,false,false,lead,true)
		layer(slot,mods,true,false,false,false)
		if "double" in mods: layer(slot,mods,true,true,false,false)

func shot(samples: Dictionary, mods: Array, data: Dictionary) -> void:
	var key:="shot%d%d%d"%[data.slot,data.kind,int(data.echo)]
	var overlay:=layer(data.slot,mods,data.echo,data.extra,data.lead,data.charged)
	var gain: float=-3.-data.voices.size()
	if overlay: gain-=1.5
	if "buckshot" in data.voices: gain-=2.
	play(samples[key],gain)
	if overlay: play(overlay,gain)
	for voice in data.voices:
		# Press takes the main sample when mixed with Buckshot.
		if voice=="buckshot": play(samples["shot%d1%d"%[data.slot,int(data.echo)]],gain)
		else: play(cache[voice+str(data.slot)],gain)

func synthesize(recipe: Array, slot: int) -> AudioStreamWAV:
	var n:=int(.22*RATE)
	var pcm:=PackedByteArray()
	pcm.resize(n*4)
	var freq: float=NOTES[slot]
	var gain:=1./sqrt(recipe.size())
	var noise:=RandomNumberGenerator.new()
	noise.seed=slot+101
	for i in n:
		var t:=float(i)/RATE
		var p:=TAU*t*freq
		var snap:=exp(-t*46.)
		var tone:=exp(-t*17.)
		var sweep:=1.-exp(-t*62.)
		var x:=0.
		var pan:=0.
		for key in recipe:
			match key:
				"arrival":
					# Rising pair of partials, then a soft latch at the top.
					x+=.055*sin(PI*i/n)*(sin(p*(2.+10.*t))+.37*sin(p*(3.+15.*t)))
					x+=.034*exp(-absf(t-.178)*105.)*sin(8.*p)
				"bug": x+=.045*snap*sin(7.*p+3.*sweep)+.013*snap*noise.randf_range(-1.,1.)
				"dart": x+=.042*snap*sin(13.*p-11.*sweep)
				"tank": x+=.075*tone*sin(p+6.*sweep)+.024*snap*sin(3.*p)
				"gun": x+=.038*snap*(sin(4.*p)+.64*sin(9.3*p))
				"flanker": x+=.044*tone*sin(3.*p+13.*sweep)*cos(1.5*p)
				"shield": x+=.034*tone*(sin(6.*p)+.56*sin(10.6*p))
				"amp": x+=.047*tone*sin(2.*p+1.8*sin(2.*p))
				"shifter": x+=.058*tone*sin(5.*p+4.*sweep)*cos(2.*p)
				"one": x+=.09*tone*(sin(8.*p)+.5*sin(12.*p))
				"offbeat": x+=.074*snap*(sin(11.*p)+sin(15.*p))+.04*tone*sin(6.*p)
				"fork":
					x+=.06*tone*(sin(1.985*p)+sin(2.015*p))
					pan+=.045*tone*(sin(1.985*p)-sin(2.015*p))
				"rail": x+=.085*tone*sin(p*4.+3.*sin(p*3.)*snap)+.04*snap*sin(9.*p)
				"vinyl": x+=.11*sin(p+.64*sin(42.*t))*sin(PI*i/n)*exp(-8.*t)
				"breakbeat": x+=.15*exp(-t*13.)*tanh(1.6*sin(.5*p+13.*sweep)+.5*sin(p))
				"boss": x+=.082*tone*tanh(1.6*sin(p+9.*sweep)+.55*sin(3.*p))
				"heavy": x+=.058*tone*tanh(2.6*sin(p+7.*sweep)+sin(2.*p))
				"spread":
					var l:=sin(3.*p+14.*sweep)
					var r:=sin(4.*p+26.*sweep)
					x+=.034*tone*(l+r)
					pan+=.018*tone*(l-r)
				"double": x+=.062*snap*sin(6.*p+.6*sin(3.*p))
				"auto": x+=.07*exp(-absf(t-.065)*140.)*(sin(8.*p)+.45*noise.randf_range(-1.,1.))
				"stable": x+=.052*snap*sin(2.*p+4.*sweep)
				"bore":
					x+=.055*tone*sin(2.*p+9.*sweep)
					pan+=.064*snap*noise.randf_range(-1.,1.)
				"lead": x+=.09*snap*sin(p+18.*sweep)+.048*tone*sin(3.*p)
				"battery": x+=.038*tone*sin(4.*p+2.*sin(p))+.025*sin(6.*p)*sin(PI*i/n)
				"arc": x+=.06*tone*sin(12.*p+5.*sin(5.1*p)+noise.randf_range(-1.,1.))
				"cross": x+=.09*snap*(sin(p+14.*sweep)+.5*noise.randf_range(-1.,1.))
				"gravity": x+=.046*sin(p*(1.+21.*t))*sin(PI*minf(1.,t/.125))
				"drop": x+=.11*sin(.5*p+9.*sweep)*exp(-t*10.)
				"nova": x+=.08*sin(p+28.*sweep)*exp(-absf(t-.046)*26.)
				"tap": x+=.047*sin((6. if t<.08 else 8.)*p)*absf(sin(PI*t/.08))*exp(-t*6.)
				"cut": x+=.054*sin(6.*p+35.*sweep)*tone
				"reach": x+=.038*sin(p*(1.+12.*t))*sin(PI*i/n)
				"reset": x+=.045*sin(6.*p)*exp(-absf(t-.028)*55.)
				"stride": x+=.045*tone*sin(2.*p+12.*sweep)
				"magnet": x+=.049*tone*sin(4.*p-8.*sweep)
				"armor": x+=.066*tone*sin(p+1.8*sin(3.5*p))
				"slow": x+=.045*sin(p*(3.-8.*t))*sin(PI*i/n)
		var level:=32767.*gain*minf(1.,minf(i/30.,(n-i-1)/280.))
		pcm.encode_s16(i*4,roundi((x+pan)*level))
		pcm.encode_s16(i*4+2,roundi((x-pan)*level))
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.stereo=true
	stream.mix_rate=RATE
	stream.data=pcm
	return stream
