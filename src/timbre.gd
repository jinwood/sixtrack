extends Node2D
## Cache short synthesized cues. Weapons share one layer per recipe and
## enemies have their own positional players so a crowd can't cut off a shot.
const RATE:=22050
const WEAPON_DB:=-2.
# Leave room for the score and warnings when a full rack stacks its phrases.
# Pickup previews skip this trim.
const PART_DB:=-6.
const NOTES:=[110.,164.81,196.,220.,261.63,329.63]
# The highest partial in these 72 cached phrases is 8 × E4 (2.64 kHz).
const PART_RATE:=12000
const PART_LENGTH:={"Delay":.75,"Chorus":.46,"Reverb":.88}
const ECHO_STEPS:=[[1.,2.],[1.,3.,4.],[.5,2.,3.,4.],[1.5,2.5,4.,5.]]
const ECHO_NOTES:=[[4,2],[2,3,4],[3,4,3,2],[4,3,2,3]]
const CHORDS:=[[2,3],[3,4],[2,4],[3,6]]
const SHIMMER:=[4,6,3,8]
const CUES:=["arc","cross","gravity","drop","nova","tap","battery","cut","reset","reach","magnet","pickup","sustain","armor","stride","slow","one","breakbeat","offbeat"]
const VOICES:=36 # Six simultaneous pitches, each with a base, an upgrade and up to three modules.
const Sim=preload("res://src/simulation.gd")
const BossMusic=preload("res://src/boss_music.gd")
const ENEMY_VOICES:=48
var enemies: Array[AudioStreamPlayer2D]=[]
var enemy_cursor:=0
var players: Array[AudioStreamPlayer]=[]
var cursor:=0
var cache: Dictionary={}
var pending: Dictionary[String,Callable]={} # Clips still to synthesize.
const FRAME_BUDGET:=3000 # Microseconds per frame while the title is up.
var last_cue: Dictionary={}
var active_stacks: Dictionary[StringName,Dictionary]={}
var parts: Dictionary[String,AudioStreamPlayer]={}
var pickup_notes: Array[Dictionary]=[]
var pickup_timer:=Timer.new()
var xp_sounds: Dictionary={"xp":[],"pickup":[],"sustain":[]}

func _ready() -> void:
	pickup_timer.wait_time=Sim.STEP*Sim.DT
	pickup_timer.one_shot=true
	pickup_timer.timeout.connect(play_pickup_note)
	add_child(pickup_timer)
	for i in VOICES:
		var a:=AudioStreamPlayer.new()
		a.bus=&"Shots"
		add_child(a)
		players.append(a)
	for key in CUES:
		if key not in xp_sounds: pending[key]=synthesize.bind([key],0)
	for i in ENEMY_VOICES:
		var a:=AudioStreamPlayer2D.new()
		a.attenuation=0. # Distance is measured from the ship, not the viewport centre.
		a.max_distance=4096.
		a.bus=&"Warnings"
		add_child(a)
		enemies.append(a)
	for key in Sim.STATS: pending[key]=synthesize.bind([key],0)
	pending["arrival"]=synthesize.bind(["arrival"],0)
	# Buckshot and Press have dedicated samples. Rattle supplies its own tails.
	for chip in ["fork","rail","vinyl","saber","lance","pluck"]:
		for slot in NOTES.size(): pending[chip+str(slot)]=synthesize.bind([chip],slot)
	for slot in NOTES.size():
		for i in 4:
			pending["install%d_%d"%[slot,i]]=synthesize.bind(["install"],slot,[2,3,4,6][i])
		# Keep the musical parts separate from the short weapon voices. A
		# rapid reclaim retriggers the part instead of piling up long tails.
		for key in Sim.SOUND_MODULES:
			var id: String=key+str(slot)
			var part:=AudioStreamPlayer.new()
			part.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
			part.bus=&"Shots"
			add_child(part)
			parts[id]=part
			for variant in 4:
				pending[id+str(variant)]=phrase.bind(key,slot,variant)

# Synthesizing every clip takes most of a second. Spread it over the title
# screen, then finish any that are left before a run starts.
func _process(_delta: float) -> void:
	var stop:=Time.get_ticks_usec()+FRAME_BUDGET
	while not pending.is_empty():
		clip(pending.keys()[0])
		if Time.get_ticks_usec()>=stop: return
	set_process(false)

func finish() -> void:
	for key: String in pending.keys(): clip(key)

func clip(key: String) -> AudioStreamWAV:
	if pending.has(key):
		cache[key]=pending[key].call()
		pending.erase(key)
	return cache[key]

func _exit_tree() -> void:
	pending.clear()
	clear_buses()

