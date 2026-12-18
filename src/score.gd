extends Node
## Four stems share the same downbeat. Keep silent parts running so a change
## of density never restarts the phrase. The scoring kick stays in the sim.
const Sim=preload("res://src/simulation.gd")
const LOOP_SECONDS:=16.
const GAIN:=.56
const ATTACK_TICKS:=Sim.QUARTER
const RELEASE_TICKS:=2*Sim.QUARTER
var parts: Array[AudioStreamPlayer]=[]
var level:=0
var last_frame:=-1

func _ready() -> void:
	for i in 4:
		var part:=AudioStreamPlayer.new()
		add_child(part)
		parts.append(part)

func stop() -> void:
	if level==0: return
	for part in parts:
		part.stop()
		part.stream=null
	level=0
	last_frame=-1

func follow(g: Sim, muted: bool) -> void:
	if g.level==Sim.SYNTH or g.state not in ["play","paused","soundcheck"]:
		stop()
		return
	# Room setup can run before the first kick has selected its opening mix.
	if g.frame==0 and g.state=="play": return
	var restart:=level!=g.level or g.frame<last_frame
	if restart:
		level=g.level
		for i in parts.size():
			var stream: AudioStreamOggVorbis=load("res://audio/score/%d_%d.ogg"%[level,i])
			stream.loop=true
			parts[i].stream=stream
	var cursor:=fmod(g.song_seconds,LOOP_SECONDS)
	# Recover together after a stall. Ordinary audio buffer jitter needs no seek.
	if not restart and g.song_frame%Sim.BAR==0 and g.frame!=last_frame:
		var elapsed:=parts[0].get_playback_position()+AudioServer.get_time_since_last_mix()
		restart=absf(wrapf(elapsed-cursor,-LOOP_SECONDS*.5,LOOP_SECONDS*.5))>.07
	for i in parts.size():
		var part:=parts[i]
		var gain:=GAIN if i<g.arrangement and not muted else 0.
		if restart or muted:
			part.volume_linear=gain
		elif g.frame!=last_frame:
			var ticks:=ATTACK_TICKS if gain>0. else RELEASE_TICKS
			if g.state=="soundcheck": ticks=6
			part.volume_linear=move_toward(part.volume_linear,gain,GAIN*(g.frame-last_frame)/ticks)
		if restart: part.play(cursor)
		part.stream_paused=g.state=="paused"
	last_frame=g.frame
