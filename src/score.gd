extends Node
## Keep silent parts on the same eight-bar phrase. Scoring stays in the sim.
const Sim=preload("res://src/simulation.gd")
const LOOP_SECONDS:=16.
const GAIN:=.56
const CONDUCTOR_DB:=-3.
const ATTACK_TICKS:=Sim.QUARTER
const RELEASE_TICKS:=2*Sim.QUARTER
var menu:=AudioStreamPlayer.new()
var cue:=AudioStreamPlayer.new()
var parts: Array[AudioStreamPlayer]=[]
var level:=0
var last_frame:=-1

func _ready() -> void:
	add_child(menu)
	add_child(cue)
	menu.stream=preload("res://audio/score/menu.ogg")
	menu.stream.loop=true
	for i in 4:
		var part:=AudioStreamPlayer.new()
		add_child(part)
		parts.append(part)

func boss_cue(key: String, g: Sim) -> void:
	if key=="boss_accent":
		# The shared synth holds A for four bars, then C and G for two each.
		var phrase:=g.song_frame/(2*Sim.BAR)%4
		var semitones: int=[0,0,3,-2][phrase]
		cue.stream=preload("res://audio/score/boss_accent.ogg")
		cue.volume_db=0. if g.raging() else -2.
		cue.pitch_scale=pow(2.,semitones/12.)
	else:
		cue.stream=preload("res://audio/score/boss_out.ogg")
		cue.pitch_scale=1.
		cue.volume_db=0.
	cue.play()

func stop() -> void:
	menu.stop()
	cue.stop()
	stop_layers()

func stop_layers() -> void:
	if level==0: return
	for part in parts:
		part.stop()
		part.stream=null
	level=0
	last_frame=-1

func follow(g: Sim, muted: bool) -> void:
	var title:=not muted and g.state in ["home","guide","playtests","rush_menu"]
	if menu.playing!=title: menu.playing=title
	var cleared:=g.boss!=null and g.state in ["burst","complete","draft","module","win"]
	var combat:=g.state in ["play","paused"]
	if cue.playing:
		if muted or not (combat or cleared): cue.stop()
		else: cue.stream_paused=g.state=="paused"
	# The Conductor's drums and bass share a single playback cursor.
	# The sequencer takes over again on the quiet outro.
	var conductor:=g.level==Sim.SYNTH and g.boss!=null and combat
	if (g.level==Sim.SYNTH and not conductor) or not (combat or cleared or g.state=="soundcheck"):
		stop_layers()
		return
	# Room setup can run before the first kick has selected its opening mix.
	if g.frame==0 and g.state=="play": return
	var count:=1 if conductor else parts.size()
	var restart:=level!=g.level or g.song_frame<last_frame
	if restart:
		if level!=g.level: stop_layers()
		level=g.level
		for i in count:
			var stream: AudioStreamOggVorbis
			if conductor: stream=preload("res://audio/score/conductor.ogg")
			else: stream=load("res://audio/score/%d_%d.ogg"%[level,i])
			stream.loop=true
			parts[i].stream=stream
	var cursor:=fmod(g.song_seconds,LOOP_SECONDS)
	# The first simulation tick represents step zero. Don't seek past the
	# opening drum transient when starting a new fight from silence.
	if conductor and g.song_frame==1: cursor=0.
	# Recover together after a stall. Ordinary audio buffer jitter needs no seek.
	if not restart and g.song_frame%Sim.BAR==0 and g.song_frame!=last_frame:
		var elapsed:=parts[0].get_playback_position()+AudioServer.get_time_since_last_mix()
		restart=absf(wrapf(elapsed-cursor,-LOOP_SECONDS*.5,LOOP_SECONDS*.5))>.07
	var full:=db_to_linear(CONDUCTOR_DB) if conductor else GAIN
	for i in count:
		var part:=parts[i]
		var gain:=full if i<g.arrangement and not muted else 0.
		if cleared: gain*=db_to_linear(-4.)
		if restart or muted or conductor:
			part.volume_linear=gain
		elif g.song_frame!=last_frame:
			var ticks:=ATTACK_TICKS if gain>0. else RELEASE_TICKS
			if g.state=="soundcheck": ticks=6
			if g.state=="burst": ticks=Sim.STEP
			part.volume_linear=move_toward(part.volume_linear,gain,full*(g.song_frame-last_frame)/ticks)
		if restart: part.play(cursor)
		part.stream_paused=g.state=="paused"
	last_frame=g.song_frame
