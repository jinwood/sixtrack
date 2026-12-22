extends "res://src/layout.gd"
## Shared Phosphor materials, colour settings and the effects clock.
const Sim=preload("res://src/simulation.gd")
const LIME:=Sim.ACID
const MINT:=Sim.MINT
const BLUE:=Sim.ICE
const RED:=Sim.PINK
const GOLD:=Sim.GOLD
const PURPLE:=Sim.VIOLET
const PAPER:=Color("f4f6ee")
const INK:=Color("09071a")
const GREY:=Color("bdb8d6")
const MONO:=preload("res://art/mono.ttf")
const HEAD:=preload("res://art/type.ttf")
const MID:=HORIZONTAL_ALIGNMENT_CENTER
const LEFT:=HORIZONTAL_ALIGNMENT_LEFT
const RIGHT:=HORIZONTAL_ALIGNMENT_RIGHT

const PALETTES:=[
	{"name":"ULTRAVIOLET", "night":Color("0d061c"), "grid":Color("8f4cff"), "rim":Color("5254ff"),
	 "beam":Color("c5a2ff"), "ship":Color("4cffff"), "enemy":Color("ff3182"), "tank":Color("ff8752"),
	 "shells":{"bug":Color("ff38a4"),"gun":Color("ffe83d"),"tank":Color("3f86ff"),"amp":Color("b04dff")}},
	{"name":"EMBER", "night":Color("120a0c"), "grid":Color("f96b2d"), "rim":Color("bc2966"),
	 "beam":Color("ffcb66"), "ship":Color("82faff"), "enemy":Color("ff355b"), "tank":Color("b783ff"),
	 "shells":{"bug":Color("ff38a4"),"gun":Color("ffb3f0"),"tank":Color("4b8dff"),"amp":Color("b04dff")}},
	{"name":"TIDAL", "night":Color("030e18"), "grid":Color("139fae"), "rim":Color("328cff"),
	 "beam":Color("4af2ff"), "ship":Color("ffe578"), "enemy":Color("ff4b39"), "tank":Color("ff2872"),
	 "shells":{"bug":Color("ff38a4"),"gun":Color("ffb3f0"),"tank":Color("4f7dff"),"amp":Color("a44dff")}}
]
const Shell=preload("res://phosphor/shell.gd")
# One hue per behaviour, in every palette and on every track. Nothing here may
# pass for danger red, pickup mint or timing gold. The Shifter is the exception.
# It only appears in Odd Time, where gold marks the meter it controls.
const SHELL_TINTS:={"dart":Color("ff7b1c"),"flanker":Color("a4ff24"),"shield":Color("e6f0ee"),"shifter":GOLD}
const BOSS_TINTS:=[Color("ff3d94"),Color("9adcff"),Color("4a83ff"),Color("ff7626"),Color("c55cff"),Color("ffd873")]
const DIM:=Color("463b64")
var palette_index:=0
var palette: Dictionary=PALETTES[0]
var palette_until:=-1.
var ink:=ShaderMaterial.new()
var ripples:=PackedVector4Array()
const RIPPLE_LIFE:=.76
const MAX_SHARDS:=108
var bloom:=ColorRect.new()
var portrait:=Sprite2D.new()
var hdr_auto:=true
var linear_canvas:=false
const MAX_HIGHLIGHT:=3.5

var cylinder:=preload("res://src/turntable.gd").new()
var rig:=preload("res://src/lighting.gd").new()
var now:=0.0
var fx: Array[Dictionary]=[]
var view_rng:=RandomNumberGenerator.new()

func setup_phosphor() -> void:
	for tint: Color in BOSS_TINTS: rig.cast.append(Vector3(tint.r,tint.g,tint.b))
	add_child(rig)
	add_child(cylinder)
	cylinder.position=SCREEN.position
	cylinder.scale=SCREEN.size/cylinder.texture.get_size()
	cylinder.drum.set_shader_parameter("screen_size",SCREEN.size)
	portrait.texture=rig.turbine.texture
	portrait.scale=rig.turbine.scale*.92
	portrait.material=rig.reactor
	portrait.position=Vector2(420,132)
	portrait.visible=false
	add_child(portrait)
	ink.shader=preload("res://phosphor/ink.gdshader")
	material=ink
	ripples.resize(8)
	bloom.position=SCREEN.position
	bloom.size=SCREEN.size
	bloom.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bloom.z_index=5
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://phosphor/glow.gdshader")
	bloom.material=mat
	add_child(bloom)

func use_palette(index: int) -> void:
	palette_index=index
	palette=PALETTES[index]
	var beam: Color=palette.beam
	var ship: Color=palette.ship
	rig.beam_ink=beam
	rig.ship_ink=ship
	rig.floor_inks=[palette.grid,palette.rim]
	ink.set_shader_parameter("signal_ink",Vector3(beam.r,beam.g,beam.b))
	ink.set_shader_parameter("pilot_ink",Vector3(ship.r,ship.g,ship.b))
	for key in ["night","grid","rim","beam","enemy","tank"]:
		var col: Color=palette[key]
		for mat: ShaderMaterial in [rig.surface,rig.reactor,cylinder.drum]:
			mat.set_shader_parameter("ink_"+key,Vector3(col.r,col.g,col.b))
	queue_redraw()

# Negotiate at runtime so X11, headless runs and SDR displays keep the
# original sRGB canvas. Support can change while moving between monitors.
func sync_output() -> void:
	var window:=get_window()
	var request:=hdr_auto and DisplayServer.window_is_hdr_output_supported(window.get_window_id())
	if request!=window.hdr_output_requested:
		window.hdr_output_requested=request
	if request!=linear_canvas or request!=window.use_hdr_2d:
		set_linear_canvas(request)

func set_linear_canvas(enabled: bool) -> void:
	linear_canvas=enabled
	get_window().use_hdr_2d=enabled
	for mat: ShaderMaterial in [ink,rig.surface,rig.reactor,rig.lane_material,cylinder.drum,bloom.material]:
		mat.set_shader_parameter("linear_canvas",enabled)

func update_glow(combat: bool, headroom: float) -> void:
	# A linear canvas still needs the final brightness limit with effects off.
	bloom.visible=not rig.simple or get_window().use_hdr_2d
	var gain:=.82 if rig.visible or cylinder.visible else .46
	bloom.material.set_shader_parameter("gain",0. if rig.simple else gain)
	var peak:=clampf(headroom,1.,MAX_HIGHLIGHT) if combat and not rig.simple else 1.
	bloom.material.set_shader_parameter("highlight_limit",peak)

func update_phosphor() -> void:
	if rig.visible:
		# Share the presentation clock with the sparks, including pause and reset.
		var count:=0
		if not rig.simple:
			for i in range(fx.size()-1,-1,-1):
				var f:=fx[i]
				if f.kind!="fracture": continue
				ripples[count]=Vector4(f.pos.x,f.pos.y,(now-f.start)/f.ttl,f.data.power)
				count+=1
				if count==ripples.size(): break
		rig.surface.set_shader_parameter("ripple_count",count)
		if count>0: rig.surface.set_shader_parameter("ripples",ripples)

func boss_tint(track:=0) -> Color:
	return BOSS_TINTS[(track if track>0 else game_track())-1]

func game_track() -> int: return Sim.SYNTH

func shell_tint(kind: String) -> Color:
	if kind=="boss": return boss_tint()
	return palette.shells.get(kind,SHELL_TINTS.get(kind,palette.enemy))

func restore_palette(label: String) -> void:
	for index in PALETTES.size():
		if PALETTES[index].name==label:
			use_palette(index)
			return
	use_palette(0)
