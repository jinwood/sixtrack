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
	g.open_stage=false
	for reduced in [false,true]:
		scene.rig.simple=reduced
		g.start("classic",123)
		scene.reset_view()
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
	scene._process(0.) # Sync arena visibility even when the last rendered frame was a menu.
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
		for rank in range(1,scene.Sim.MAX_TIER+1 if entry.has("per_tier") else 2):
			for weapon in scene.Sim.Pulse.WEAPONS:
				var hint:=scene.item_description(entry,weapon,rank)
				var equipped:=scene.item_description(entry,weapon,rank,true)
				check(not hint.is_empty() and "{" not in hint and scene.MONO.get_string_size(hint,scene.LEFT,-1,24).x<=392,"card hint fits "+label+" "+hint)
				check(scene.MONO.get_string_size(equipped,scene.LEFT,-1,20).x<=316,"pause hint fits "+label+" "+equipped)
	for rank in range(1,scene.Sim.MAX_TIER+1):
		check(scene.item_description(g.catalog.mods.reach,"pulse",rank)=="Dash %d%% farther."%(10*rank),"Stretch previews the total bonus")
	check(scene.item_description(g.catalog.mods.sustain,"pulse",5)=="XP lasts 3s longer.","Sustain shows time added to the base duration")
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
	g.level=scene.Sim.DARK_BREAKBEAT
	g.draft_modules()
	g.pick_delay=0
	var keys: Array=g.catalog.modules.keys()
	for cards_in_row in [keys.slice(0,3),keys.slice(3,6),["saber","fork","lance"],["rail","saber","vinyl"]]:
		g.offers.assign(cards_in_row)
		scene.queue_redraw()
		await RenderingServer.frame_post_draw
		check(g.build==original and g.modules.is_empty(),"module preview preserves both loadouts")
		for i in 3:
			scene.pointer=Vector2(186+234*i,250)
			check(scene.hovered()=="pick%d"%i,"chips and swaps share one numbered row")
		scene.pointer=Vector2(420,468)
		check(scene.hovered()=="pass_module","module pass available")
	check(not scene.buttons.any(func(b): return b.key.begins_with("chamber_")),"module deals modify the whole weapon")
	g.modules.assign(["fork","rail","vinyl"])
	g.draft_modules()
	g.pick_delay=0
	scene.queue_redraw()
	await RenderingServer.frame_post_draw
	for i in 2:
		scene.pointer=Vector2(303+234*i,250)
		check(scene.hovered()=="pick%d"%i,"a full rack centres the two swaps")
	scene.key_press(KEY_0)
	check(g.state=="play" and g.level==scene.Sim.DUB_TECHNO and g.modules==["fork","rail","vinyl"] and g.build==original,"pass keeps chips and relics")

# Exercise the floating-point canvas even when the test display is SDR.
# Hold the same frame while changing only the available highlight range.
func check_hdr(scene: Main) -> void:
	if RenderingServer.get_rendering_device()==null: return
	scene.set_process(false)
	scene.set_physics_process(false)
	scene.muted=true
	scene.action("boss2")
	scene.game.aim=scene.game.boss.pos
	scene.game.fire()
	scene.consume()
	scene._process(.01)
	scene.set_linear_canvas(true)
	for limit: float in [1.,2.,8.]:
		scene.update_glow(true,limit)
		await RenderingServer.frame_post_draw
		var image:=root.get_texture().get_image()
		check(image.get_format() in [Image.FORMAT_RGBH,Image.FORMAT_RGBAH],"16-bit floating point canvas")
		var peak:=0.
		var hud:=0.
		for y in range(0,image.get_height(),4):
			for x in range(0,image.get_width(),4):
				var c:=image.get_pixel(x,y)
				var intensity:=maxf(c.r,maxf(c.g,c.b))
				peak=maxf(peak,intensity)
				if y<image.get_height()*.09 or y>image.get_height()*.91:
					hud=maxf(hud,intensity)
		check(hud<=1.001,"HUD stays within SDR white")
		check(peak<=minf(limit,scene.MAX_HIGHLIGHT)+.001,"honour display and game limits")
		if limit>1.: check(peak>1.1,"combat uses HDR highlights")
	scene.rig.simple=true
	scene.update_glow(true,4.)
	check(scene.bloom.material.get_shader_parameter("highlight_limit")==1.,"reduced effects limit highlights")
	scene.rig.simple=false
	scene.update_glow(false,4.)
	check(scene.bloom.material.get_shader_parameter("highlight_limit")==1.,"menus limit highlights")
	scene.set_linear_canvas(false)
	scene.set_process(true)
	scene.set_physics_process(true)

