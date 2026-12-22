extends Node2D
## Oscilloscope grid, boss rotor, lane warnings and spark pool. No dependency on the simulation RNG.
const Sim = preload("res://src/simulation.gd")
const Shell = preload("res://phosphor/shell.gd")
const CAPACITY := 3072
const FLASH_GAIN := .84
# Line and shadow colours for the floor of each track. Synth uses the palette alone.
# Stay off mint, gold and pure red, which mark pickups, timing and danger.
const FLOORS := [[],
	[Color("2f74ff"),Color("1fb6ff")], # Trance: glass blue.
	[Color("f08a35"),Color("c2528a")], # Dark Breakbeat: a smoky club.
	[Color("14dcb8"),Color("2a9be8")], # Dub Techno: deep water.
	[Color("b52be0"),Color("5a2cff")], # Dubstep: ultraviolet.
	[Color("ff8fb0"),Color("ffc878")]] # Orchestra: rose and gilt.
const TRACK_TINT := .85
var turbine:=Sprite2D.new()
var reflections: Array[Sprite2D]=[]
var reactor:=ShaderMaterial.new()
var floor_plane:=Sprite2D.new()
var sparks:=MultiMeshInstance2D.new()
var surface:=ShaderMaterial.new()
var lane_material:=ShaderMaterial.new()
var strips: Array[ColorRect]=[]
var stream:=ShaderMaterial.new()
var slots:=MultiMesh.new()
var index:=0
var simple:=false
var beam_ink:=Sim.ICE
var ship_ink:=Sim.ACID
var cast:=PackedVector3Array() # One colour for each boss.
var floor_inks:=[Color.WHITE,Color.WHITE] # Grid and rim from the palette.
var rand:=RandomNumberGenerator.new()
var paths:=PackedVector4Array()
var rays:=PackedVector4Array()
var pops:=PackedVector4Array()
var tints:=PackedVector3Array()
var lights: Array[Dictionary]=[]

func _ready() -> void:
	floor_plane.texture=preload("res://art/halo.png")
	floor_plane.centered=false
	floor_plane.scale=Sim.SIZE/floor_plane.texture.get_size()
	floor_plane.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	surface.shader=preload("res://phosphor/field.gdshader")
	floor_plane.material=surface
	z_index=-2
	floor_plane.z_index=-1
	add_child(floor_plane)
	lane_material.shader=preload("res://shaders/lanes.gdshader")
	reactor.shader=preload("res://phosphor/rotor.gdshader")
	turbine.texture=preload("res://art/halo.png")
	turbine.scale=Vector2.ONE*158./turbine.texture.get_width()
	turbine.material=reactor
	turbine.visible=false
	turbine.z_index=1
	turbine.show_behind_parent=false
	add_child(turbine)
	for i in 2:
		var copy:=turbine.duplicate() as Sprite2D
		copy.material=reactor
		add_child(copy)
		reflections.append(copy)
	move_child(turbine,-1)
	paths.resize(Sim.MAX_ROUNDS*Sim.Pulse.MAX_PATHS)
	rays.resize(Sim.MAX_ROUNDS*Sim.Pulse.MAX_PATHS)
	pops.resize(6)
	tints.resize(6)
	var chip:=QuadMesh.new()
	chip.size=Vector2(4,4)
	slots.transform_format=MultiMesh.TRANSFORM_2D
	slots.use_colors=true
	slots.use_custom_data=true
	slots.mesh=chip
	slots.instance_count=CAPACITY
	slots.custom_aabb=AABB(Vector3(-180,-180,-1),Vector3(Sim.OPEN_SIZE.x+360,Sim.OPEN_SIZE.y+360,2))
	stream.shader=preload("res://shaders/sparks.gdshader")
	sparks.multimesh=slots
	sparks.material=stream
	sparks.z_index=1
	add_child(sparks)
	reset()

func reset() -> void:
	index=0
	lights.clear()
	slots.visible_instance_count=0

func light_colour(tint: Color) -> Color:
	if tint==Sim.ICE: return beam_ink
	if tint==Sim.ACID: return ship_ink
	return tint

