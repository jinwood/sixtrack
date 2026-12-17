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
	scene.free()
	scene=Main.new()
	root.add_child(scene)
	check(scene.vsync and scene.rig.simple and Engine.max_fps==200,"restored settings")
	scene.key_press(KEY_F5)
	await process_frame
	check(DisplayServer.window_get_vsync_mode()==DisplayServer.VSYNC_DISABLED and Engine.max_fps==200,"VSync off, cap retained")
	for i in 3: scene.key_press(KEY_F4)
	check(Engine.max_fps==0,"cap wraps to uncapped")
	scene.free()
	print("Video settings failures: ",failures)
	quit(failures)
