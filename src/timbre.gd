extends Node2D
## Cache and play the short cues from src/synth.gd. Weapons share one layer per recipe and
## enemies have their own positional players so a crowd can't cut off a shot.
const WEAPON_DB:=-2.
# tools/sound_mods.py bakes each bank as fixed-length clips, ordered by chamber.
const MOD_LENGTH:=.6
const MOD_CLIPS:={"Swell":4,"Ratchet":1,"Slide":1,"Chord":5}
# Chord keeps the shot and adds the other loops around it.
const CHORD_DB:=4.
const CUES:=["arc","cross","gravity","drop","nova","tap","battery","cut","reset","reach","magnet","pickup","sustain","armor","stride","slow","one","breakbeat","offbeat"]
const VOICES:=48 # Six simultaneous pitches, each with a base, an upgrade, a pluck, up to three chips and two chord notes.
const Sim=preload("res://src/simulation.gd")
const BossMusic=preload("res://src/boss_music.gd")
const Synth=preload("res://src/synth.gd")
const ENEMY_VOICES:=48
var enemies: Array[AudioStreamPlayer2D]=[]
var enemy_cursor:=0
var players: Array[AudioStreamPlayer]=[]
var cursor:=0
var cache: Dictionary={}
var pending: Dictionary[String,Callable]={} # Clips still to synthesize.
const FRAME_BUDGET:=3000 # Microseconds per frame on the title and card screens.
var guesses: Array[String]=[] # Layers queued for cards the player may not pick.
var last_cue: Dictionary={}
var shots: Dictionary={} # The controller's samples, by file name.
var xp_sounds: Dictionary={"xp":[],"pickup":[],"sustain":[]}

func _ready() -> void:
	for i in VOICES:
		var a:=AudioStreamPlayer.new()
		a.bus=&"Shots"
		add_child(a)
		players.append(a)
	for key in CUES:
		if key not in xp_sounds: pending[key]=Synth.render.bind([key],0)
	for i in ENEMY_VOICES:
		var a:=AudioStreamPlayer2D.new()
		a.attenuation=0. # Distance is measured from the ship, not the viewport centre.
		a.max_distance=4096.
		a.bus=&"Warnings"
		add_child(a)
		enemies.append(a)
	for key in Sim.STATS: pending[key]=Synth.render.bind([key],0)
	pending["arrival"]=Synth.render.bind(["arrival"],0)
	# Buckshot and Press have dedicated samples. Rattle supplies its own tails.
	for chip in ["fork","rail","vinyl","saber","lance","pluck"]:
		for slot in Synth.NOTES.size(): pending[chip+str(slot)]=Synth.render.bind([chip],slot)
	for slot in Synth.NOTES.size():
		pending["install"+str(slot)]=Synth.render.bind(["install"],slot)

# Synthesizing every clip would hold up the title. Spread it over several
# frames, then finish any that are left before a run starts.
func _process(_delta: float) -> void:
	var deadline:=Time.get_ticks_usec()+FRAME_BUDGET
	while not pending.is_empty():
		clip(pending.keys()[0])
		if Time.get_ticks_usec()>=deadline: return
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

func stop() -> void:
	for a in players: a.stop()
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

func prepare_mods(samples: Dictionary) -> void:
	shots=samples
	for key: String in MOD_CLIPS:
		var bank: AudioStreamWAV=samples["mod_"+key.to_lower()]
		var size:=4*roundi(bank.mix_rate*MOD_LENGTH)
		for i in bank.data.size()/size:
			cache["%s%d_%d"%[key,i/MOD_CLIPS[key],i%MOD_CLIPS[key]]]=Synth.stereo_clip(bank.data.slice(i*size,(i+1)*size),bank.mix_rate)

# Chord joins the pitches still looping. The others replace the plain repeat.
func play_mod(key: String, slot: int, swell: int, chord: Array, gain: float) -> void:
	if key=="Chord":
		for other in chord: play(cache["Chord%d_%d"%[slot,posmod(other-slot,6)-1]],gain)
	else:
		play(cache["%s%d_%d"%[key,slot,swell-1 if key=="Swell" else 0]],gain)

