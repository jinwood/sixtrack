extends SceneTree
## Run with a temporary XDG_DATA_HOME so the smoke test never edits player saves.
const Main=preload("res://src/main.gd")
var failures:=0

func check(condition: bool, label: String) -> void:
	if not condition:
		failures+=1
		printerr("FAIL: ",label)

func _initialize() -> void:
	call_deferred("verify")

func collect_last_orb(scene: Main) -> void:
	var g:=scene.game
	g.xp=g.xp_goal()-1
	g.hit(g.spawn(g.pos,"bug"),1,false)
	scene._physics_process(scene.Sim.DT)

func verify() -> void:
	if FileAccess.file_exists("user://sixtrack.cfg") or DisplayServer.get_name()=="headless":
		printerr("Use a fresh temporary XDG_DATA_HOME and a graphical display.")
		quit(2)
		return
	var scene:=Main.new()
	root.add_child(scene)
	check(Engine.max_fps==0 and not scene.vsync,"default uncapped")
	scene.key_press(KEY_F5)
	await process_frame
	check(DisplayServer.window_get_vsync_mode()==DisplayServer.VSYNC_ENABLED,"VSync on")
	for i in 6: scene.key_press(KEY_F4)
	check(Engine.max_fps==200,"200 FPS cap")
	scene.key_press(KEY_F6)
	scene.key_press(KEY_F7)
	scene.key_press(KEY_F8)
	check(scene.game.god_mode,"F8 enables god mode")
	scene.free()
	scene=Main.new()
	root.add_child(scene)
	check(scene.vsync and scene.rig.simple and Engine.max_fps==200,"restored settings")
	check(scene.game.dash_to_cursor,"restored cursor dash preference")
	check(not scene.game.god_mode,"god mode resets on launch")
	scene.key_press(KEY_F5)
	await process_frame
	check(DisplayServer.window_get_vsync_mode()==DisplayServer.VSYNC_DISABLED and Engine.max_fps==200,"VSync off, cap retained")
	for i in 3: scene.key_press(KEY_F4)
	check(Engine.max_fps==0,"cap wraps to uncapped")
	scene.muted=true
	scene.action("start")
	scene.pointer=Vector2(740,210)+scene.OFFSET
	scene.game.aim=Vector2(250,120)
	scene.key_press(KEY_SPACE)
	for i in 26: scene._physics_process(scene.Sim.DT)
	check(scene.game.pos.distance_to(Vector2(740,210))<.01,"Space uses the cursor after auto-aim")
	collect_last_orb(scene)
	scene.key_press(KEY_1)
	check(scene.game.state=="complete" and scene.game.capacity==1,"XP splash precedes ammo")
	for i in scene.Sim.SET_CLEAR_TICKS: scene._physics_process(scene.Sim.DT)
	check(scene.game.state=="reward" and scene.game.build.is_empty(),"ammo only on first clear")
	for i in scene.Sim.REWARD_TICKS: scene._physics_process(scene.Sim.DT)
	check(scene.game.wave==1 and scene.game.capacity==2,"second set starts without a pick")
	collect_last_orb(scene)
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	click.position=Vector2(400,450)
	await RenderingServer.frame_post_draw
	scene._input(click)
	scene.key_press(KEY_1)
	check(scene.game.state=="complete" and scene.game.offers.is_empty(),"XP splash precedes upgrades and ignores input")
	for i in scene.game.reward_left: scene._physics_process(scene.Sim.DT)
	await process_frame
	await RenderingServer.frame_post_draw
	scene._input(click)
	scene.key_press(KEY_1)
	check(scene.game.state=="draft" and scene.game.build.is_empty(),"new cards reject mouse and keyboard")
	for i in scene.Sim.PICK_DELAY: scene._physics_process(scene.Sim.DT)
	await process_frame
	await RenderingServer.frame_post_draw
	scene._input(click)
	check(scene.game.wave==2 and scene.game.state=="play" and scene.game.build.size()==1,"pick begins third set")
	scene.game.wave=scene.game.set_count()
	scene.game.start_room()
	scene.game.hit(scene.game.boss,100,true)
	for i in 130: scene._physics_process(scene.Sim.DT)
	await process_frame
	await RenderingServer.frame_post_draw
	scene._input(click)
	scene.key_press(KEY_1)
	check(scene.game.state=="complete" and scene.game.level==1,"level complete ignores picks")
	for i in scene.game.reward_left: scene._physics_process(scene.Sim.DT)
	await process_frame
	await RenderingServer.frame_post_draw
	scene._input(click)
	scene.key_press(KEY_1)
	check(scene.game.state=="draft" and scene.game.relic and scene.game.build.size()==1,"boss clicks cannot select a relic")
	for i in scene.Sim.PICK_DELAY: scene._physics_process(scene.Sim.DT)
	scene.key_press(KEY_1)
	check(scene.game.level==2 and scene.game.state=="play" and scene.game.build.size()==2,"relic advances level")
	scene.action("pause")
	scene.action("god_mode")
	scene.action("pause")
	check(scene.game.test_run and scene.game.god_mode,"pause toggle marks test run")
	scene.key_press(KEY_F8)
	scene.game.score=20000
	scene.game.state="win"
	scene.consume()
	check(scene.record==0,"test run leaves personal best alone")
	scene.action("again")
	scene.game.level=scene.Sim.ORCHESTRA
	scene.game.wave=scene.game.set_count()
	scene.game.start_room()
	scene.game.hit(scene.game.boss,scene.game.boss_health(),true)
	for i in 130: scene._physics_process(scene.Sim.DT)
	check(scene.game.state=="complete" and scene.record==0,"final splash precedes victory")
	scene.game.score=1000
	for i in scene.game.reward_left: scene._physics_process(scene.Sim.DT)
	check(scene.game.state=="win" and scene.record==1000,"final splash advances to victory and updates personal best")
	scene.free()
	# Allow the dummy mixer to release the looping streams before shutdown.
	await create_timer(.2).timeout
	print("Video settings failures: ",failures)
	quit(failures)