func clear_buses() -> void:
	# The mixer fades out stopped voices for one more buffer. Silence their tails too.
	for bus in active_stacks:
		var index:=AudioServer.get_bus_index(bus)
		AudioServer.set_bus_mute(index,true)
		while AudioServer.get_bus_effect_count(index)>0: AudioServer.remove_bus_effect(index,0)
	active_stacks.clear()

func stop() -> void:
	pickup_timer.stop()
	pickup_notes.clear()
	clear_buses()
	for a in players: a.stop()
	for part in parts.values(): part.stop()
	for a in enemies: a.stop()
	last_cue.clear()

func enemy(event: Dictionary, g: Sim, count: int) -> void:
	var a:=enemies[enemy_cursor]
	enemy_cursor=(enemy_cursor+1)%ENEMY_VOICES
	a.position=event.pos
	a.stream=clip("arrival" if event.arrival else event.voice)
	# Spread simultaneous unisons slightly in pitch. Keep the nearest cues readable.
	var pitch:=lerpf(1.06,.94,a.position.y/g.world_size.y)
	if event.voice=="boss":
		if event.arrival: pitch*=[.8,1.5,1.25,1.,.67,1.12][g.level-1]
		else: pitch=BossMusic.volley_pitch(g)
	elif event.arrival: pitch*=12./Sim.STATS[event.voice][0]
	a.pitch_scale=pitch
	var proximity:=1.-.6*smoothstep(45.,480.,a.position.distance_to(g.pos))
	a.volume_linear=proximity/pow(count,.72)
	a.play()

func stack_depth(index: int, processor: int, copies: int) -> float:
	AudioServer.set_bus_effect_enabled(index,processor,copies>0)
	# Build intensity for five copies, then keep varying the sound at a safe level.
	return clampf((copies-1)*.25,0.,1.)

func install(data: Dictionary) -> void:
	# Apply the entire sweep now. Space the pickup notes a sixteenth apart
	# so a dash through several diamonds plays each answering harmonic.
	var bus:=sound_bus(data)
	var total:=0
	for copies in data.stack.values(): total+=copies
	var i: int=total-data.pickups.size()
	for pickup in data.pickups:
		pickup_notes.append({"stream":clip("install%d_%d"%[data.slot,i%4]),"bus":bus,
			"slot":data.slot,"key":pickup.key,"copies":pickup.copies})
		i+=1
	if pickup_timer.is_stopped(): play_pickup_note()

func play_pickup_note() -> void:
	if pickup_notes.is_empty(): return
	var note: Dictionary=pickup_notes.pop_front()
	play(note.stream,-6.,1.,note.bus)
	play_part(note.key,note.slot,note.copies,2.)
	pickup_timer.start()

# Play the pitched accompaniment beside the processed shot. It stays clear
# even when several processors in series attenuate the original transient.
func play_part(key: String, slot: int, copies: int, gain: float) -> void:
	var id:=key+str(slot)
	var part:=parts[id]
	part.stream=clip(id+str((copies-1)%4))
	part.volume_db=gain+minf(2.,.5*(copies-1))
	part.play()

# Each pitch has its own chain. Only adjust it on pickup or after a reset.
func sound_bus(data: Dictionary) -> StringName:
	var stack: Dictionary=data.stack
	if stack.is_empty(): return &"Shots"
	var bus:=StringName("Pulse %d"%(data.slot+1))
	if active_stacks.get(bus)==stack: return bus
	var index:=AudioServer.get_bus_index(bus)
	if not active_stacks.has(bus):
		AudioServer.add_bus_effect(index,AudioEffectDelay.new())
		AudioServer.add_bus_effect(index,AudioEffectChorus.new())
		AudioServer.add_bus_effect(index,AudioEffectReverb.new())
	var echoes:=stack_depth(index,0,stack.get("Delay",0))
	var rhythm: int=(stack.get("Delay",1)-1)%4
	var delay: AudioEffectDelay=AudioServer.get_bus_effect(index,0)
	delay.dry=.9-.12*echoes
	# Sixteenth, dotted eighth, double-time and a full beat at 120 BPM.
	delay.tap1_delay_ms=[125.,125.,62.5,187.5][rhythm]
	delay.tap2_delay_ms=[250.,375.,250.,500.][rhythm]
	delay.tap1_pan=-.8
	delay.tap2_pan=.8
	delay.tap1_level_db=-5.+2.*echoes
	delay.tap2_level_db=-7.+2.*echoes
	delay.feedback_active=echoes>0.
	delay.feedback_delay_ms=[250.,375.,125.,250.][rhythm]
	delay.feedback_lowpass=4300.
	delay.feedback_level_db=-12.+5.*echoes
	var depth:=stack_depth(index,1,stack.get("Chorus",0))
	var rate: float=[.65,1.6,2.6,3.8][(stack.get("Chorus",1)-1)%4]
	var chorus: AudioEffectChorus=AudioServer.get_bus_effect(index,1)
	chorus.dry=.84-.1*depth
	chorus.wet=.64+.18*depth
	chorus.set_voice_pan(0,-.9)
	chorus.set_voice_pan(1,.9)
	chorus.set_voice_rate_hz(0,rate)
	chorus.set_voice_rate_hz(1,rate*1.33)
	chorus.set_voice_depth_ms(0,2.+3.*depth)
	chorus.set_voice_depth_ms(1,3.+4.*depth)
	var space:=stack_depth(index,2,stack.get("Reverb",0))
	var room: int=(stack.get("Reverb",1)-1)%4
	var reverb: AudioEffectReverb=AudioServer.get_bus_effect(index,2)
	reverb.dry=.86-.1*space
	reverb.wet=.25+.065*space
	reverb.room_size=.64+.24*space
	reverb.predelay_msec=[14.,48.,86.,125.][room]
	reverb.predelay_feedback=.15
	reverb.damping=[.55,.28,.48,.18][room]
	# Compensate for the extra energy in longer tails.
	AudioServer.set_bus_volume_db(index,-2.*echoes-3.5*space)
	active_stacks[bus]=stack
	AudioServer.set_bus_mute(index,false)
	return bus

