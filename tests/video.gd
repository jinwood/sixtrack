extends SceneTree
## Run with a temporary XDG_DATA_HOME so the smoke test never edits player saves.
const Main=preload("res://src/main.gd")
var failures:=0

func check(condition: bool, label: String) -> void:
	if not condition:
		failures+=1
		printerr("FAIL: ",label)

func _initialize() -> void:
	call_deferred("verify")

func collect_last_orb(scene: Main) -> void:
	var g:=scene.game
	g.xp=g.xp_goal()-1
	g.hit(g.spawn(g.pos,"bug"),1,false)
	scene._physics_process(scene.Sim.DT)

func prism_pixels(scene: Main) -> Array:
	# Hold time and interpolation fixed so only the damage shader can change.
	scene.rig.illuminate(scene.game,scene.now,1.,scene.OFFSET)
	scene.queue_redraw()
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var samples: Array=[]
	for sprite in [scene.rig.turbine,scene.rig.reflections[0],scene.rig.reflections[1]]:
		var center:=Vector2i(sprite.get_viewport_transform()*sprite.global_position)
		samples.append(image.get_region(Rect2i(center-Vector2i(24,24),Vector2i(48,48))).get_data())
	return samples

func combat_pixels(scene: Main) -> Array:
	scene.queue_redraw()
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	var samples: Array=[]
	var player:=scene.game.pos+scene.OFFSET
	# Sample the meter, arena edge, damage label and ship on the same frame.
	for region: Rect2 in [Rect2(20,8,110,36),Rect2(300,50,60,3),
			Rect2(player-Vector2(24,54),Vector2(48,16)),Rect2(player-Vector2.ONE*24,Vector2.ONE*48)]:
		var rect:=scene.get_viewport_transform()*scene.global_transform*region
		samples.append(image.get_region(Rect2i(rect)).get_data())
	return samples

func check_damage(scene: Main) -> void:
	scene.set_process(false)
	scene.set_physics_process(false)
	scene.reset_effects()
	var g:=scene.game
	for reduced in [false,true]:
		scene.rig.simple=reduced
		g.start("classic",123)
		scene._process(0.)
		var before:=await combat_pixels(scene)
		g.cooldown=g.dash_cooldown()*.5
		check(before==await combat_pixels(scene),"dash recharge leaves the ship and HUD unchanged")
		g.injure()
		var after:=await combat_pixels(scene)
		check(before[0]!=after[0],"health meter reacts to damage")
		check(before[1]!=after[1] and before[2]!=after[2],"hit is visible at the edge and beside the ship")
		g.hurt=0.
		g.invulnerable=0.
		var settled:=await combat_pixels(scene)
		check(before[0]!=settled[0] and before.slice(1)==settled.slice(1),"only the missing HP persists")

func check_lanes(scene: Main) -> void:
	scene.set_physics_process(false)
	scene.action("boss3")
	var g:=scene.game
	g.invulnerable=6.
	g.boss.hp=1
	var rig:=scene.rig
	for horizontal in [false,true]:
		rig.simple=horizontal
		for i in scene.Sim.BAR:
			g.tick()
			if g.frame%scene.Sim.QUARTER!=0: continue
			rig.illuminate(g,scene.now,1.,scene.OFFSET)
			var lanes:=g.encounter.lanes
			if g.frame%scene.Sim.BAR==scene.Sim.QUARTER:
				for strip in rig.strips: check(not strip.visible,"lanes clear after the strike")
				continue
			check(not lanes.is_empty() and rig.strips.size()>=lanes.size(),"lane warning is present")
			for j in lanes.size():
				var strip:=rig.strips[j]
				check(strip.visible and strip.get_rect().is_equal_approx(lanes[j]),"warning matches the damage area")
				check((strip.size.x>strip.size.y)==horizontal,"lane orientation follows the attack")
			var left:=g.encounter.lane_hit-g.frame
			check(rig.lane_material.get_shader_parameter("charge")==1.-float(left)/scene.Sim.WARNING_TICKS,"two beat countdown")
			check(rig.lane_material.get_shader_parameter("impact")==float(left==0),"strike on the downbeat")
			check(rig.lane_material.get_shader_parameter("reduced")==rig.simple,"lane effects follow F6")