func click_practice(scene: Main, key: String, double_click:=false) -> void:
	scene.queue_redraw()
	await RenderingServer.frame_post_draw
	for button in scene.buttons:
		if button.key!=key: continue
		var click:=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.double_click=double_click
		click.position=scene.get_global_transform()*button.rect.get_center()
		click.pressed=true
		scene._input(click)
		click.pressed=false
		scene._input(click)
		return
	check(false,"missing practice button "+key)

func check_weapon_picker(scene: Main) -> void:
	var g:=scene.game
	await click_practice(scene,"start")
	check(g.weapon=="pulse" and g.capacity==1,"Standard starts with Pulse")
	for key in [KEY_E,KEY_TAB]: scene.key_press(key)
	check(g.weapon=="pulse" and g.trails.is_empty(),"no alternate attack or hot swap")
	g.rng.seed=19 # Both requested replacements roll in sequence.
	for key in ["saber","lance"]:
		g.level=1 if key=="saber" else 3
		g.wave=g.set_count()
		g.start_room()
		scene.key_press(KEY_F9)
		for i in scene.Sim.PICK_DELAY: scene._physics_process(scene.Sim.DT)
		scene.key_press(KEY_1)
		check(g.state=="module" and key in g.offers,"relic leads to replacement choices")
		var index:=g.offers.find(key)
		scene.key_press(KEY_1+index)
		check(g.state=="module","no early key swap")
		for i in scene.Sim.PICK_DELAY: scene._physics_process(scene.Sim.DT)
		if key=="saber": await click_practice(scene,"pick%d"%index)
		else: scene.key_press(KEY_1+index)
		check(g.weapon==key and g.state=="play" and g.modules.is_empty(),"replacement costs one chip draft")
		scene.key_press(KEY_TAB)
		scene.action("weapon_pulse")
		check(g.weapon==key,"cannot switch in combat")
	scene.action("home")
	await click_practice(scene,"rush_menu")
	await click_practice(scene,"socket_vinyl")
	for weapon in ["saber","lance"]:
		await click_practice(scene,"weapon_"+weapon)
		await click_practice(scene,"rush" if weapon=="saber" else "boss2")
		check(g.weapon==weapon and g.modules==["vinyl"],"melee and Pulse chips coexist in Boss Rush")
		var click:=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.position=scene.to_global(Vector2(420,183))
		click.pressed=true
		scene._input(click)
		click.pressed=false
		scene._input(click)
		check(g.trails.size()==1 and g.trails[0].pattern.blade==weapon and not g.trails[0].orbit,"left click uses "+weapon)
		scene.key_press(KEY_R)
		check(g.weapon==weapon and g.trails.is_empty(),"retry keeps "+weapon)
		scene.key_press(KEY_ESCAPE)
		scene._process(.01)
		check(not scene.rig.visible and not scene.rig.sparks.visible,"pause hides all combat lighting and sparks")
		scene.action("weapon_pulse")
		scene.key_press(KEY_TAB)
		check(g.weapon==weapon,"pause cannot replace the equipped weapon")
		scene.key_press(KEY_ESCAPE)
		scene._process(.01)
		check(scene.rig.visible and g.weapon==weapon,"resume with the same weapon")
		scene.key_press(KEY_F)
		check(g.trails.size()==1 and g.trails[0].pattern.blade==weapon and g.trails[0].pattern.loop_bonus==1.,"F uses the melee version of Vinyl")
		scene.key_press(KEY_ESCAPE)
		await click_practice(scene,"rush_menu")
	await click_practice(scene,"socket_vinyl")
	await click_practice(scene,"weapon_pulse")
	scene.action("home")