func play(stream: AudioStream, gain: float, pitch:=1., bus: StringName=&"Shots") -> void:
	var a:=players[cursor]
	cursor=(cursor+1)%VOICES
	a.stream=stream
	# Web samples bypass bus effects. Only stream voices that need processing.
	a.playback_type=AudioServer.PLAYBACK_TYPE_STREAM if bus!=&"Shots" else AudioServer.PLAYBACK_TYPE_DEFAULT
	a.bus=bus
	a.volume_db=gain
	a.pitch_scale=pitch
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
	play(stream,-8.5+boost,.56 if boss else pitch)

func prepare_xp(bank: AudioStreamWAV) -> void:
	# tools/score.py bakes all three layers at each pitch for normal-speed playback.
	var pcm:=bank.data
	var size:=2*roundi(bank.mix_rate*.1)
	var offset:=0
	while offset<pcm.size():
		for key in ["xp","pickup","sustain"]:
			var tap:=AudioStreamWAV.new()
			tap.format=AudioStreamWAV.FORMAT_16_BITS
			tap.mix_rate=bank.mix_rate
			tap.data=pcm.slice(offset,offset+size)
			xp_sounds[key].append(tap)
			offset+=size
	for key in ["pickup","sustain"]: cache[key]=xp_sounds[key][0]

func cue(key: String, clock: float, xp_index:=0) -> void:
	# Simultaneous chain hits and crossings should sound like one accent.
	if clock-last_cue.get(key,-1.)<.075: return
	last_cue[key]=clock
	var gain:=-3. if key in ["offbeat","breakbeat"] else -5.
	play(xp_sounds[key][xp_index] if xp_index else clip(key),gain)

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

func rattle(samples: Dictionary, data: Dictionary) -> void:
	var sample: AudioStream=samples["shot%d01"%data.slot] if data.blade=="" else clip(data.blade+str(data.slot))
	play(sample,WEAPON_DB-10.,1.,sound_bus(data))

func shot(samples: Dictionary, mods: Array, data: Dictionary) -> void:
	var key:="shot%d%d%d"%[data.slot,data.kind,int(data.echo)]
	var overlay:=layer(data.slot,mods,data.echo,data.extra,data.lead,data.charged)
	# Buckshot and Press have louder transients than the plain Pulse.
	# Leave headroom for simultaneous repeats and their added voices.
	var gain: float=WEAPON_DB+(-3. if data.kind==0 else -5.)-1.5*data.voices.size()
	if overlay: gain-=1.5
	if "buckshot" in data.voices: gain-=2.
	var bus:=sound_bus(data)
	if data.blade!="":
		play(clip(data.blade+str(data.slot)),gain-(2. if data.echo else 0.),1.,bus)
	else:
		play(samples[key],gain,1.,bus)
	if overlay: play(overlay,gain,1.,bus)
	if data.get("pluck",false): play(clip("pluck"+str(data.slot)),-4.,1.,bus)
	for voice in data.voices:
		# Press takes the main sample when mixed with Buckshot.
		var sample: AudioStream=samples["shot%d1%d"%[data.slot,int(data.echo)]] if voice=="buckshot" else clip(voice+str(data.slot))
		play(sample,gain-2.,1.,bus)
	for effect in data.stack:
		play_part(effect,data.slot,data.stack[effect],WEAPON_DB+PART_DB-1.5*(data.stack.size()-1))