func shower(t: float, at: Vector2, tint: Color, count: int, axis:=Vector2.ZERO, speed:=320.0) -> void:
	tint=light_colour(tint)
	if simple: count=ceili(count*.28)
	for j in count:
		var v: Vector2
		if axis.is_zero_approx():
			v=Vector2.from_angle(rand.randf()*TAU)
		else:
			v=axis.rotated(rand.randfn(0.,.48))
		v*=rand.randf_range(.12,1.35)*speed
		var col:=tint.lerp(Color.WHITE,rand.randf_range(.0,.45))
		spark(t,at,col,v,rand.randf_range(.19,.74))

func spark(t: float, at: Vector2, col: Color, v: Vector2, life: float) -> void:
	slots.set_instance_transform_2d(index,Transform2D(0.,at))
	slots.set_instance_color(index,col)
	slots.set_instance_custom_data(index,Color(t,life,v.x,v.y))
	index=(index+1)%CAPACITY
	if slots.visible_instance_count!=CAPACITY:
		slots.visible_instance_count=index if index>0 else CAPACITY

func scatter(t: float, at: Vector2, tint: Color, pieces: Array[Shell.Shard], impulse: Vector2) -> void:
	# A wide spray from the core, then a narrower fan from each broken edge.
	# Negative lifetime selects streaks in the shared spark buffer.
	var angle:=rand.randf()*TAU
	const RADIAL_COUNT:=96
	for i in RADIAL_COUNT:
		var axis:=Vector2.from_angle(angle+(i+rand.randf())*TAU/RADIAL_COUNT)
		# Two shells of streaks. The colour says what just died.
		var v:=axis*(rand.randf_range(820.,1080.) if i%3 else rand.randf_range(240.,640.))+impulse*135.
		var col:=tint if i%6 else tint.lerp(Color.WHITE,.7)
		spark(t,at,col,v,-rand.randf_range(.62,1.28))
	for piece in pieces:
		var axis:=piece.velocity.normalized()
		for j in 10:
			var v:=axis.rotated(rand.randfn(0.,.15))*rand.randf_range(470.,1280.)
			var col:=tint.lerp(Color.WHITE,rand.randf()*.4)
			spark(t,at+piece.centre,col,v,-rand.randf_range(.44,1.08))
		# Schedule embers along the shard's flight without polling it every frame.
		for j in 7:
			var delay:=rand.randf_range(.06,.32)
			var origin:=at+piece.centre+piece.velocity*piece.travel(delay)
			var v:=axis.rotated(rand.randfn(0.,.62))*rand.randf_range(70.,260.)
			spark(t+delay,origin,tint.lerp(Color.WHITE,.24),v,-rand.randf_range(.26,.64))

func light(t: float, at: Vector2, color: Color, energy: float, radius: float) -> void:
	lights.push_front({"pos":at,"start":t,"col":color,"power":energy,"width":1./(radius*radius)})
	if lights.size()>6: lights.pop_back()

func update_lanes(g: Sim) -> void:
	var lanes:=g.encounter.lanes
	var count:=lanes.size() if turbine.visible else 0
	while strips.size()<count:
		var strip:=ColorRect.new()
		strip.mouse_filter=Control.MOUSE_FILTER_IGNORE
		strip.material=lane_material
		add_child(strip)
		strips.append(strip)
	for i in strips.size():
		strips[i].visible=i<count
		if i<count:
			strips[i].position=lanes[i].position
			strips[i].size=lanes[i].size
	if count==0: return
	# The whole bank fires together. Freeze the countdown with the simulation.
	var left:=g.encounter.lane_hit-g.frame
	lane_material.set_shader_parameter("lane_size",lanes[0].size)
	lane_material.set_shader_parameter("charge",1.-clampf(float(left)/Sim.WARNING_TICKS,0.,1.))
	lane_material.set_shader_parameter("impact",1.+float(left)/Sim.STEP if left<=0 else 0.)
	lane_material.set_shader_parameter("reduced",simple)