func check_maestro(scene: Main) -> void:
	scene.set_physics_process(false)
	for reduced in [false,true]:
		scene.action("boss6")
		scene.rig.simple=reduced
		var g:=scene.game
		g.boss.hp=1
		g.invulnerable=6.
		for i in 3*scene.Sim.QUARTER+scene.Sim.STEP: g.tick()
		await process_frame
		await RenderingServer.frame_post_draw
		check(scene.rig.strips[0].visible and g.encounter.wave_radius>0.,"lanes and shockwave overlap")
		for copy in scene.rig.reflections:
			check(copy.visible and copy.modulate.a<1.,"Maestro copies remain distinct during the lane attack")
		for i in scene.Sim.BAR: g.tick()
		await process_frame
		await RenderingServer.frame_post_draw
		check(not scene.rig.strips[0].visible and not scene.rig.reflections[0].visible,"split and lanes clear before crossfire")
		check(g.warning>=0 and not g.encounter.teeth.is_empty(),"crossfire warning overlaps the sweep")

func check_cards(scene: Main) -> void:
	scene.set_physics_process(false)
	scene.set_process(false)
	scene.reset_effects()
	var g:=scene.game
	g.start("classic",123)
	g.build.assign(["heavy","double","spread"])
	g.draft()
	g.pick_delay=0
	var original:=g.build.duplicate()
	var cards: Array=g.catalog.mods.keys()
	var entries: Array=g.catalog.mods.values()+g.catalog.modules.values()
	for entry in entries:
		var label: String=entry.get("title",entry.get("name",""))
		check(not label.is_empty() and scene.HEAD.get_string_size(label.to_upper(),scene.LEFT,-1,54).x<=392,"card title fits "+label)
		check(not entry.description.is_empty() and scene.MONO.get_string_size(entry.description,scene.LEFT,-1,24).x<=392,"card hint fits "+label)
	for reduced in [false,true]:
		scene.rig.simple=reduced
		for i in range(0,cards.size(),3):
			g.offers.assign(cards.slice(i,i+3))
			g.relic=g.catalog.mods[g.offers[0]].relic
			scene.queue_redraw()
			await RenderingServer.frame_post_draw
			check(g.build==original,"showing cards leaves the build untouched")
			for j in g.offers.size():
				scene.pointer=Vector2(537-117*g.offers.size()+234*j,250)
				check(scene.hovered()=="pick%d"%j,"reward selectable by its record")
	g.level=scene.Sim.CHIP
	g.draft_modules()
	g.pick_delay=0
	var keys: Array=g.catalog.modules.keys()
	for i in [0,3]:
		g.offers.assign(keys.slice(i,i+3))
		scene.queue_redraw()
		await RenderingServer.frame_post_draw
		check(g.build==original and g.modules.is_empty(),"module preview preserves both loadouts")
		scene.pointer=Vector2(420,440)
		check(scene.hovered()=="pass_module","module pass available")
	scene.key_press(KEY_0)
	check(g.state=="play" and g.level==scene.Sim.METAL and g.modules.is_empty() and g.build==original,"pass keeps relics and leaves slot empty")

