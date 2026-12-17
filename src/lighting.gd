extends Node2D
## Arena surface and the GPU spark pool. No dependency on the simulation RNG.
const Sim = preload("res://src/simulation.gd")
const CAPACITY := 3072
const FLASH_GAIN := .84
const LAMPS := [Color("64bcff"),Color("42e9d6"),Color("ac87ff"),Color("ffbd50"),Color("ff753e")]
const VENTS := [Color("ff7424"),Color("61aaff"),Color("fa4371"),Color("9d55ff"),Color("ed2047")]
var turbine:=Sprite2D.new()
var reactor:=ShaderMaterial.new()
var floor_plane:=Sprite2D.new()
var sparks:=MultiMeshInstance2D.new()
var surface:=ShaderMaterial.new()
var stream:=ShaderMaterial.new()
var slots:=MultiMesh.new()
var index:=0
var shock:=Vector3(0,0,-1)
var simple:=false
var rand:=RandomNumberGenerator.new()
var paths:=PackedVector4Array()
var rays:=PackedVector4Array()
var pops:=PackedVector4Array()
var tints:=PackedVector3Array()
var marks: Array[Dictionary]=[]
var age_clock:=0.0
var lights: Array[Dictionary]=[]

func _ready() -> void:
	floor_plane.texture=preload("res://art/machined.png")
	floor_plane.centered=false
	floor_plane.scale=Vector2.ONE/3.0
	floor_plane.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	surface.shader=preload("res://shaders/foundry.gdshader")
	surface.set_shader_parameter("flow_tex",preload("res://art/vapour.png"))
	floor_plane.material=surface
	z_index=-2
	floor_plane.z_index=-1
	add_child(floor_plane)
	reactor.shader=preload("res://shaders/motor.gdshader")
	reactor.set_shader_parameter("flow_tex",preload("res://art/vapour.png"))
	turbine.texture=preload("res://art/halo.png")
	turbine.scale=Vector2.ONE*158./turbine.texture.get_width()
	turbine.material=reactor
	turbine.visible=false
	turbine.z_index=1
	turbine.show_behind_parent=false
	add_child(turbine)
	paths.resize(18)
	rays.resize(18)
	pops.resize(6)
	tints.resize(6)
	var chip:=QuadMesh.new()
	chip.size=Vector2(4,4)
	slots.transform_format=MultiMesh.TRANSFORM_2D
	slots.use_colors=true
	slots.use_custom_data=true
	slots.mesh=chip
	slots.instance_count=CAPACITY
	slots.custom_aabb=AABB(Vector3(-180,-180,-1),Vector3(1160,785,2))
	stream.shader=preload("res://shaders/sparks.gdshader")
	sparks.multimesh=slots
	sparks.material=stream
	sparks.z_index=1
	add_child(sparks)
	reset()

func reset() -> void:
	index=0
	shock.z=-1.
	lights.clear()
	marks.clear()
	queue_redraw()
	slots.visible_instance_count=0

func shower(t: float, at: Vector2, tint: Color, count: int, axis:=Vector2.ZERO, speed:=320.0) -> void:
	if simple: count=ceili(count*.28)
	for j in count:
		var v: Vector2
		if axis.is_zero_approx():
			v=Vector2.from_angle(rand.randf()*TAU)
		else:
			v=axis.rotated(rand.randfn(0.,.48))
		v*=rand.randf_range(.12,1.35)*speed
		var col:=tint.lerp(Color.WHITE,rand.randf_range(.0,.36))
		if j%5==0: col=Color("ff9934")
		slots.set_instance_transform_2d(index,Transform2D(0.,at))
		slots.set_instance_color(index,col)
		slots.set_instance_custom_data(index,Color(t,rand.randf_range(.19,.74),v.x,v.y))
		index=(index+1)%CAPACITY
		if slots.visible_instance_count!=CAPACITY:
			slots.visible_instance_count=index if index>0 else CAPACITY

func light(t: float, at: Vector2, color: Color, energy: float, radius: float) -> void:
	lights.push_front({"pos":at,"start":t,"col":color,"power":energy,"width":1./(radius*radius)})
	if lights.size()>6: lights.pop_back()