# The boss introduction and the arena share one material. Reset the damage
# and targeting uniforms when the core is on display between sets.
func tune_rotor(g: Sim, timeline: float, portrait:=false) -> void:
	var lamp:=g.accent()
	var flash:=0.
	var look:=Vector2.ZERO
	if not portrait:
		look=g.boss.pos.direction_to(g.pos)
		flash=g.boss.flash/Sim.PRISM_HIT_TIME if g.level==Sim.TRANCE else g.boss.flash*9.
	reactor.set_shader_parameter("clock",timeline)
	reactor.set_shader_parameter("volley_phase",.5 if portrait and simple else g.volley_phase())
	reactor.set_shader_parameter("genre",g.level)
	reactor.set_shader_parameter("accent",Vector3(lamp.r,lamp.g,lamp.b))
	reactor.set_shader_parameter("hue",cast[g.level-1])
	reactor.set_shader_parameter("cast",cast)
	reactor.set_shader_parameter("health",1. if portrait else clampf(g.boss.hp/g.boss_health(),0.,1.))
	reactor.set_shader_parameter("phrase",(g.song_frame%(2*Sim.BAR))/float(2*Sim.BAR))
	reactor.set_shader_parameter("rage",1. if not portrait and g.raging() else 0.)
	reactor.set_shader_parameter("strength",(.36 if simple else 1.)*FLASH_GAIN)
	reactor.set_shader_parameter("look",look)
	reactor.set_shader_parameter("flash",clampf(flash,0.,1.))

func illuminate(g: Sim, t: float, fraction: float, origin: Vector2, view:=Vector2.ZERO) -> void:
	if not visible: return
	position=origin
	floor_plane.scale=g.world_size/floor_plane.texture.get_size()
	surface.set_shader_parameter("world_size",g.world_size)
	surface.set_shader_parameter("open_stage",g.world_size!=Sim.SIZE)
	var power:=.36 if simple else 1.
	var timeline:=g.song_seconds+fraction*Sim.DT
	var peak:=power*FLASH_GAIN
	var percussion:=exp(-(g.song_frame-g.kick_start()+fraction)*Sim.DT*10.)*peak
	surface.set_shader_parameter("clock",timeline)
	surface.set_shader_parameter("rhythm_phase",Vector2(g.kick_phase(fraction),(g.bar_tick()+fraction)/g.bar_length))
	surface.set_shader_parameter("kick",percussion)
	surface.set_shader_parameter("intensity",power)
	stream.set_shader_parameter("clock",t)
	stream.set_shader_parameter("intensity",peak)
	stream.set_shader_parameter("reduced",simple)
	var lamp:=g.accent()
	surface.set_shader_parameter("genre",g.level)
	surface.set_shader_parameter("accent",Vector3(lamp.r,lamp.g,lamp.b))
	for i in 2:
		var tone: Color=floor_inks[i]
		if g.level!=Sim.SYNTH: tone=tone.lerp(FLOORS[g.level-1][i],TRACK_TINT)
		surface.set_shader_parameter(["floor_ink","floor_rim"][i],Vector3(tone.r,tone.g,tone.b))
	surface.set_shader_parameter("drift",Vector2.ZERO if simple else view)
	surface.set_shader_parameter("density",g.arrangement*.25)
	surface.set_shader_parameter("pilot",g.old.lerp(g.pos,fraction))
	var core:=Vector3.ZERO
	turbine.visible=g.boss!=null and g.boss.hp>0
	update_lanes(g)
	var prism:=g.encounter
	for i in reflections.size():
		var copy:=reflections[i]
		copy.visible=turbine.visible and not prism.reflections.is_empty()
		if copy.visible:
			copy.position=prism.reflections[i]
			copy.modulate.a=.85*smoothstep(0.,.5,prism.separation)
	if turbine.visible:
		var b:=g.boss
		turbine.position=b.old.lerp(b.pos,fraction)
		tune_rotor(g,timeline)
		core=Vector3(turbine.position.x,turbine.position.y,1. if g.raging() else .15)
	surface.set_shader_parameter("core",core)
	var ray_count:=0
	for l in g.trails:
		var col:=light_colour(l.pattern.tint)
		if l.orbit:
			# A soft light follows the lead record. Keep one slot per groove.
			var point:=l.orbit.previous[0].lerp(l.orbit.points[0],fraction)
			paths[ray_count]=Vector4(point.x,point.y,point.x,point.y)
			rays[ray_count]=Vector4(col.r,col.g,col.b,(.28+l.flash)*peak)
			ray_count+=1
			continue
		var flash:=l.flash/.18
		var gain:=1./sqrt(l.ends.size())
		for tip in (l.impacts if flash>0 and not l.impacts.is_empty() else l.ends):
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
		var tint:=light_colour(hit.col)
		tints[i]=Vector3(tint.r,tint.g,tint.b)
	surface.set_shader_parameter("pops",pops)
	surface.set_shader_parameter("tints",tints)
	surface.set_shader_parameter("impacts",lights.size())
