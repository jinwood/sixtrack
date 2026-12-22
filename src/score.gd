extends Node
## Keep silent parts on the same eight-bar phrase. Scoring stays in the sim.
const Sim=preload("res://src/simulation.gd")
const BossMusic=preload("res://src/boss_music.gd")
const LOOP_SECONDS:=16.
const GAIN:=.56
const DUBSTEP_DB:=3.
const SYNTH_BASS_DB:=5.
# Existing files use 0 for bass and 1 for percussion.
const PART_ORDER:=[1,0,2,3]
const LAYERS:=len(PART_ORDER)
# Aftershock keeps the regular Dubstep backing and sequenced hits.
const MURK:=[
	preload("res://audio/score/aftershock_push.ogg"),preload("res://audio/score/aftershock_pull.ogg"),
	preload("res://audio/score/aftershock_push_ring.ogg"),preload("res://audio/score/aftershock_pull_ring.ogg")]
const SYNTH_LOOPS:=[
	preload("res://audio/score/synth_drums.ogg"),preload("res://audio/score/synth_bass.ogg"),
	preload("res://audio/score/synth_texture.ogg"),preload("res://audio/score/synth_full.ogg")]
const BOSS_DB:=-3.
const BOSS_STREAMS:={
	Sim.SYNTH:[preload("res://audio/score/conductor.ogg")],
	Sim.TRANCE:[preload("res://audio/score/prism.ogg"),preload("res://audio/score/prism_reflections.ogg")],
	Sim.DARK_BREAKBEAT:[preload("res://audio/score/blue_note.ogg"),preload("res://audio/score/blue_note_rage.ogg")],
	Sim.DUB_TECHNO:[preload("res://audio/score/shredder.ogg"),preload("res://audio/score/shredder_rage.ogg"),
		preload("res://audio/score/shredder_serrate.ogg")]
}
const ATTACK_TICKS:=Sim.QUARTER
const RELEASE_TICKS:=2*Sim.QUARTER
var menu:=AudioStreamPlayer.new()
var cue:=AudioStreamPlayer.new()
var guard:=BossMusic.new()
var parts: Array[AudioStreamPlayer]=[]
var part_count:=0
var level:=0
var boss_mix:=false
var finale:=""
var last_frame:=-1
var synth_hits: Dictionary[String,AudioStreamSynchronized]={}

func prepare_synth(samples: Dictionary) -> void:
	# The offbeat hats and bass share a sample. Step 15 of the sparse
	# pattern is the same bass note in isolation, in phase with those hits.
	for pattern in 3:
		for phrase in 4:
			for step in [2,5,6,10,13,15]:
				var key:="beat%d_%d_%d"%[pattern,phrase,step]
				if not samples.has(key): continue
				var hit:=AudioStreamSynchronized.new()
				hit.stream_count=2
				hit.set_sync_stream(0,samples[key])
				hit.set_sync_stream(1,samples["beat0_%d_%d"%[phrase,13 if step==13 else 15]])
				hit.set_sync_stream_volume(1,linear_to_db(db_to_linear(SYNTH_BASS_DB)-1.))
				synth_hits[key]=hit

func _ready() -> void:
	menu.bus=&"Music"
	cue.bus=&"Music"
	add_child(menu)
	add_child(cue)
	add_child(guard)
	menu.stream=preload("res://audio/score/menu.ogg")
	menu.stream.loop=true
	# Extra slots carry the scoring kick or Aftershock's wave parts.
	for i in LAYERS+MURK.size():
		var part:=AudioStreamPlayer.new()
		part.volume_linear=0.
		part.bus=&"Music"
		add_child(part)
		parts.append(part)

# Use the same trim for the loop stems, sequenced hits and boss accents.
func track_db(track: int) -> float:
	return DUBSTEP_DB if track==Sim.DUBSTEP else 0.

func boss_cue(key: String, g: Sim) -> void:
	if key=="boss_accent":
		cue.stream=preload("res://audio/score/boss_accent.ogg")
		cue.volume_db=track_db(g.level)+(0. if g.raging() else -2.)
		cue.pitch_scale=BossMusic.tuning(g)
	elif key=="boss_out":
		cue.stream=preload("res://audio/score/boss_out.ogg")
		cue.pitch_scale=1.
		cue.volume_db=0.
	else:
		guard.play_guard(g,track_db(g.level))
		return
	cue.play()

func stop() -> void:
	menu.stop()
	cue.stop()
	guard.stop()
	stop_layers()

func stop_layers() -> void:
	if level==0: return
	for part in parts:
		part.stop()
		part.stream=null
		part.volume_linear=0.
	level=0
	part_count=0
	boss_mix=false
	last_frame=-1

