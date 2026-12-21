extends Node
## Tune boss sounds to the current chord, and play the chord that closes The
## Conductor's guard. Transpose before mixing so the rhythm never speeds up.
const Sim=preload("res://src/simulation.gd")
const RATE:=16000
const ROOTS:=[0,0,3,-2] # Two bars each of Am, Am7, C and G.
# One pitch per volley, in the order of Sim.VOLLEY_TICKS. Relative to A2.
const VOLLEYS:=[[0],[7,12,7,3],[0,7,3],[0,7,3,7],[0,7],[0,7,3,7]]
# Start and duration in simulation ticks, semitones above A3, gain and pan.
const GUARD:=[[0,18,7,.034,0.],[0,14,19,.022,0.]]
var bank: Dictionary[int,AudioStreamWAV]={}
var player:=AudioStreamPlayer.new()

static func root(g: Sim) -> int:
	return ROOTS[g.song_frame/(2*Sim.BAR)%ROOTS.size()]

static func pitch(key: int, interval:=0) -> float:
	# Raise the minor third for the two major chords.
	if key!=0 and interval%12==3: interval+=1
	return pow(2.,(key+interval)/12.)

static func tuning(g: Sim) -> float:
	return pitch(root(g))

static func volley_pitch(g: Sim) -> float:
	var index: int=Sim.VOLLEY_TICKS[g.level-1].find(g.song_frame%Sim.BAR)
	return pitch(root(g),VOLLEYS[g.level-1][index])

func _ready() -> void:
	for key: int in ROOTS:
		if not bank.has(key): bank[key]=render(key)
	player.playback_type=AudioServer.PLAYBACK_TYPE_STREAM
	player.bus=&"Warnings"
	add_child(player)

func play_guard(g: Sim, gain_db: float) -> void:
	if g.state!="play" or not g.boss or g.boss.hp<=0: return
	player.stream=bank[root(g)]
	player.volume_db=gain_db
	player.play()

func follow(g: Sim, muted: bool) -> void:
	if not player.playing and not player.stream_paused: return
	if muted or not g.boss or g.state not in ["play","paused"]: player.stop()
	else: player.stream_paused=g.state=="paused"

func stop() -> void:
	player.stop()

func render(key: int) -> AudioStreamWAV:
	var mix:=PackedVector2Array()
	for note in GUARD:
		var start:=roundi(note[0]*Sim.DT*RATE)
		var length:=roundi(note[1]*Sim.DT*RATE)
		if start+length>mix.size(): mix.resize(start+length)
		var hz:=220.*pitch(key,note[2])
		var stereo:=Vector2(sqrt(1.-note[4]),sqrt(1.+note[4]))*float(note[3])
		for i in length:
			var t:=float(i)/RATE
			var p:=TAU*hz*t
			var age:=float(i)/length
			var bite:=exp(-26.*t)
			var x:=sin(p+2.4*bite*sin(2.*p))+.28*bite*sin(5.*p)
			var envelope:=smoothstep(0.,.004,t)*exp(-2.6*age)*smoothstep(0.,.022,(length-1-i)/float(RATE))
			mix[start+i]+=stereo*x*envelope
	var pcm:=PackedByteArray()
	pcm.resize(mix.size()*4)
	for i in mix.size():
		pcm.encode_s16(i*4,roundi(mix[i].x*32767.))
		pcm.encode_s16(i*4+2,roundi(mix[i].y*32767.))
	var stream:=AudioStreamWAV.new()
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	stream.stereo=true
	stream.mix_rate=RATE
	stream.data=pcm
	return stream
