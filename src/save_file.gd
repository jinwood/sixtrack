extends RefCounted
## Local settings that survive a crash or a damaged file. Each save is written
## beside the original and checked, then swapped in. The last one stays as .bak.

static func read(path: String) -> ConfigFile:
	for candidate: String in [path,path+".bak"]:
		if not FileAccess.file_exists(candidate): continue
		var config:=parse(candidate)
		if config: return config
		push_warning("Could not read "+candidate+". Trying the previous save.")
	return ConfigFile.new()

# Null if damaged. An empty file parses without an error, so look for content too.
static func parse(path: String) -> ConfigFile:
	var config:=ConfigFile.new()
	return config if config.load(path)==OK and not config.get_sections().is_empty() else null

static func write(config: ConfigFile, path: String) -> Error:
	var fresh:=path+".tmp"
	var error:=config.save(fresh)
	if error==OK and not parse(fresh): error=ERR_FILE_CORRUPT
	# Never let a damaged file replace a good backup.
	if error==OK and FileAccess.file_exists(path) and parse(path): error=DirAccess.rename_absolute(path,path+".bak")
	# If the game stops here, the next launch reads the backup.
	if error==OK: error=DirAccess.rename_absolute(fresh,path)
	if error!=OK: push_warning("Could not save "+path+": "+error_string(error))
	return error