func check_practice_picker(scene: Main) -> void:
	var g:=scene.game
	var track:=1
	for key in g.catalog.modules:
		await click_practice(scene,"socket_"+key)
		await click_practice(scene,"socket_"+key,true)
		check(scene.practice_modules==[key],"selected chip "+key)
		await click_practice(scene,"boss%d"%track)
		check(g.mode.practice and g.level==track and g.modules==[key],"single boss equips "+key)
		var shot:=InputEventMouseButton.new()
		shot.button_index=MOUSE_BUTTON_LEFT
		shot.position=scene.get_global_transform()*Vector2(620,245)
		shot.pressed=true
		scene._input(shot)
		shot.pressed=false
		scene._input(shot)
		check(g.trails.size()==1,"first practice shot "+key)
		if not g.trails.is_empty():
			var trail:=g.trails[0]
			match key:
				"fork": check(trail.ends.size()==2,"Fork fires two beams")
				"press": check(trail.pattern.damage==2.5,"Press fires a heavy shot")
				"rail": check(trail.pattern.piercing,"Rail pierces")
				"rattle": check(trail.pattern.waves==3,"Rattle fires a burst")
				"vinyl": check(trail.orbit!=null,"Vinyl fires an orbit")
				"buckshot": check(trail.ends.size()==3,"Buckshot fires three pellets")
		scene.key_press(KEY_R)
		check(g.modules==[key],"practice retry retains "+key)
		scene.key_press(KEY_ESCAPE)
		await click_practice(scene,"rush_menu")
		await click_practice(scene,"socket_"+key)
		check(scene.practice_modules.is_empty(),"chip toggles off "+key)
		track+=1

func check_loop_picker(scene: Main) -> void:
	scene.set_physics_process(false)
	var g:=scene.game
	var best:=scene.record
	await click_practice(scene,"loop4")
	check(g.mode.quick and g.capacity==6 and g.trails.is_empty() and g.on_beat(g.nearest_beat()),"six loaded rounds with beat scoring")
	check(g.mode.loop_beats==4 and g.period()==16 and g.test_run,"full-bar playtest")
	var opening:=g.incoming.map(func(m): return m.pos)
	g.aim=g.pos+Vector2.RIGHT
	g.fire()
	scene.key_press(KEY_R)
	check(g.mode.loop_beats==4 and g.trails.is_empty() and g.attempts==0,"retry keeps the loop setting")
	scene.key_press(KEY_ESCAPE)
	await click_practice(scene,"loop2")
	check(g.mode.loop_beats==2 and g.period()==8 and g.test_run,"pause restarts with a half bar")
	check(not opening.is_empty() and opening==g.incoming.map(func(m): return m.pos),"both versions share the opening formation")
	g.score=best+100
	g.state="lost"
	scene.consume()
	check(scene.record==best,"loop playtests leave the record alone")
	scene.key_press(KEY_4)
	check(g.mode.loop_beats==4 and g.state=="play" and g.score==0,"compare from results")
	scene.key_press(KEY_ESCAPE)
	await click_practice(scene,"playtests")
	scene.key_press(KEY_2)
	check(g.mode.loop_beats==2,"keyboard starts the reference version")
	scene.key_press(KEY_ESCAPE)
	await click_practice(scene,"playtests")
	scene.set_physics_process(true)