func verify() -> void:
	if FileAccess.file_exists("user://sixtrack.cfg") or DisplayServer.get_name()=="headless":
		printerr("Use a fresh temporary XDG_DATA_HOME and a graphical display.")
		quit(2)
		return
	var scene:=Main.new()
	root.add_child(scene)
	check(Engine.max_fps==0 and not scene.vsync,"default uncapped")
	scene.key_press(KEY_F5)
	await process_frame
	check(DisplayServer.window_get_vsync_mode()==DisplayServer.VSYNC_ENABLED,"VSync on")
	for i in 6: scene.key_press(KEY_F4)
	check(Engine.max_fps==200,"200 FPS cap")
	scene.key_press(KEY_F6)
	scene.key_press(KEY_F7)
	scene.key_press(KEY_F8)
	check(scene.game.god_mode,"F8 enables god mode")
	scene.free()
	scene=Main.new()
	root.add_child(scene)
	check(scene.vsync and scene.rig.simple and Engine.max_fps==200,"restored settings")
	check(scene.game.dash_to_cursor,"restored cursor dash preference")
	check(not scene.game.god_mode,"god mode resets on launch")
	scene.key_press(KEY_F5)
	await process_frame
	check(DisplayServer.window_get_vsync_mode()==DisplayServer.VSYNC_DISABLED and Engine.max_fps==200,"VSync off, cap retained")
	for i in 3: scene.key_press(KEY_F4)
	check(Engine.max_fps==0,"cap wraps to uncapped")
	scene.muted=true
	scene.action("start")
	scene.pointer=Vector2(740,210)+scene.OFFSET
	scene.game.aim=Vector2(250,120)
	var start:=scene.game.pos
	var capped:=start+start.direction_to(Vector2(740,210))*150.
	scene.key_press(KEY_SPACE)
	for i in 26: scene._physics_process(scene.Sim.DT)
	check(scene.game.pos.distance_to(capped)<.01,"Space aims at the cursor after auto-aim but stays capped")
	collect_last_orb(scene)
	scene.key_press(KEY_1)
	check(scene.game.state=="complete" and scene.game.capacity==1,"XP splash precedes ammo")
	for i in scene.Sim.SET_CLEAR_TICKS: scene._physics_process(scene.Sim.DT)
	check(scene.game.state=="reward" and scene.game.build.is_empty(),"ammo only on first clear")
	for i in scene.Sim.REWARD_TICKS: scene._physics_process(scene.Sim.DT)
	check(scene.game.wave==1 and scene.game.capacity==2,"second set starts without a pick")
	collect_last_orb(scene)
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	click.position=Vector2(400,450)
	await RenderingServer.frame_post_draw
	scene._input(click)
	scene.key_press(KEY_1)
	check(scene.game.state=="complete" and scene.game.offers.is_empty(),"XP splash precedes upgrades and ignores input")
	for i in scene.game.reward_left: scene._physics_process(scene.Sim.DT)
	await process_frame
	await RenderingServer.frame_post_draw
	scene._input(click)
	scene.key_press(KEY_1)
	check(scene.game.state=="draft" and scene.game.build.is_empty(),"new cards reject mouse and keyboard")
	for i in scene.Sim.PICK_DELAY: scene._physics_process(scene.Sim.DT)
	await process_frame
	await RenderingServer.frame_post_draw
	scene._input(click)
	check(scene.game.wave==2 and scene.game.state=="play" and scene.game.build.size()==1,"pick begins third set")
	scene.game.wave=scene.game.set_count()
	scene.game.start_room()
	scene.game.hit(scene.game.boss,100,true)
	for i in 130: scene._physics_process(scene.Sim.DT)
	await process_frame
	await RenderingServer.frame_post_draw
	scene._input(click)
	scene.key_press(KEY_1)
	check(scene.game.state=="complete" and scene.game.level==1,"track complete ignores picks")
	for i in scene.game.reward_left: scene._physics_process(scene.Sim.DT)
	await process_frame
	await RenderingServer.frame_post_draw
	scene._input(click)
	scene.key_press(KEY_1)
	check(scene.game.state=="draft" and scene.game.relic and scene.game.build.size()==1,"boss clicks cannot select a relic")
	for i in scene.Sim.PICK_DELAY: scene._physics_process(scene.Sim.DT)
	scene.key_press(KEY_1)
	check(scene.game.state=="module" and scene.game.build.size()==2,"keep relic before choosing module")
	click.position=Vector2(1308,450)
	await process_frame
	await RenderingServer.frame_post_draw
	scene._input(click)
	scene.key_press(KEY_2)
	check(scene.game.state=="module","relic input cannot carry into module choice")
	for i in scene.Sim.PICK_DELAY: scene._physics_process(scene.Sim.DT)
	await process_frame
	await RenderingServer.frame_post_draw
	scene.key_press(KEY_4)
	check(scene.game.state=="module","unlisted module keys ignored")
	var selected:=scene.game.offers[2]
	scene._input(click)
	check(scene.game.level==2 and scene.game.state=="play" and scene.game.modules==[selected],"card installs module")
	scene.key_press(KEY_1)
	scene.key_press(KEY_Q)
	click.button_index=MOUSE_BUTTON_WHEEL_UP
	scene._input(click)
	check(scene.game.modules==[selected],"combat keys and wheel cannot swap modules")
	scene.action("pause")
	scene.action("god_mode")
	scene.action("pause")
	check(scene.game.test_run and scene.game.god_mode,"pause toggle marks test run")
	scene.key_press(KEY_F8)
	scene.game.score=20000
	scene.game.state="win"
	scene.consume()
	check(scene.record==0,"test run leaves personal best alone")
	scene.action("again")
	check(scene.game.modules.is_empty(),"retries begin with Pulse")
	scene.game.level=scene.Sim.ORCHESTRA
	scene.game.wave=scene.game.set_count()
	scene.game.start_room()
	scene.game.hit(scene.game.boss,scene.game.boss_health(),true)
	for i in 130: scene._physics_process(scene.Sim.DT)
	check(scene.game.state=="complete" and scene.record==0,"final splash precedes victory")
	scene.game.score=1000
	for i in scene.game.reward_left: scene._physics_process(scene.Sim.DT)
	check(scene.game.state=="win" and scene.record==1000,"final splash advances to victory and updates personal best")
	scene.action("home")
	await process_frame
	await RenderingServer.frame_post_draw
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=Vector2(258,760)
	scene._input(click)
	check(scene.game.state=="rush_menu","boss rush opens from title")
	for key in ["fork","rattle","buckshot","vinyl"]: scene.action("socket_"+key)
	check(scene.practice_modules==["fork","rattle","buckshot"],"three practice modules maximum")
	scene.action("socket_rattle")
	scene.action("socket_vinyl")
	scene.action("rounds")
	scene.key_press(KEY_2)
	check(scene.game.practice and scene.game.level==2 and scene.game.capacity==1 and scene.game.modules==["fork","buckshot","vinyl"],"numbered boss with chosen loadout")
	scene.game.invulnerable=10.
	for i in scene.Sim.BAR: scene._physics_process(scene.Sim.DT)
	await process_frame
	await RenderingServer.frame_post_draw
	check(not scene.rig.reflections[0].visible,"solo opening in practice")
	for i in 2*scene.Sim.BAR: scene._physics_process(scene.Sim.DT)
	await process_frame
	await RenderingServer.frame_post_draw
	for copy in scene.rig.reflections:
		check(copy.visible and copy.modulate.a>=.8 and copy.modulate.a<1.,"Prism copies stay slightly translucent in reduced effects")
	scene.set_physics_process(false)
	scene.set_process(false)
	for reduced in [false,true]:
		scene.rig.simple=reduced
		scene.game.boss.flash=0.
		var before:=await prism_pixels(scene)
		scene.game.hit(scene.game.boss,1,false)
		var after:=await prism_pixels(scene)
		check(before[0]!=after[0],"Prism reacts to damage")
		check(before[1]==after[1] and before[2]==after[2],"both reflections ignore the hit")
	scene.set_process(true)
	scene.set_physics_process(true)
	scene.key_press(KEY_ESCAPE)
	scene.key_press(KEY_R)
	check(scene.game.state=="play" and scene.game.frame==0 and scene.game.bullets.is_empty(),"R retries without menu")
	scene.game.hit(scene.game.boss,200,true)
	for i in 365: scene._physics_process(scene.Sim.DT)
	check(scene.game.state=="win" and scene.record==1000,"practice leaves personal best unchanged")
	scene.action("rush_menu")
	scene.key_press(KEY_ENTER)
	check(scene.game.boss!=null and scene.game.rush and not scene.game.practice and scene.game.level==1,"enter starts full rush")
	scene.action("home")
	scene.action("start")
	check(not scene.game.test_run and not scene.game.rush and not scene.game.boss,"campaign restores record eligibility")
	var skip:=InputEventKey.new()
	skip.keycode=KEY_F9
	skip.pressed=true
	scene._input(skip)
	check(scene.game.test_run and scene.game.wave==1 and scene.game.capacity==2,"F9 skips to next set")
	skip.echo=true
	scene._input(skip)
	check(scene.game.state=="play" and scene.game.wave==1,"holding F9 cannot skip twice")
	scene.key_press(KEY_F9)
	check(scene.game.state=="draft" and not scene.game.relic,"F9 preserves draft")
	scene.action("start")
	scene.game.level=scene.Sim.ORCHESTRA
	scene.game.wave=scene.game.set_count()
	scene.game.start_room()
	scene.game.score=90000
	scene.key_press(KEY_F9)
	check(scene.game.state=="win" and scene.record==1000,"F9 cannot replace personal best")
	check_lanes(scene)
	await check_maestro(scene)
	await check_cards(scene)
	await check_damage(scene)
	scene.free()
	# Allow the dummy mixer to release the looping streams before shutdown.
	await create_timer(.2).timeout
	print("Video settings failures: ",failures)
	quit(failures)
