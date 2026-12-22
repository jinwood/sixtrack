extends "res://tests/suite.gd"
## Compile every script with these editor warnings raised to errors. A name that
## hides a member is easy to misread and has no visible symptom.
const CHECKS:=["assert_always_false","assert_always_true","deprecated_keyword","empty_file",
	"incompatible_ternary","int_as_enum_without_cast","int_as_enum_without_match","narrowing_conversion",
	"redundant_await","shadowed_global_identifier","shadowed_variable","shadowed_variable_base_class",
	"standalone_expression","standalone_ternary","static_called_on_instance","unassigned_variable",
	"unassigned_variable_op_assign","unreachable_code","unreachable_pattern","unused_local_constant",
	"unused_parameter","unused_signal","unused_variable"]
const FOLDERS:=["res://src","res://phosphor","res://tests"]

# A suite that can't fail proves nothing. Compile one bad line first, quietly.
func probe() -> void:
	var bad:=GDScript.new()
	bad.source_code="extends Node\nfunc a(name: int) -> int: return name\n"
	Engine.print_error_messages=false
	var result:=bad.reload()
	Engine.print_error_messages=true
	check(result!=OK,"the checks are active")

func _initialize() -> void:
	# This suite preloads nothing, so the project compiles under these settings.
	for key: String in CHECKS: ProjectSettings.set_setting("debug/gdscript/warnings/"+key,2)
	await ProjectSettings.settings_changed # The parser caches its levels until then.
	probe()
	for folder: String in FOLDERS:
		for file in DirAccess.get_files_at(folder):
			if not file.ends_with(".gd"): continue
			var script:=load(folder+"/"+file) as GDScript
			check(script!=null and script.can_instantiate(),"compile without warnings "+folder+"/"+file)
	finish("Lint")
