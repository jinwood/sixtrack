extends SceneTree
## Exercise the actual mixer with the Dummy driver and a temporary save folder.
const Main=preload("res://src/main.gd")
var failures:=0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL: ",label)

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	if FileAccess.file_exists("user://sixtrack.cfg"):
		printerr("Use a fresh temporary XDG_DATA_HOME.")
		quit(2)
		return
	var capture:=AudioEffectCapture.new()
	capture.buffer_length=.6
	AudioServer.add_bus_effect(0,capture)
	var scene:=Main.new()
	root.add_child(scene)
	check(scene.music.has("xp"),"XP tap imported")
	check(scene.music.has("trance_kick"),"trance kick imported")
	check(scene.music.has("chip_kick"),"8-bit kick imported")
	scene.muted=false
	# Let the dummy mixer start before playing the short one-shot.
	await create_timer(.25).timeout
	capture.clear_buffer()
	scene.play_voice("xp")
	await create_timer(.35).timeout
	var tap_peak:=0.
	for sample in capture.get_buffer(capture.get_frames_available()):
		tap_peak=maxf(tap_peak,absf(sample.x))
	print("XP tap mixer peak %.4f"%tap_peak)
	check(tap_peak>.001 and tap_peak<.012,"XP tap stays quiet")
	scene.action("soundcheck")
	for level in range(1,7):
		scene.key_press(KEY_1+level-1)
		await physics_frame
		await physics_frame
		check(scene.game.level==level and scene.game.arrangement==4,"preview selection")
		if level>1:
			for part in scene.score.parts:
				check(part.playing and part.stream.loop and absf(part.stream.get_length()-16.)<.002,"loop length")
		capture.clear_buffer()
		await create_timer(.35).timeout
		var samples:=capture.get_buffer(capture.get_frames_available())
		var peak:=0.
		for frame in samples: peak=maxf(peak,absf(frame.x))
		print("Track %d  mixer peak %.3f"%[level,peak])
		check(peak>.01 and peak<1.,"audible track %d"%level)
		if level==scene.Sim.DUBSTEP:
			for step in [0,4,8,12]:
				var voice=scene.voices[scene.voice_index]
				var key:="beat2_0_%d"%step
				scene.play_voice(key)
				var light: bool=step in [4,12]
				check(voice.stream==scene.music["kick" if light else key],"Aftershock kick selection")
				check(is_equal_approx(voice.volume_db,-9. if light else -3.),"half-time kick balance")
				voice.stop()
		scene.action("mix1")
		await create_timer(.09).timeout
		check(scene.game.arrangement==1,"preview density")
		if level>1:
			check(scene.score.parts[0].volume_linear>.1 and scene.score.parts[1].volume_linear<.001,"layers fade")
	scene.key_press(KEY_RIGHT)
	check(scene.game.level==1 and scene.score.level==0,"wrap to original sequencer")
	scene.key_press(KEY_ESCAPE)
	check(scene.game.state=="home","leave soundcheck")
	scene.action("start")
	scene.game.level=3
	scene.game.start_room()
	await create_timer(.08).timeout
	scene.action("pause")
	for part in scene.score.parts: check(part.stream_paused,"pause freezes the score")
	scene.action("pause")
	for part in scene.score.parts: check(not part.stream_paused,"resume score")
	# Advance exact ticks without the frame scheduler to measure gain ramps.
	scene.set_physics_process(false)
	var g:=scene.game
	g.arrangement=0
	var bass:=scene.score.parts[0]
	var full:=scene.score.GAIN
	for i in scene.Sim.QUARTER:
		g.frame+=1
		scene.score.follow(g,false)
	check(absf(bass.volume_linear-full*.5)<.002,"one beat into two-beat release")
	scene.action("pause")
	scene.score.follow(g,false)
	check(absf(bass.volume_linear-full*.5)<.002,"pause holds the current fade")
	scene.action("pause")
	for i in scene.Sim.QUARTER:
		g.frame+=1
		scene.score.follow(g,false)
	check(bass.volume_linear<.002,"two-beat release completes")
	g.arrangement=1
	for i in scene.Sim.QUARTER/2:
		g.frame+=1
		scene.score.follow(g,false)
	check(absf(bass.volume_linear-full*.5)<.002,"one-beat fade in")
	scene.score.follow(g,true)
	check(bass.volume_linear<.002,"mute cuts a fade immediately")
	scene.action("home")
	check(scene.score.level==0,"stop score")
	AudioServer.remove_bus_effect(0,0)
	scene.free()
	await create_timer(.2).timeout
	print("Score failures: ",failures)
	quit(int(failures>0))
