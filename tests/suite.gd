extends SceneTree
## Shared by every suite. tools/linux.py looks for the line that finish prints.
var failures:=0

func check(ok: bool, message: String) -> void:
	if ok: return
	failures+=1
	printerr("FAIL: ",message)

# Give the audio thread real time to release stopped streams before leaving.
func settle(milliseconds:=200) -> void:
	var until:=Time.get_ticks_msec()+milliseconds
	while Time.get_ticks_msec()<until: await process_frame

func finish(suite: String) -> void:
	print(suite," failures: ",failures)
	quit(int(failures>0))
