extends "res://tests/suite.gd"
## Records, saves, keyboard layouts, volume, seeds and the local run log.
const Main=preload("res://src/main.gd")
const Sim=preload("res://src/simulation.gd")
const SaveFile=preload("res://src/save_file.gd")
const RunLog=preload("res://src/run_log.gd")
const SAVE:="user://sixtrack.cfg"

func _initialize() -> void:
	call_deferred("verify")

func launch() -> Main:
	var scene:=Main.new()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.set_process(false)
	return scene

func log_lines() -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	if not FileAccess.file_exists(RunLog.PATH): return result
	for line in FileAccess.get_file_as_string(RunLog.PATH).split("\n",false):
		result.append(JSON.parse_string(line))
	return result

func press(scene: Main, physical: Key, label: Key) -> void:
	var key:=InputEventKey.new()
	key.physical_keycode=physical
	key.keycode=label
	key.pressed=true
	scene._input(key)

func records(scene: Main) -> void:
	var g:=scene.game
	scene.action("start")
	check(scene.run_open and log_lines().is_empty(),"a run is logged when it ends")
	g.score=4200
	scene.action("pause")
	check(scene.record==4200,"pausing banks the score")
	g.score=5000
	scene.action("home")
	check(scene.record==5000 and SaveFile.read(SAVE).get_value("game","best")==5000,"quitting to the menu keeps a personal best")
	check(log_lines().size()==1 and log_lines()[0].result=="quit" and log_lines()[0].score==5000,"log the unfinished run")
	scene.action("home")
	check(log_lines().size()==1,"log each run once")
	scene.action("start")
	g.score=6000
	g.hp=0
	g.tick()
	scene.consume()
	scene.action("home")
	check(scene.record==6000 and log_lines().size()==2 and log_lines()[1].result=="lost","defeat banks and logs once")
	scene.action("start")
	scene.action("god_mode")
	g.score=90000
	scene.action("pause")
	scene.action("home")
	scene.action("god_mode")
	check(scene.record==6000 and log_lines()[2].test_run,"God Mode cannot set a record by quitting")
	for mode in ["loop2","odd","boss3"]:
		scene.action(mode)
		g.score=90000
		scene.action("pause")
		scene.action("home")
		check(scene.record==6000,"no record from "+mode)
	scene.action("boss2")
	scene.action("retry")
	check(log_lines()[-1].result=="restart" and log_lines()[-1].mode=="practice" and g.boss_attempt==1,"a retry closes the previous attempt")
	scene.action("pause")
	scene.action("home")
	check(log_lines()[-1].attempt==1 and log_lines()[-1].rooms.size()==1,"retry logs only its own fight")

func saves() -> void:
	var path:="user://check.cfg"
	var config:=ConfigFile.new()
	check(SaveFile.read(path).get_sections().is_empty(),"a missing save uses defaults")
	for best in [100,200]:
		config.set_value("game","best",best)
		check(SaveFile.write(config,path)==OK,"write save")
	check(SaveFile.read(path).get_value("game","best")==200 and not FileAccess.file_exists(path+".tmp"),"read the latest save")
	for damage in ["","[game]\nbest="]:
		FileAccess.open(path,FileAccess.WRITE).store_string(damage)
		Engine.print_error_messages=false
		var restored:=SaveFile.read(path)
		SaveFile.write(restored,path)
		Engine.print_error_messages=true
		check(restored.get_value("game","best",0)==100,"damaged save falls back to the previous one")
		check(SaveFile.read(path+".bak").get_value("game","best",0)==100,"a damaged save cannot replace the backup")
	DirAccess.remove_absolute(path)
	check(SaveFile.read(path).get_value("game","best",0)==100,"recover if the game stopped between renames")

func layouts(scene: Main) -> void:
	var g:=scene.game
	scene.action("classic")
	press(scene,KEY_3,KEY_QUOTEDBL)
	check(g.next_slot()==2,"AZERTY number row picks a chamber")
	press(scene,KEY_S,KEY_R)
	check(g.state=="play","moving on Colemak is not a shortcut")
	for pair in [[KEY_W,KEY_UP,Vector2.UP],[KEY_A,KEY_LEFT,Vector2.LEFT],[KEY_S,KEY_DOWN,Vector2.DOWN],[KEY_D,KEY_RIGHT,Vector2.RIGHT]]:
		for physical: Key in [pair[0],pair[1]]:
			var key:=InputEventKey.new()
			key.physical_keycode=physical
			key.keycode=KEY_Z # The printed letter must not matter.
			key.pressed=true
			Input.parse_input_event(key)
			Input.flush_buffered_events()
			scene._physics_process(Sim.DT)
			check(g.moving==pair[2],"steer by key position %s"%OS.get_keycode_string(physical))
			key=key.duplicate()
			key.pressed=false
			Input.parse_input_event(key)
			Input.flush_buffered_events()
	press(scene,KEY_SEMICOLON,KEY_M)
	check(scene.muted,"M keeps its printed letter")
	press(scene,KEY_SEMICOLON,KEY_M)
	scene.action("pause")
	scene.action("rush_menu")
	press(scene,KEY_Q,KEY_A)
	check(scene.practice_modules==["fork"],"the chip grid follows key position")
	press(scene,KEY_Q,KEY_A)
	scene.action("home")