func install(data: Dictionary) -> void:
	# Play the module on its new pitch, as a repeat will sound.
	play(clip("install"+str(data.slot)),-6.)
	if data.mod=="Chord": play(shots["shot%d01"%data.slot],WEAPON_DB-3.+CHORD_DB)
	play_mod(data.mod,data.slot,3,[(data.slot+1)%6,(data.slot+2)%6],WEAPON_DB-3.)

func play(stream: AudioStream, gain: float, pitch:=1.) -> void:
	var a:=players[cursor]
	cursor=(cursor+1)%VOICES
	a.stream=stream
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

# Every upgrade that colours a strike shares one clip. Queue it and return its
# key, or an empty string for a plain strike.
func request(slot: int, mods: Array, echo: bool, extra: bool, lead: bool, charged: bool) -> String:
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
	if recipe.is_empty(): return ""
	var id:=str(slot)+"/"+",".join(recipe)
	if not cache.has(id) and not pending.has(id): pending[id]=Synth.render.bind(recipe,slot)
	return id

# Null for a plain strike.
func layer(slot: int, mods: Array, echo: bool, extra: bool, lead: bool, charged: bool) -> AudioStreamWAV:
	var id:=request(slot,mods,echo,extra,lead,charged)
	return clip(id) if id!="" else null

# Every layer a build can play. The player can lead with any loaded chamber.
func layers(mods: Array) -> Array[String]:
	var ids: Array[String]=[]
	for slot in Synth.NOTES.size():
		for lead in [false,true]:
			if lead and "lead" not in mods: continue
			ids.append(request(slot,mods,false,false,lead,false))
			if "battery" in mods: ids.append(request(slot,mods,false,false,lead,true))
		ids.append(request(slot,mods,true,false,false,false))
		if "double" in mods: ids.append(request(slot,mods,true,true,false,false))
	return ids.filter(func(id: String) -> bool: return id!="")

# Work through a possible build while the player reads the cards.
func anticipate(mods: Array) -> void:
	guesses.append_array(layers(mods))
	set_process(true)

# Pay any remaining cost as the card is picked, never on a crowded downbeat.
func prepare(mods: Array) -> void:
	for id in layers(mods): clip(id)
	for id in guesses: pending.erase(id)
	guesses.clear()

func rattle(data: Dictionary) -> void:
	var sample: AudioStream=shots["shot%d01"%data.slot] if data.blade=="" else clip(data.blade+str(data.slot))
	play(sample,WEAPON_DB-10.)

func shot(mods: Array, data: Dictionary) -> void:
	var key:="shot%d%d%d"%[data.slot,data.kind,int(data.echo)]
	var overlay:=layer(data.slot,mods,data.echo,data.extra,data.lead,data.charged)
	# Buckshot and Press have louder transients than the plain Pulse.
	# Leave headroom for simultaneous repeats and their added voices.
	var gain: float=WEAPON_DB+(-3. if data.kind==0 else -5.)-1.5*data.voices.size()
	if overlay: gain-=1.5
	if "buckshot" in data.voices: gain-=2.
	var base: AudioStream=clip(data.blade+str(data.slot)) if data.blade!="" else shots[key]
	var plain: bool=data.blade=="" and data.kind==0
	var level:=gain-(2. if data.blade!="" and data.echo else 0.)
	# Blades and Press are much louder than Pulse. The weapon steps back on a
	# modified repeat so the module leads, and still sounds like itself.
	var heavy: bool=data.blade!="" or data.kind==2
	var chips:=gain-2.
	if data.mod=="": play(base,level)
	else:
		chips-=8.
		if data.mod=="Chord": play(base,level+(1. if heavy else CHORD_DB))
		elif not plain: play(base,level-(10. if heavy else 4.))
		var lift:=0.
		if data.mod=="Chord": lift=4. if heavy else 1.
		elif data.blade!="": lift=3.
		play_mod(data.mod,data.slot,data.swell,data.chord,gain+lift)
	if overlay: play(overlay,gain)
	if data.get("pluck",false): play(clip("pluck"+str(data.slot)),-4.)
	for voice in data.voices:
		# Press takes the main sample when mixed with Buckshot.
		var sample: AudioStream=shots["shot%d1%d"%[data.slot,int(data.echo)]] if voice=="buckshot" else clip(voice+str(data.slot))
		play(sample,chips)
