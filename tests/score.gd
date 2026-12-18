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

func check_weapons(scene: Main, capture: AudioEffectCapture) -> void:
	var bank:=scene.timbre
	var g:=scene.game
	scene.set_process(false)
	scene.set_physics_process(false)
	g.start("classic",41)
	g.trails.clear()
	g.mobs.clear()
	g.incoming.clear()
	g.events.clear()
	g.build.assign(["spread","heavy","double","arc","cross","bore","stable","battery","lead","auto"])
	bank.prepare(g.build)
	var layer:=bank.layer(0,g.build,true,true,false,false)
	check(layer.stereo and layer==bank.layer(0,g.build,true,true,false,false),"reuse stacked stereo repeat")
	check(layer.data!=bank.layer(0,g.build,true,false,false,false).data,"Double Time alternates")
	check(layer.data!=bank.layer(1,g.build,true,true,false,false).data,"preserve chamber pitch")
	check(bank.layer(0,["heavy","spread"],false,false,false,false)==null,"repeat effects leave initial shot alone")
	for key in ["stable","auto","battery","bore","lead"]:
		check(bank.layer(0,[key],false,false,key=="lead",key=="battery")!=null,key+" adds a firing layer")
	for key in bank.CUES:
		var pcm: PackedByteArray=bank.cache[key].data
		check(pcm.count(0)<pcm.size() and pcm.decode_s16(0)==0 and pcm.decode_s16(pcm.size()-2)==0,"audible cue with clean endpoints "+key)
	var count:=bank.cache.size()
	capture.clear_buffer()
	g.step=8
	for slot in 6:
		var trail:=scene.Sim.Trail.new(g.pos,Vector2.RIGHT,slot,0,["fork","buckshot","rattle"])
		g.trails.append(trail)
		g.strike(trail,true)
	scene.consume()
	await create_timer(.35).timeout
	var peak:=0.
	for sample in capture.get_buffer(capture.get_frames_available()):
		peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
	print("Six stacked repeats mixer peak %.4f"%peak)
	check(peak>.01 and peak<1.,"unclipped six chamber mix")
	check(bank.cache.size()==count,"cached voices remain available")
	# Hovering must never audition a reward or consume simulation state.
	scene.reset_effects()
	g.build.clear()
	g.draft(true)
	g.offers.assign(["double","spread","arc"])
	g.pick_delay=0
	var seed_before:=g.rng.state
	var clock:=g.song_frame
	scene.buttons.assign([{"key":"pick0","rect":Rect2(0,0,10,10)},{"key":"pick1","rect":Rect2(10,0,10,10)}])
	var start:=bank.cursor
	for point in [Vector2(5,5),Vector2(15,5)]:
		scene.pointer=point
		for i in 60: scene._process(.1)
	check(bank.cursor==start,"hover leaves weapon audio silent")
	check(g.build.is_empty() and g.song_frame==clock and g.rng.state==seed_before and g.trails.size()==6,"hover leaves run untouched")
	scene.action("home")
	scene.set_process(true)
	scene.set_physics_process(true)
	await create_timer(.3).timeout

func check_enemy_mix(scene: Main, capture: AudioEffectCapture) -> void:
	scene.set_physics_process(false)
	var g:=scene.game
	var bank:=scene.timbre
	for key in g.STATS:
		var pcm: PackedByteArray=bank.cache[key].data
		check(pcm.count(0)<pcm.size() and pcm.decode_s16(0)==0 and pcm.decode_s16(pcm.size()-2)==0,"enemy cue "+key)
	g.start("classic",42)
	for group in ["arrivals","solo","crowd","muted"]:
		if group!="arrivals":
			g.mobs.clear()
			g.incoming.clear()
			for i in (1 if group=="solo" else 44):
				g.spawn(g.pos+Vector2(90,0),"bug")
			g.enemy_beat()
		if group=="muted": scene.muted=true
		capture.clear_buffer()
		scene.consume()
		await create_timer(.38).timeout
		var channels:=Vector2.ZERO
		for sample in capture.get_buffer(capture.get_frames_available()):
			channels=channels.max(sample.abs())
		if group=="solo": check(channels.y>channels.x,"enemy on right pans right")
		var peak:=maxf(channels.x,channels.y)
		print("Enemy %s mixer peak %.4f"%[group,peak])
		if scene.muted: check(peak<.0001,"muted enemy voices")
		else: check(peak>.002 and peak<.14,"quiet enemy "+group)
	scene.muted=false
	g.state="home"
	scene.consume()
	scene.set_physics_process(true)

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
	await check_enemy_mix(scene,capture)
	await check_weapons(scene,capture)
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
	# Exercise the controller's draft path and hear the shared synth after
	# all combat streams and previous one-shots have stopped.
	scene.set_physics_process(true)
	g.draft(true)
	await create_timer(1.2).timeout
	capture.clear_buffer()
	await create_timer(.55).timeout
	var menu_peak:=0.
	for sample in capture.get_buffer(capture.get_frames_available()):
		menu_peak=maxf(menu_peak,absf(sample.x))
	print("Relic menu mixer peak %.4f"%menu_peak)
	check(scene.score.level==0 and menu_peak>.01,"basic synth continues through relics")
	scene.action("mute")
	await create_timer(.2).timeout
	capture.clear_buffer()
	await create_timer(.55).timeout
	var silent:=true
	for sample in capture.get_buffer(capture.get_frames_available()):
		if absf(sample.x)>.0001: silent=false
	check(silent,"mute silences the menu synth")
	scene.action("mute")
	scene.action("home")
	check(scene.score.level==0,"stop score")
	AudioServer.remove_bus_effect(0,0)
	scene.free()
	await create_timer(.2).timeout
	print("Score failures: ",failures)
	quit(int(failures>0))