func levels(scene: Main) -> void:
	var gain:=func(bus: String) -> float: return AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(bus))
	for key: String in scene.MIXERS:
		check(is_equal_approx(gain.call(scene.MIXERS[key]),1.),"full volume by default "+key)
	for i in 5: scene.action("volume_music_down")
	for i in 12: scene.action("volume_shots_down")
	check(is_equal_approx(gain.call("Music"),.5) and is_equal_approx(gain.call("Shots"),0.) and is_equal_approx(gain.call("Warnings"),1.),"levels are independent and stop at zero")
	for voice in scene.timbre.players: check(voice.bus==&"Shots","shots and sound modules follow the Shots level")
	for part in scene.score.parts: check(part.bus==&"Music","score uses the Music level")
	for pair in [["warn","Warnings"],["kick","Music"],["dash","Shots"]]:
		var voice:=scene.voices[scene.voice_index]
		scene.play_voice(pair[0])
		check(voice.bus==pair[1],"route "+pair[0])
	check(scene.timbre.enemies[0].bus==&"Warnings" and scene.timbre.players[0].bus==&"Shots","enemy cues are separate from shots")

func seeds(scene: Main) -> void:
	var g:=scene.game
	scene.forced_seed=1234
	var openings: Array=[]
	for i in 2:
		scene.action("start")
		check(g.run_seed==1234,"play the requested seed")
		openings.append(g.incoming.map(func(m): return [m.kind,m.pos]))
		scene.action("pause")
		scene.action("home")
	check(openings[0]==openings[1] and log_lines()[-1].seed==1234,"the seed repeats the opening and reaches the log")
	scene.forced_seed=-1

func run_details() -> void:
	var g:=Sim.new()
	g.start("standard",9)
	g.injure()
	g.orbs.append(Sim.XPOrb.new(Vector2(20,20),-Sim.ORB_LIFETIME))
	g.collect_xp()
	while g.xp<g.xp_goal():
		g.orbs.append(Sim.XPOrb.new(g.pos,g.frame))
		g.collect_xp()
	g.award_set()
	var data:=RunLog.entry(g,"quit")
	check(data.rooms.size()==2 and data.rooms[0].room=="INTAKE" and data.rooms[1].room=="OVERRIDE","one entry per room")
	check(data.rooms[0].hits==1 and data.rooms[0].missed==1 and data.rooms[0].xp==8,"count hits, missed notes and XP")
	check(JSON.parse_string(JSON.stringify(data))!=null,"log entry is valid JSON")
	var path:="user://rotate.jsonl"
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string("x".repeat(RunLog.MAX_BYTES+1))
	file.close()
	check(RunLog.append(data,path)==OK and FileAccess.file_exists(path+".old"),"rotate a full log")
	check(FileAccess.get_file_as_string(path).split("\n",false).size()==1,"start a fresh log")

# Synthesis must never hold up a run. Prepare for every card on offer while the
# player reads them, then keep only what the chosen build can play.
func card_sounds(scene: Main) -> void:
	var g:=scene.game
	var timbre:=scene.timbre
	scene.action("start")
	g.build.assign(["heavy"])
	g.draft()
	g.offers.assign(["lead","spread","stride"])
	scene.consume()
	check(timbre.cache.has("0/heavy") and not timbre.pending.is_empty(),"queue sounds for the cards on offer")
	while not timbre.pending.is_empty(): timbre._process(0.)
	check(timbre.cache.has("5/lead") and timbre.cache.has("5/heavy,spread"),"every card is ready to pick")
	var ready:=timbre.cache.size()
	g.pick_delay=0
	scene.action("pick0")
	check(g.build==["heavy","lead"] and timbre.cache.size()==ready,"a prepared pick synthesizes nothing")
	g.draft()
	g.offers.assign(["auto","bore","stable"])
	scene.consume()
	g.pick_delay=0
	scene.action("pick1")
	check(timbre.cache.has("5/bore,lead") and not timbre.cache.has("5/auto"),"an early pick finishes only its own sounds")
	check(timbre.pending.is_empty(),"nothing is left to synthesize in combat")

func verify() -> void:
	if FileAccess.file_exists(SAVE):
		printerr("Use a fresh temporary XDG_DATA_HOME.")
		quit(2)
		return
	saves()
	run_details()
	var scene:=launch()
	check(not scene.timbre.pending.is_empty(),"title appears before every sound is ready")
	scene.action("start")
	check(scene.timbre.pending.is_empty(),"every sound is ready before a run")
	card_sounds(scene)
	scene.game.score=0
	scene.action("home")
	DirAccess.remove_absolute(RunLog.PATH)
	records(scene)
	layouts(scene)
	seeds(scene)
	levels(scene)
	scene.free()
	scene=launch()
	check(scene.record==6000 and scene.volumes=={"music":50,"shots":0,"warnings":100},"restore the record and levels")
	scene.free()
	# Let the audio thread retire every stopped sound before the next frame sweeps
	# them up. Doing both at once can leak a few in the engine and fail the run.
	OS.delay_msec(250)
	for i in 4: await process_frame
	finish("Session")
