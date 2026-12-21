extends RefCounted
## One line of JSON per attempt in the local save folder. Nothing is uploaded.
const Sim=preload("res://src/simulation.gd")
const PATH:="user://runs.jsonl"
const MAX_BYTES:=1<<20 # Roughly 500 full runs. The previous file is kept too.

static func entry(g: Sim, result: String) -> Dictionary:
	var upgrades: Dictionary={}
	for key in g.equipped_items(): upgrades[key]=g.tier(key)
	return {
		"version":ProjectSettings.get_setting("application/config/version",""),
		"ended":Time.get_datetime_string_from_system(true)+"Z",
		"mode":g.mode.id,"seed":g.run_seed,"attempt":g.boss_attempt,
		"stage":"open" if g.open_stage else "fixed","test_run":g.test_run,
		"result":result,"score":g.score,"track":g.level,"weapon":g.weapon,
		"modules":g.modules.duplicate(),"upgrades":upgrades,"kills":g.kills,"loop_kills":g.loops,
		"shots":g.attempts,"reclaims":g.reclaims,"plucks":g.plucks,
		"rooms":g.history+[g.room_summary()]
	}

static func append(data: Dictionary, path:=PATH) -> Error:
	if FileAccess.file_exists(path) and FileAccess.get_file_as_bytes(path).size()>MAX_BYTES:
		DirAccess.rename_absolute(path,path+".old")
	var file:=FileAccess.open(path,FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if not file:
		push_warning("Could not write "+path)
		return FileAccess.get_open_error()
	file.seek_end()
	file.store_line(JSON.stringify(data))
	var error:=file.get_error()
	file.close()
	return error