# Chord tones are harmonics of the chamber. Keep a strong centre voice so
# the rhythm and harmony survive laptop speakers and mono playback.
func phrase(key: String, slot: int, variant: int) -> AudioStreamWAV:
	var n:=roundi(PART_RATE*PART_LENGTH[key])
	var pcm:=PackedByteArray()
	pcm.resize(n*4)
	var freq: float=NOTES[slot]
	var step:=Sim.STEP*Sim.DT
	var times: Array=ECHO_STEPS[variant]
	var tap:=-1
	for i in n:
		var t:=float(i)/PART_RATE
		var p:=TAU*t*freq
		var x:=0.
		var pan:=0.
		match key:
			"Delay":
				# Answer the shot with alternating plucks on the tap rhythm.
				if tap+1<times.size() and t>=times[tap+1]*step: tap+=1
				if tap<0: continue
				var age: float=t-times[tap]*step
				var phase: float=TAU*freq*ECHO_NOTES[variant][tap]*age
				var envelope:=smoothstep(0.,.003,age)*exp(-age*19.)
				if tap+1<times.size(): envelope*=smoothstep(0.,.005,times[tap+1]*step-t)
				x=.084*envelope*(sin(phase)+.26*sin(2.*phase))
				pan=x*(.32 if tap%2==0 else -.32)
			"Chorus":
				# A bright detuned chord with a stable centre and moving edges.
				var root: float=p*CHORDS[variant][0]
				var high: float=p*CHORDS[variant][1]
				var detune:=TAU*t*(2.5+variant)
				var envelope:=smoothstep(0.,.018,t)*exp(-t*5.)
				x=envelope*(.059*sin(root)+.04*sin(high)+.021*sin(root+detune))
				pan=.022*envelope*sin(high-detune)
			"Reverb":
				# Let the bell swell into the space after the attack.
				var high: float=p*SHIMMER[variant]
				var envelope:=smoothstep(.025,.16,t)*exp(-maxf(0.,t-.16)*4.6)
				x=envelope*(.05*sin(high+.6*sin(27.*t))+.025*sin(2.*p))
				pan=.016*envelope*sin(high*1.005)
		var level:=32767.*minf(1.,(n-i-1)/(.02*PART_RATE))
		pcm.encode_s16(i*4,roundi((x+pan)*level))
		pcm.encode_s16(i*4+2,roundi((x-pan)*level))
	return stereo_clip(pcm,PART_RATE)

func synthesize(recipe: Array, slot: int, harmonic:=2) -> AudioStreamWAV:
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
				"install":
					x+=.12*tone*sin(p)+.12*exp(-absf(t-.075)*32.)*sin(harmonic*p)
				"saber":
					var slice:=sin(PI*i/n)*exp(-t*9.)
					x+=.14*tone*sin(p)+.13*slice*sin(4.*p+42.*sweep)
					x+=.04*slice*noise.randf_range(-1.,1.)
					pan+=x*(2.*i/n-1.)*.7
				"lance":
					x+=.16*tone*sin(p-16.*sweep)+.09*snap*sin(7.*p)
					x+=.06*exp(-t*12.)*sin(3.*p)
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
				"pluck":
					# A short pick attack on the same pitch as the replayed chamber.
					x+=.10*snap*sin(8.*p+2.*sweep)+.085*tone*(sin(2.*p)+.65*sin(3.*p))
				"fork":
					x+=.06*tone*(sin(1.985*p)+sin(2.015*p))
					pan+=.045*tone*(sin(1.985*p)-sin(2.015*p))
				"rail": x+=.085*tone*sin(p*4.+3.*sin(p*3.)*snap)+.04*snap*sin(9.*p)
				"vinyl": x+=.11*sin(p+.64*sin(42.*t))*sin(PI*i/n)*exp(-8.*t)
				"breakbeat": x+=.15*exp(-t*13.)*tanh(1.6*sin(.5*p+13.*sweep)+.5*sin(p))
				"boss":
					x+=.073*tone*tanh(1.6*sin(p+9.*sweep)+.55*sin(3.*p))
					x+=.045*exp(-t*12.)*sin(2.*p+.55*snap*sin(4.*p))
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
	return stereo_clip(pcm)

func stereo_clip(pcm: PackedByteArray, rate:=RATE) -> AudioStreamWAV:
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.stereo=true
	stream.mix_rate=rate
	stream.data=pcm
	return stream