func follow(g: Sim, muted: bool) -> void:
	var title:=not muted and g.state in ["home","guide","playtests","rush_menu"]
	if menu.playing!=title: menu.playing=title
	var intermission:=g.in_intermission()
	var combat:=g.state in ["play","paused"]
	guard.follow(g,muted)
	if cue.playing or cue.stream_paused:
		if muted or not (combat or intermission): cue.stop()
		else: cue.stream_paused=g.state=="paused"
	# The boss backing includes the drums. Return to normal track parts
	# on defeat even though the level and song clock haven't changed.
	var waiting:=combat and g.arranger.waiting_for_boss(g)
	# A mid-bar entrance can show a warning before beat one. Pick up
	# the boss track at intro volume only if the warning actually started.
	var warm:=g.level==Sim.SYNTH and g.warning>=0
	var glow:=g.level==Sim.DARK_BREAKBEAT and g.encounter.lane_hit>g.frame
	var serrate:=g.level==Sim.DUB_TECHNO and g.encounter.launch>=0
	var dedicated:=combat and g.boss!=null and (not waiting or warm or glow or serrate) and g.level in Sim.BOSS_LOOPS
	var synth:=g.level==Sim.SYNTH and not dedicated
	if (synth and g.state=="burst" and g.arrangement==0) or not (combat or intermission or g.state=="soundcheck"):
		stop_layers()
		return
	# Wait for the first scoring kick when starting from silence.
	if g.frame==0 and g.step<0 and g.state=="play": return
	var arrangement:=g.arranger.finale_mix(g)
	var pulse:=g.level in Sim.PULSE_LOOPS and arrangement!="orchestra" and not dedicated
	var aftershock:=combat and g.level==Sim.DUBSTEP and g.boss!=null
	var count:=LAYERS+int(pulse)
	if dedicated: count=BOSS_STREAMS[g.level].size()
	elif aftershock: count+=MURK.size()
	elif g.mode.odd_time: count=1 # Only the pad sustains across shortened bars.
	var restart:=finale!=arrangement or level!=g.level or boss_mix!=dedicated or part_count!=count or g.song_frame<last_frame
	if restart:
		stop_layers()
		level=g.level
		finale=arrangement
		boss_mix=dedicated
		part_count=count
		for i in count:
			var stream: AudioStreamOggVorbis
			if boss_mix: stream=BOSS_STREAMS[level][i]
			elif synth: stream=SYNTH_LOOPS[Sim.Mix.TEXTURE-1 if g.mode.odd_time else i]
			elif aftershock and i>=LAYERS: stream=MURK[i-LAYERS]
			else:
				var prefix:=str(level) if finale in ["","orchestra"] else finale
				var suffix:="pulse" if i==LAYERS else str(PART_ORDER[i])
				stream=load("res://audio/score/%s_%s.ogg"%[prefix,suffix])
			stream.loop=true
			parts[i].stream=stream
	# In Odd Time skip the end of each bar so the pad stays with the bass.
	var tick:=g.bar_number*Sim.BAR+g.bar_tick() if g.mode.odd_time else g.song_frame
	var cursor:=fmod(float(tick)/Sim.HZ,LOOP_SECONDS)
	# The first simulation tick represents step zero. Don't seek past the
	# opening drum transient when starting a new fight from silence.
	if (boss_mix or pulse or synth) and g.song_frame==1: cursor=0.
	# Recover together after a stall. Ordinary audio buffer jitter needs no seek.
	if not restart and g.bar_tick()==0 and g.song_frame!=last_frame:
		var elapsed:=parts[0].get_playback_position()+AudioServer.get_time_since_last_mix()
		restart=absf(wrapf(elapsed-cursor,-LOOP_SECONDS*.5,LOOP_SECONDS*.5))>.07
	var full:=db_to_linear(BOSS_DB) if boss_mix else GAIN*db_to_linear(track_db(level))
	# Start every part in the same audio buffer, including the silent ones.
	if restart: AudioServer.lock()
	for i in count:
		var part:=parts[i]
		var active:=g.arrangement>=Sim.Mix.TEXTURE if g.mode.odd_time else (i<g.arrangement or i==LAYERS)
		# Follow the live charge from targeting to trail expiry. Losing health
		# between cues must not bring in a partial charge.
		if boss_mix and level==Sim.DUB_TECHNO and i==2: active=serrate
		# Direction and the second ring are fixed when the arrows appear.
		# Each return already contains its own attack and release.
		var murk:=aftershock and i>=LAYERS
		if murk:
			var slot:=i-LAYERS
			active=g.encounter.wave_at>=0 and g.frame<g.encounter.wave_at+Sim.WARNING_TICKS \
				and slot%2==int(g.encounter.pulling) and (slot<2 or g.encounter.double_wave)
		var gain:=full if active and not muted else 0.
		# Fade Bite with the copies. Prism's seven-bar cycle moves through the eight-bar song.
		if boss_mix and level==Sim.TRANCE and i==1: gain*=g.encounter.separation
		# Keep each low-health part in phase until its one-beat fade.
		var answer:=boss_mix and level in [Sim.DARK_BREAKBEAT,Sim.DUB_TECHNO] and i==1
		if answer and not g.raging(): gain=0.
		if intermission or waiting:
			gain*=db_to_linear(-4.)
			if g.arrangement==0: gain=0. # Leave the victory brake clear.
		if restart or muted or murk or (boss_mix and not answer):
			part.volume_linear=gain
		elif g.song_frame!=last_frame:
			var ticks:=ATTACK_TICKS if gain>0. else RELEASE_TICKS
			if g.state=="soundcheck": ticks=6
			if g.state=="burst": ticks=Sim.STEP
			part.volume_linear=move_toward(part.volume_linear,gain,full*(g.song_frame-last_frame)/ticks)
		if restart: part.play(cursor)
		part.stream_paused=g.state=="paused"
	if restart: AudioServer.unlock()
	last_frame=g.song_frame