func illuminate(g: Sim, t: float, fraction: float, origin: Vector2) -> void:
	if not visible: return
	position=origin
	age_clock=t
	if marks.size() and t-marks.back().start<1.7: queue_redraw()
	var power:=.36 if simple else 1.
	var timeline:=g.seconds+fraction*Sim.DT
	var peak:=power*FLASH_GAIN
	var percussion:=exp(-fposmod(timeline,.5)*10.)*peak
	surface.set_shader_parameter("clock",timeline)
	surface.set_shader_parameter("kick",percussion)
	surface.set_shader_parameter("shock",Vector3(shock.x,shock.y,1. if simple else t-shock.z))
	surface.set_shader_parameter("intensity",power)
	stream.set_shader_parameter("clock",t)
	stream.set_shader_parameter("intensity",peak)
	var room:=g.room_index()
	var lamp: Color=LAMPS[room] if g.level==Sim.SYNTH else g.accent()
	var side: Color=VENTS[room] if g.level==Sim.SYNTH else Sim.VENTS[g.level-1]
	surface.set_shader_parameter("lamp",Vector3(lamp.r,lamp.g,lamp.b))
	surface.set_shader_parameter("side",Vector3(side.r,side.g,side.b))
	surface.set_shader_parameter("genre",g.level)
	surface.set_shader_parameter("density",g.arrangement*.25)
	surface.set_shader_parameter("pilot",g.old.lerp(g.pos,fraction))
	surface.set_shader_parameter("facing",g.pos.direction_to(g.aim))
	var core:=Vector3.ZERO
	turbine.visible=g.boss!=null and g.boss.hp>0
	if turbine.visible:
		var b:=g.boss
		turbine.position=b.old.lerp(b.pos,fraction)
		reactor.set_shader_parameter("clock",timeline)
		reactor.set_shader_parameter("genre",g.level)
		reactor.set_shader_parameter("accent",Vector3(lamp.r,lamp.g,lamp.b))
		reactor.set_shader_parameter("rage",1. if g.raging() else 0.)
		reactor.set_shader_parameter("strength",peak)
		reactor.set_shader_parameter("look",b.pos.direction_to(g.pos))
		reactor.set_shader_parameter("flash",clampf(b.flash*9.,0.,1.)*peak)
		core=Vector3(turbine.position.x,turbine.position.y,1. if g.raging() else .15)
	surface.set_shader_parameter("core",core)
	surface.set_shader_parameter("danger",g.warning)
	var ray_count:=0
	for l in g.trails:
		var col: Color=Sim.COLORS[l.ammo]
		var flash:=l.flash/.18
		var gain:=.59 if l.ammo==1 else 1.
		for tip in l.ends:
			paths[ray_count]=Vector4(l.origin.x,l.origin.y,tip.x,tip.y)
			rays[ray_count]=Vector4(col.r*gain,col.g*gain,col.b*gain,flash*flash*peak)
			ray_count+=1
	surface.set_shader_parameter("paths",paths)
	surface.set_shader_parameter("radiance",rays)
	surface.set_shader_parameter("count",ray_count)
	while lights.size() and t-lights.back().start>.38: lights.pop_back()
	for i in lights.size():
		var hit:=lights[i]
		var fade:=exp(-10.*(t-float(hit.start)))
		pops[i]=Vector4(hit.pos.x,hit.pos.y,hit.power*fade*peak,hit.width)
		tints[i]=Vector3(hit.col.r,hit.col.g,hit.col.b)
	surface.set_shader_parameter("pops",pops)
	surface.set_shader_parameter("tints",tints)
	surface.set_shader_parameter("impacts",lights.size())

func _draw() -> void:
	# Bake cooled marks into the cached draw list until the next kill.
	for m in marks:
		var heat:=maxf(0.,1.-(age_clock-float(m.start))*.64)
		var width: float=m.radius*2.35
		draw_set_transform(m.pos,m.angle)
		draw_texture_rect(preload("res://art/scorch.png"),Rect2(-Vector2.ONE*width,Vector2.ONE*width*2.),false)
		if heat>0.:
			width=m.radius
			draw_texture_rect(preload("res://art/halo.png"),Rect2(-Vector2.ONE*width,Vector2.ONE*width*2.),false,Color(Sim.PINK,heat*.45))
			for j in 6:
				var v:=Vector2.from_angle(j*2.31)*width
				draw_line(v*.36,v*(.58+sin(j)*.25),Color(Sim.GOLD,heat),1.,true)