func verify() -> void:
	if FileAccess.file_exists("user://sixtrack.cfg") or DisplayServer.get_name()=="headless":
		printerr("Use a fresh temporary XDG_DATA_HOME and a graphical display.")
		quit(2)
		return
	var scene:=Main.new()
	root.add_child(scene)
	await RenderingServer.frame_post_draw
	check(root.content_scale_size==Vector2i(1920,1080),"16:9 game viewport")
	check(ProjectSettings.get_setting("display/window/size/window_width_override")==1280 and
		ProjectSettings.get_setting("display/window/size/window_height_override")==720,"16:9 launch window")
	if root.size.x*9==root.size.y*16:
		var canvas:=scene.get_viewport_transform()*scene.global_transform*scene.SCREEN
		check(canvas.is_equal_approx(Rect2(Vector2.ZERO,Vector2(root.size))),"16:9 display filled without bars")
	check(scene.score.menu.playing,"the first title frame starts the menu theme")
	check(scene.hdr_auto,"HDR defaults to automatic")
	check(scene.game.open_stage,"open stage on first launch")
	scene.action("stage_size")
	check(root.hdr_output_requested==DisplayServer.window_is_hdr_output_supported(),"match display capability")
	scene.action("hdr")
	check(not root.hdr_output_requested and not root.use_hdr_2d,"force SDR")
	await check_hdr(scene)
	check(scene.palette.name=="ULTRAVIOLET","default palette")
	scene.key_press(KEY_C)
	check(scene.palette.name=="EMBER","palette shortcut")
	check(Engine.max_fps==0 and scene.vsync,"VSync by default, without a separate cap")
	# A compositor can force FIFO even with VSync disabled in the game.
	scene.key_press(KEY_F5)
	await process_frame
	var initial_vsync:=DisplayServer.window_get_vsync_mode()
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
	check(not scene.hdr_auto and not root.hdr_output_requested,"restore SDR preference")
	check(not scene.game.open_stage,"restore fixed layout")
	scene.action("stage_size")
	scene.action("hdr")
	check(scene.hdr_auto and root.hdr_output_requested==DisplayServer.window_is_hdr_output_supported(),"restore automatic HDR")
	check(scene.palette.name=="EMBER","restore palette on launch")
	scene.key_press(KEY_C)
	check(scene.palette.name=="TIDAL","third palette")
	scene.action("colour")
	check(scene.palette.name=="ULTRAVIOLET","palette button wraps to default")
	check(scene.vsync and scene.rig.simple and Engine.max_fps==200,"restored settings")
	check(scene.game.dash_to_cursor,"restored cursor dash preference")
	check(not scene.game.god_mode,"god mode resets on launch")
	scene.key_press(KEY_F5)
	await process_frame
	check(not scene.vsync and DisplayServer.window_get_vsync_mode()==initial_vsync and Engine.max_fps==200,"VSync off, cap retained")
	for i in 3: scene.key_press(KEY_F4)
	check(Engine.max_fps==0,"cap wraps to uncapped")
	scene.muted=true
	scene.action("start")
	scene.pointer=Vector2(740,210)+scene.OFFSET
	scene.game.aim=Vector2(250,120)
	var start:=scene.game.pos
	var capped:=start+start.direction_to(Vector2(740,210)+scene.view_corner)*150.
	scene.key_press(KEY_SPACE)
	for i in 26: scene._physics_process(scene.Sim.DT)
	check(scene.game.pos.distance_to(capped)<.01,"Space aims at the cursor after auto-aim but stays capped")
	collect_last_orb(scene)
	scene.key_press(KEY_1)
	check(scene.game.state=="complete" and scene.game.capacity==1,"XP splash at one round")
	for i in scene.Sim.SET_CLEAR_TICKS: scene._physics_process(scene.Sim.DT)
	check(scene.game.state=="play" and scene.game.build.is_empty(),"first clear goes straight to the next set")
	check(scene.game.wave==1 and scene.game.capacity==1,"second set keeps one round")
	collect_last_orb(scene)
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	click.position=scene.to_global(Vector2(200,225))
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
	for i in 4*scene.Sim.BAR: scene._physics_process(scene.Sim.DT)
	await process_frame
	await RenderingServer.frame_post_draw
	click.pressed=false
	scene._input(click)
	click.pressed=true
	click.button_index=MOUSE_BUTTON_WHEEL_DOWN
	scene._input(click)
	click.button_index=MOUSE_BUTTON_LEFT
	var repeat_key:=InputEventKey.new()
	repeat_key.keycode=KEY_1
	repeat_key.pressed=true
	repeat_key.echo=true
	scene._input(repeat_key)
	check(scene.game.track_complete() and scene.game.level==1,"track complete waits for a press")
	scene._input(click)
	scene.key_press(KEY_1)
	check(scene.game.state=="draft" and scene.game.relic,"click opens the relic choice")
	await process_frame
	await RenderingServer.frame_post_draw
	scene._input(click)
	scene.key_press(KEY_1)
	check(scene.game.state=="draft" and scene.game.relic and scene.game.build.size()==1,"boss clicks cannot select a relic")
	for i in scene.Sim.PICK_DELAY: scene._physics_process(scene.Sim.DT)
	scene.key_press(KEY_1)
	check(scene.game.state=="module" and scene.game.build.size()==2,"keep relic before choosing module")
	var chip:=scene.game.offers.find_custom(func(key): return key in scene.game.catalog.modules)
	click.position=scene.to_global(Vector2(186+234*chip,225))
	await process_frame
	await RenderingServer.frame_post_draw
	scene._input(click)
	scene.key_press(KEY_2)
	check(scene.game.state=="module","relic input cannot carry into module choice")
	for i in scene.Sim.PICK_DELAY: scene._physics_process(scene.Sim.DT)
	await process_frame
	await RenderingServer.frame_post_draw
	for key in [KEY_4,KEY_5,KEY_6]: scene.key_press(key)
	check(scene.game.state=="module","unlisted module keys ignored")
	var selected:=scene.game.offers[chip]
	scene._input(click)
	check(scene.game.level==2 and scene.game.state=="play" and scene.game.modules==[selected],"card installs module")
	scene.key_press(KEY_3)
	check(scene.game.capacity==2 and scene.game.next_slot()==0,"third chamber stays locked in Trance")
	scene.key_press(KEY_2)
	check(scene.game.next_slot()==1,"number key selects a loaded chamber")
	await click_practice(scene,"chamber_0")
	check(scene.game.next_slot()==0 and scene.game.trails.is_empty(),"HUD selection does not fire")
	scene.key_press(KEY_1)
	scene.key_press(KEY_Q)
	click.button_index=MOUSE_BUTTON_WHEEL_UP
	scene._input(click)
	check(scene.game.modules==[selected],"combat keys and wheel cannot swap modules")
	scene.pointer=scene.game.pos+Vector2(85,0)+scene.OFFSET-scene.view_corner
	var shortcut:=InputEventKey.new()
	shortcut.keycode=KEY_E
	shortcut.pressed=true
	scene._input(shortcut)
	shortcut.shift_pressed=true
	scene._input(shortcut)
	check(scene.game.trails.is_empty() and scene.game.weapon=="pulse","E and Shift + E never bypass a weapon draft")
	scene.consume()
	scene.queue_redraw()
	await RenderingServer.frame_post_draw
	var earned:=scene.game.score
	scene.action("pause")
	scene.consume()
	check(earned>0 and scene.record==earned,"pausing banks the score earned so far")
	scene.action("god_mode")
	scene.action("pause")
	check(scene.game.test_run and scene.game.god_mode,"pause toggle marks test run")
	scene.key_press(KEY_F8)
	scene.game.score=earned+20000
	scene.game.state="win"
	scene.consume()
	check(scene.record==earned,"test run leaves personal best alone")
	scene.action("again")
	check(scene.game.modules.is_empty(),"retries begin with Pulse")
	scene.game.level=scene.Sim.ORCHESTRA
	scene.game.wave=scene.game.set_count()
	scene.game.start_room()
	scene.game.hit(scene.game.boss,scene.game.boss_health(),true)
	for i in 130: scene._physics_process(scene.Sim.DT)
	check(scene.game.state=="complete" and scene.record==earned,"final splash precedes victory")
	var best:=earned+1000
	scene.game.score=best
	scene.key_press(KEY_ENTER)
	check(scene.game.state=="win" and scene.record==best,"Enter dismisses the final splash without restarting")
	scene.action("home")
	await process_frame
	await click_practice(scene,"playtests")
	await check_loop_picker(scene)
	await click_practice(scene,"odd")
	check(scene.game.mode.odd_time and scene.game.test_run and not scene.game.mode.loop_beats,"Odd Time opens from Playtests")
	scene.key_press(KEY_ESCAPE)
	await click_practice(scene,"playtests")
	await click_practice(scene,"lab")
	var lab:=scene.get_node("WeaponLab")
	await RenderingServer.frame_post_draw
	check(scene.game.state=="lab" and lab.zones.has("play"),"open Weapon Lab from Playtests")
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=lab.get_global_transform()*lab.zones.stage2.get_center()
	lab._input(click)
	check(lab.stage==2 and lab.trial.total==24,"select late wave with the mouse")
	click.position=lab.get_global_transform()*lab.zones.stage3.get_center()
	lab._input(click)
	check(lab.trial.boss!=null and lab.trial.mode.practice,"select the moving boss trial")
	lab.action("play")
	await RenderingServer.frame_post_draw
	lab.action("exit")
	await process_frame
	check(scene.game.state=="playtests" and not scene.has_node("WeaponLab"),"lab returns to Playtests")
	scene.key_press(KEY_ESCAPE)
	check(scene.game.state=="home","leave Playtests")
	await check_weapon_picker(scene)
	await click_practice(scene,"rush_menu")
	check(scene.game.state=="rush_menu","boss rush opens from title")
	await check_practice_picker(scene)
	for key in [KEY_Q,KEY_A,KEY_D,KEY_S]: scene.key_press(key)
	check(scene.practice_modules==["fork","rattle","buckshot"],"three practice modules maximum")
	scene.key_press(KEY_A)
	scene.key_press(KEY_S)
	scene.action("rounds")
	scene.key_press(KEY_2)
	check(scene.game.mode.practice and scene.game.level==2 and scene.game.capacity==1 and scene.game.modules==["fork","buckshot","vinyl"],"one-round practice uses the whole stack")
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
	check(scene.game.track_complete(),"practice also waits at track complete")
	scene.key_press(KEY_R)
	check(scene.game.state=="win" and scene.record==best,"practice leaves personal best unchanged")
	scene.action("rush_menu")
	await click_practice(scene,"rush")
	check(scene.game.mode.rush and not scene.game.mode.practice and scene.game.modules==["fork","buckshot","vinyl"],"Full Rush button equips selected modules")
	scene.game.aim=scene.game.pos+Vector2.RIGHT*150
	scene.game.fire()
	check(scene.game.trails.size()==1 and scene.game.trails[0].orbit.points.size()==6,"Full Rush first shot stacks all three modules")
	scene.key_press(KEY_3)
	scene.game.recoil=0.
	scene.game.fire()
	check(scene.game.trails[1].slot==2 and scene.game.trails[1].orbit.points.size()==6,"changing pitch keeps all six discs")
	await click_practice(scene,"chamber_0")
	check(scene.game.next_slot()==1 and not scene.game.held,"spent chambers ignore clicks")
	scene.action("rush_menu")
	scene.key_press(KEY_ENTER)
	check(scene.game.boss!=null and scene.game.mode.rush and not scene.game.mode.practice and scene.game.level==1 and scene.game.modules==["fork","buckshot","vinyl"] and scene.game.capacity==3,"Enter starts Full Rush with the same selections")
	scene.action("home")
	scene.action("start")
	check(not scene.game.test_run and not scene.game.mode.rush and not scene.game.boss,"campaign restores record eligibility")
	var skip:=InputEventKey.new()
	skip.keycode=KEY_F9
	skip.pressed=true
	scene._input(skip)
	check(scene.game.test_run and scene.game.wave==1 and scene.game.capacity==1,"F9 skips to next set without adding ammo")
	skip.echo=true
	scene._input(skip)
	check(scene.game.state=="play" and scene.game.wave==1,"holding F9 cannot skip twice")
	scene.key_press(KEY_F9)
	check(scene.game.state=="draft" and not scene.game.relic,"F9 preserves draft")
	scene.action("start")
	scene.game.level=scene.Sim.ORCHESTRA
	scene.game.wave=scene.game.set_count()
	scene.game.start_room()
	scene.game.score=best+90000
	scene.key_press(KEY_F9)
	check(scene.game.state=="win" and scene.record==best,"F9 cannot replace personal best")
	check_lanes(scene)
	await check_maestro(scene)
	await check_cards(scene)
	await check_damage(scene)
	scene.free()
	# Allow the dummy mixer to release the looping streams before shutdown.
	await create_timer(.2).timeout
	print("Video settings failures: ",failures)
	quit(failures)
