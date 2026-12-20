extends Sprite2D
## The pointer shifts the six traces across the record without moving the controls.
var drum:=ShaderMaterial.new()
var pan:=Vector2.ZERO

func _ready() -> void:
	z_index=-1
	centered=false
	texture=preload("res://art/halo.png")
	scale=Vector2(840,525)/texture.get_size()
	drum.shader=preload("res://phosphor/record.gdshader")
	material=drum

func update_face(t: float, dt: float, pointer: Vector2, reduced: bool) -> void:
	var target:=Vector2.ZERO if reduced or pointer==Vector2.ZERO else (pointer/Vector2(420.,262.5)-Vector2.ONE).limit_length()
	pan=pan.lerp(target,1.-exp(-4.*dt))
	drum.set_shader_parameter("clock",t)
	drum.set_shader_parameter("pan",pan)
	drum.set_shader_parameter("strength",.22 if reduced else 1.)
