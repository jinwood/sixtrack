extends SceneTree
## Headless coverage for the Phosphor renderer. No frames, saves or audio required.
const Sim=preload("res://src/simulation.gd")
const Shell=preload("res://phosphor/shell.gd")
const Main=preload("res://src/main.gd")
var failures:=0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL: ",message)

func area(face: PackedVector2Array) -> float:
	var twice:=0.
	for i in face.size(): twice+=face[i-1].cross(face[i])
	return absf(twice)*.5

func colour_gap(a: Color, b: Color) -> float:
	return Vector3(a.r-b.r,a.g-b.g,a.b-b.b).length()

func _initialize() -> void:
	call_deferred("exercise")

func exercise() -> void:
	var scene:=Main.new()
	root.add_child(scene)
	scene.muted=true
	scene.rig.simple=false
	for ticks in [4*Sim.QUARTER,3*Sim.QUARTER+1,Sim.ORB_LIFETIME]:
		check(scene.xp_tint(ticks)==Sim.MINT,"XP stays still before the warning")
	for beat in 3:
		check(scene.xp_tint(beat*Sim.QUARTER).a>.99,"XP bright on warning beat")
		check(scene.xp_tint((beat+.5)*Sim.QUARTER).a<.3,"XP blinks between warning beats")
	scene.rig.simple=true
	check(scene.xp_tint(Sim.QUARTER)==Sim.GOLD and scene.xp_tint(Sim.QUARTER/2)==Sim.GOLD,"reduced effects keep the warning steady")
	scene.rig.simple=false
	scene.view_rng.seed=12
	var g:=scene.game
	g.start("classic",21)
	g.trails.clear()
	g.incoming.clear()
	g.events.clear()
	g.pos=Vector2(100,200)
	g.aim=Vector2(700,200)
	g.modules.assign(["rail"])
	var state:=g.rng.state
	for genre in range(1,Sim.GENRES.size()+1):
		for kind in Sim.STATS:
			var actor:=Sim.Actor.new(Vector2(400,210),kind,Sim.STATS[kind])
			var total:=0.
			for face in Shell.faces(actor,.32,false,genre): total+=area(face)
			var broken:=0.
			for shard in Shell.break_apart(actor,.32,.68,Vector2.RIGHT,scene.view_rng,genre):
				broken+=area(shard.vertices)
			check(total>0. and is_equal_approx(total,broken),Sim.GENRES[genre-1]+" "+kind+" tiles its original shell")

	# One colour for each behaviour, whatever the palette or track.
	var kinds:=Sim.STATS.keys().filter(func(k): return k not in ["boss","shifter"]) # Odd Time keeps its gold hourglass.
	for index in scene.PALETTES.size():
		scene.use_palette(index)
		for i in kinds.size():
			var tint: Color=scene.shell_tint(kinds[i])
			for signal_ink: Color in [scene.RED,scene.MINT,scene.palette.beam,scene.palette.ship]:
				check(colour_gap(tint,signal_ink)>.3,"%s stands apart from shots, pickups and danger in %s"%[kinds[i],scene.palette.name])
			for j in i: check(colour_gap(tint,scene.shell_tint(kinds[j]))>.25,"%s and %s differ in %s"%[kinds[i],kinds[j],scene.palette.name])
			for key: String in Sim.SOUND_MODULES:
				check(colour_gap(tint,Sim.SOUND_MODULES[key])>.25,"%s module and %s differ in %s"%[key,kinds[i],scene.palette.name])
	scene.use_palette(0)
	# Only the bug's wings change with the genre.
	for kind: String in kinds:
		if kind=="bug": continue
		var actor:=Sim.Actor.new(Vector2(400,210),kind,Sim.STATS[kind])
		for genre in range(2,Sim.GENRES.size()+1):
			check(Shell.faces(actor,.32,false,genre)==Shell.faces(actor,.32,false),kind+" keeps its silhouette on every track")

	for i in 10: g.spawn(Vector2(150+45*i,208),"bug")
	g.fire()
	g.tick()
	check(g.mobs.is_empty() and g.orbs.size()==10,"piercing volley clears ten enemies before drawing")
	for e in g.events:
		if e.get("kind")=="mark":
			check(e.data.impulse==Vector2.RIGHT,"off-centre contact inherits the firing direction")
	scene.consume()
	var sparks:=scene.rig.slots
	check(sparks.visible_instance_count>1000 and sparks.visible_instance_count<sparks.instance_count,"ten bursts share the pool without overwriting the first kill")
	scene._process(.1)
	check(scene.rig.surface.get_shader_parameter("ripple_count")==8,"limit simultaneous waves")
	check(g.rng.state==state,"destruction consumes no spawn RNG")
	var frozen:=scene.now
	g.state="paused"
	scene._process(.5)
	check(scene.now==frozen,"pause freezes fragment and wave ages")
	g.state="play"
	scene._process(1.)
	check(scene.rig.surface.get_shader_parameter("ripple_count")==0,"waves expire")
	g.blast(g.pos,70.,false)
	scene.consume()
	scene._process(.01)
	check(scene.rig.surface.get_shader_parameter("ripple_count")==1,"empty blast still disturbs grid")
	scene.reset_effects()
	g.trails.clear()
	g.modules.assign(["fork","buckshot"])
	g.select_chamber(1)
	g.recoil=0.
	g.fire()
	var trail:=g.trails[0]
	g.dash(g.aim)
	g.tick()
	scene.consume()
	check(g.trails.is_empty() and g.reclaims==1,"dash recovers the branching trail")
	check(scene.fx.any(func(f): return f.kind=="recall" and f.data==trail and f.data.ends.size()==6),"recall keeps both fans of Fork and Buckshot")
	scene.reset_effects()
	var tank:=g.spawn(g.aim,"tank")
	g.hit(tank,1,false)
	scene.consume()
	check(sparks.visible_instance_count>0 and sparks.visible_instance_count<20 and scene.fx.is_empty(),"nonlethal hit only emits impact sparks")
	g.hit(tank,10,false)
	scene.consume()
	check(sparks.visible_instance_count>100,"lethal hit scatters a dense spray")
	scene.rig.simple=true
	scene._process(.01)
	check(scene.rig.stream.get_shader_parameter("reduced"),"reducing effects suppresses in-flight streaks")
	scene.reset_effects()
	check(sparks.visible_instance_count==0,"reset clears scheduled embers")
	g.hit(g.spawn(g.aim,"tank"),10,false)
	scene.consume()
	scene._process(.01)
	check(sparks.visible_instance_count>0 and sparks.visible_instance_count<30,"reduced kills keep a small impact")
	for f in scene.fx: check(f.kind!="fracture","no fracture in reduced mode")
	check(scene.rig.surface.get_shader_parameter("ripple_count")==0,"reduced mode clears waves")
	g.state="intro"
	for level in range(1,Sim.GENRES.size()+1):
		g.level=level
		scene._process(.1)
		check(scene.portrait.visible and not scene.rig.visible,"intro shows the core alone")
		check(scene.portrait.material.get_shader_parameter("genre")==level,"preview matches the upcoming boss")
	g.state="home"
	scene._process(.1)
	check(not scene.portrait.visible and scene.cylinder.visible,"title clears the boss preview")
	print("Phosphor failures: ",failures)
	quit(int(failures>0))
