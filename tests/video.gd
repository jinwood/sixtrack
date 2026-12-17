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
	scene.free()
	scene=Main.new()
	root.add_child(scene)
	check(scene.vsync and scene.rig.simple and Engine.max_fps==200,"restored settings")
	check(scene.game.dash_to_cursor,"restored cursor dash preference")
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
	scene.game.wave=1
	scene.game.start_room()
	scene.game.finish_set()
	scene.consume()
	for i in scene.Sim.REWARD_TICKS: scene._physics_process(scene.Sim.DT)
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	click.position=Vector2(400,450)
	await RenderingServer.frame_post_draw
	scene._input(click)
	scene.key_press(KEY_1)
	check(scene.game.state=="draft" and scene.game.build.is_empty(),"new cards reject mouse and keyboard")
	for i in scene.Sim.PICK_DELAY: scene._physics_process(scene.Sim.DT)
	await process_frame
	await RenderingServer.frame_post_draw
	scene._input(click)
	check(scene.game.relic and scene.game.build.size()==1,"mouse pick after lock")
	scene._input(click)
	scene.key_press(KEY_1)
	check(scene.game.state=="draft" and scene.game.build.size()==1,"double-click cannot take a relic")
	scene.free()
	print("Video settings failures: ",failures)
	quit(failures)
