extends SceneTree
## Exercise the same input and projection paths as the playable scene.
const Main=preload("res://src/main.gd")
const Sim=preload("res://src/simulation.gd")
var failures:=0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL: ",message)

func _initialize() -> void:
	call_deferred("exercise")

func exercise() -> void:
	var scene:=Main.new()
	root.add_child(scene)
	scene.set_physics_process(false)
	scene.set_process(false)
	scene.muted=true
	scene.rig.simple=false
	var screen:=scene.global_transform*scene.SCREEN
	check(screen==Rect2(0,0,1920,1080),"wide layout covers the viewport")
	check(scene.SCREEN.get_center()==scene.OFFSET+Sim.CENTER,"arena and menus share a centre")
	check(scene.bloom.get_rect()==scene.SCREEN,"glow reaches all four edges")
	scene.pointer=scene.OFFSET+Sim.CENTER
	scene.action("start")
	var g:=scene.game
	check(g.world_size==Sim.OPEN_SIZE and g.capacity==1 and not g.test_run,"campaign defaults to open stage with scores")
	scene.action("home")
	scene.action("classic")
	check(g.world_size==Sim.OPEN_SIZE and g.capacity==6 and not g.test_run,"Quick Start defaults to open stage with scores")
	check(g.pos==g.aim and g.pos==Sim.OPEN_SIZE*.5,"spawn and pointer start at stage centre")
	check(g.trails.size()==2 and g.trails[0].ends[0].x>Sim.SIZE.x,"opening loops extend beyond the screen")
	var initial:=scene.view_corner
	g.moving=Vector2.RIGHT
	g.velocity=g.moving*Sim.RUN_SPEED
	scene.update_view(1.)
	check(scene.view_corner.x>initial.x+50. and scene.view_corner.y==initial.y,"lead while steering")
	g.incoming.clear()
	g.rng.seed=214
	var ahead:=0
	for i in 1024:
		var marker:=g.spawn_point()
		if marker.x>g.pos.x: ahead+=1
		check(marker.distance_to(g.pos+g.velocity*Sim.ARRIVAL_TICKS*Sim.DT)>=Sim.SPAWN_CLEARANCE,"clear projected path")
	check(ahead>600 and ahead<800,"prefer approaches ahead while retaining rear pressure")

	scene.rig.simple=true
	scene.update_view(2.)
	check(scene.view_corner.is_equal_approx(initial),"reduced effects disable lead")
	scene.rig.simple=false
	g.moving=Vector2.ZERO
	scene.update_view(2.)
	check(scene.view_corner.is_equal_approx(initial),"recoil alone cannot steer the camera")
	g.velocity=Vector2.ZERO
	scene.reset_view()
	var press:=InputEventMouseButton.new()
	press.position=scene.to_global(scene.pointer)
	press.button_index=MOUSE_BUTTON_MIDDLE
	press.pressed=true
	scene._input(press)
	var drag:=InputEventMouseMotion.new()
	drag.position=press.position-Vector2(300,120)
	scene._input(drag)
	check(scene.view_corner==initial+Vector2(150,60) and g.pos==g.aim,"drag keeps the world point under the cursor")
	check(g.trails.size()==2 and g.dash_left==0,"pan spends no ammo or dash")
	press.pressed=false
	press.position=drag.position
	scene._input(press)
	scene.update_view(.15)
	check(scene.view_corner.x>initial.x and scene.view_corner.x<initial.x+150.,"smooth return to follow")
	check(g.aim+scene.OFFSET-scene.view_corner==scene.pointer,"stationary cursor remains aligned during return")
	g.incoming.clear()
	g.trails.clear()
	g.pos=Vector2(1190,614)
	g.old=g.pos
	scene.update_view(1.)
	check(scene.timbre.position==scene.OFFSET-scene.view_corner,"positional audio follows view")
	press.button_index=MOUSE_BUTTON_LEFT
	press.position=scene.to_global(scene.OFFSET+g.pos-scene.view_corner+Vector2(110,0))
	press.pressed=true
	scene._input(press)
	check(g.trails.size()==1 and g.trails[0].ends[0]==Vector2(1595,614),"click fires up to actual right wall")
	g.dash_to_cursor=true
	scene.key_press(KEY_SPACE)
	for tick in 14: g.move()
	check(g.pos==Vector2(1300,614) and g.trails.is_empty(),"cursor dash and reclaim beyond original bounds")
	var bug:=g.spawn(g.pos+Vector2(18,12),"bug")
	g.hit(bug,1,false)
	check(g.orbs[0].pos==bug.pos,"XP stays at distant kill")
	g.collect_xp()
	check(g.xp==1,"XP collectible beyond original bounds")
	g.projectile_at(Vector2(1410,552),Vector2.RIGHT*120)
	g.enemies()
	check(g.bullets.size()==1,"projectiles survive outside the initial view")
	g.pos=g.world_size-Sim.EDGE
	g.old=g.pos
	scene.update_view(2.)
	check(scene.view_corner==Sim.OPEN_SIZE-Sim.SIZE,"camera stops at bottom right")
	for i in 50:
		var at:=g.spawn_point()
		check(Rect2(scene.view_corner,Sim.SIZE).has_point(at) and at.distance_to(g.pos)>=Sim.SPAWN_CLEARANCE,"local spawn near outer walls")
	g.pos=Sim.EDGE
	g.old=g.pos
	scene.update_view(2.)
	check(scene.view_corner==Vector2.ZERO,"camera stops at top left")
	scene.action("pause")
	scene._process(.5)
	check(scene.view_corner==Vector2.ZERO,"pause freezes camera")
	scene.action("pause")
	scene.action("skip")
	g.pick_delay=0
	scene.action("pick0")
	check(g.state=="play" and g.world_size==Sim.OPEN_SIZE and scene.view_corner==initial,"next set recentres")
	scene.action("skip")
	g.pick_delay=0
	scene.action("pick0")
	check(g.boss!=null and g.world_size==Sim.SIZE and scene.view_corner==Vector2.ZERO,"boss returns to a single screen")
	scene.action("again")
	check(g.open_stage and g.world_size==Sim.OPEN_SIZE and g.mode.quick,"restart preserves Quick Start")
	scene.action("home")
	g.open_stage=false
	scene.action("start")
	check(not g.open_stage and g.world_size==Sim.SIZE and g.capacity==1 and not g.test_run,"fixed campaign available")
	scene.action("home")
	scene.action("classic")
	check(not g.open_stage and not g.test_run and g.world_size==Sim.SIZE and scene.view_corner==Vector2.ZERO,"fixed Quick Start available")
	var touch:=InputEventScreenTouch.new()
	touch.position=scene.to_global(scene.OFFSET+Vector2(10,200))
	touch.pressed=true
	scene._input(touch)
	check(g.aim==Vector2(10,200),"touch aims in the left extension")
	var swipe:=InputEventScreenDrag.new()
	swipe.position=scene.to_global(scene.OFFSET+Vector2(Sim.SIZE.x-10,200))
	scene._input(swipe)
	check(g.aim==Vector2(Sim.SIZE.x-10,200),"drag aims in the right extension")
	scene.free()
	# Even muted boss loops need a mixer update to release their playback.
	var until:=Time.get_ticks_msec()+200
	while Time.get_ticks_msec()<until: await process_frame
	print("Open Stage failures: ",failures)
	quit(int(failures>0))
