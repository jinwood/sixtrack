extends Node2D
const Sim = preload("res://src/simulation.gd")
const OFFSET := Vector2(20,50)
const FPS_OPTIONS := [0,60,90,120,144,165,200,240,360]
var game := Sim.new()
var images: Dictionary = {}
var music: Dictionary = {}
var score:=preload("res://src/score.gd").new()
var voices: Array[AudioStreamPlayer] = []
var voice_index := 0
var fx: Array[Dictionary]=[]
var cylinder:=preload("res://src/turntable.gd").new()
var rig:=preload("res://src/lighting.gd").new()
var loaded_at:=PackedFloat64Array([-1.,-1.,-1.,-1.,-1.,-1.])
var camera_kick:=Vector2.ZERO
var last_shake:=Vector2.ZERO
var view_rng:=RandomNumberGenerator.new()
var progress:=ConfigFile.new()
var record:=0
var muted:=false
var show_fps:=false
var cap:=0
var vsync:=false
var buttons: Array[Dictionary]=[]
var pointer:=Vector2.ZERO
var previous_state:=""
var alpha:=0.0
var now:=0.0
var benchmark:=false
var bench_frames:=0
var bench_start:=0
var bench_ready:=0
var bench_times:=PackedInt64Array()
var last_draw:=0
var screen_dir:=""
var touch_at:=Vector2.ZERO
var finger:=-1
var hold_time:=0.0
var exiting:=false

func _ready() -> void:
	scale=Vector2(2,2)
	pointer=get_local_mouse_position()
	add_child(score)
	add_child(rig)
	add_child(cylinder)
	get_tree().auto_accept_quit=false
	Input.use_accumulated_input=false
	Input.emulate_mouse_from_touch=false
	images.skiff=preload("res://art/skiff.svg")
	images.shell=preload("res://art/shell.svg")
	for file in ResourceLoader.list_directory("res://art"):
		if file.ends_with(".png") and file not in ["plate.png","disc.png","boss0.png","boss1.png","machined.png","vapour.png","scorch.png"]:
			images[file.get_basename()]=load("res://art/"+file)
	for file in ResourceLoader.list_directory("res://audio"):
		if file.ends_with(".wav"):
			music[file.get_basename()]=load("res://audio/"+file)
	for i in 32:
		var a:=AudioStreamPlayer.new()
		a.volume_db=-3
		add_child(a)
		voices.append(a)
	var args:=OS.get_cmdline_user_args()
	benchmark="--benchmark" in args
	for arg in args:
		if arg.begins_with("--capture="): screen_dir=arg.trim_prefix("--capture=")
	if benchmark or screen_dir!="":
		cap=0
		game.start("classic",45)
		game.wave=1
		game.build.assign(["heavy","stride","double"])
		game.start_room()
		for i in 23: game.spawn_random()
		game.pos=Vector2(400,210)
		game.old=game.pos
		for i in 6:
			game.trails.append(Sim.Trail.new(Vector2(170+i*88,65+i%2*294),Vector2(.65-i*.22,1 if i%2==0 else -1),i,i*2,i%3,i%2==0))
		game.frame=1200
		show_fps=benchmark
		bench_ready=Time.get_ticks_usec()+1000000
		if screen_dir!="": capture_screens()
	else:
		progress.load("user://sixtrack.cfg")
		record=progress.get_value("game","best",0)
		muted=progress.get_value("audio","muted",false)
		game.offset_ms=progress.get_value("audio","offset",0)
		game.dash_to_cursor=progress.get_value("controls","dash_to_cursor",false)
		cap=progress.get_value("video","limit",0)
		vsync=progress.get_value("video","vsync",false)
		rig.simple=progress.get_value("video","reduced",false)
		show_fps=progress.get_value("video","counter",false)
	apply_frame_settings()
	previous_state=game.state

func apply_frame_settings() -> void:
	Engine.max_fps=cap
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)

func save() -> void:
	if benchmark or screen_dir!="": return
	progress.set_value("game","best",record)
	progress.set_value("audio","muted",muted)
	progress.set_value("audio","offset",game.offset_ms)
	progress.set_value("controls","dash_to_cursor",game.dash_to_cursor)
	progress.set_value("video","counter",show_fps)
	progress.set_value("video","reduced",rig.simple)
	progress.set_value("video","limit",cap)
	progress.set_value("video","vsync",vsync)
	progress.save("user://sixtrack.cfg")

func play_voice(key: String) -> void:
	if muted: return
	if not music.has(key) and key.begins_with("beat"):
		var bits:=key.split("_")
		key=bits[0]+"_0_"+bits[2]
	if not music.has(key): return
	var a:=voices[voice_index]
	voice_index=(voice_index+1)%voices.size()
	a.volume_db=-3.
	if game.level==Sim.DUBSTEP and key.begins_with("beat"):
		# Keep all four scoring kicks, but leave the backbeat to the half-time snare.
		var step:=int(key.get_slice("_",2))
		if step in [4,12]:
			key="kick"
			a.volume_db-=6.
		elif step%4!=0:
			a.volume_db-=12.
	a.stream=music[key]
	a.play()

func consume() -> void:
	for event in game.events:
		if event.has("audio"):
			play_voice(event.audio)
			continue
		if event.kind=="mark":
			destroy(event.pos,event.data)
			continue
		if event.kind=="muzzle":
			discharge(event.pos,event.color,event.data)
			continue
		if event.kind=="spark":
			var many:=int(event.data)
			rig.shower(now,event.pos,event.color,many*2,Vector2.ZERO,530 if many>50 else 280)
			if many>=8: rig.light(now,event.pos,event.color,1.35 if many<50 else 2.7,46 if many<50 else 126)
			continue
		if event.kind=="recover":
			loaded_at[event.data.slot]=now
			if not rig.simple: visual("recall",event.pos,event.color,.205,event.data)
			rig.light(now,event.pos,event.color,1.6,32)
			rig.shower(now,event.pos,event.color,28,-game.dash_dir,280)
			visual("flare",event.pos,event.color,.22,27)
			continue
		if event.kind=="launch":
			rig.shower(now,event.pos,Sim.ACID,31,-event.data,245)
			rig.light(now,event.pos,Sim.ACID,1.4,42)
			visual("jet",event.pos,Sim.ACID,.34,event.data)
			continue
		if event.kind=="beam":
			rig.light(now,event.data,event.color,.9,32)
			rig.shower(now,event.data,event.color,9,event.data.direction_to(event.pos),200)
		if event.kind=="pulse":
			for j in 14: rig.shower(now,Vector2(25+58*j,event.pos.y),Sim.PINK,9)
		event.start=now
		event.ttl=.16 if event.kind=="ghost" else .28
		fx.append(event)
	game.events.clear()
	if previous_state!=game.state:
		if game.state in ["lost","win"] and not game.test_run:
			record=maxi(record,game.score)
			save()
		if game.state!="play":
			game.held=false
			finger=-1
		previous_state=game.state
		buttons.clear()

func visual(kind: String, at: Vector2, color: Color, life: float, data: Variant=null) -> void:
	fx.append({"kind":kind,"pos":at,"color":color,"ttl":life,"start":now,"data":data})

func discharge(at: Vector2, col: Color, payload: Dictionary) -> void:
	var dir:=at.direction_to(payload.tips[0])
	var tip:=at if payload.echo else at+dir*25
	var scale_factor:=1.4 if payload.kind==2 else 1.
	if payload.perfect: scale_factor*=1.22
	if not payload.echo:
		camera_kick=-dir*scale_factor*2.4
		visual("brass",at+dir*13,Sim.GOLD,.72,dir.orthogonal()*view_rng.randf_range(48,105)-dir*36.)
	rig.light(now,tip,col,1.6*scale_factor,41)
	rig.shower(now,tip,col,16,dir,400)
	visual("flare",tip,col,.17,32*scale_factor)
	for end in payload.tips:
		var axis:=at.direction_to(end)
		rig.light(now,end,col,.98,27)
		rig.shower(now,end,col,22,-axis if payload.kind!=1 else axis,310)
		visual("flare",end,col,.2,24)
		visual("smoke",end,col,1.05,view_rng.randf_range(-1.,1.))

func destroy(at: Vector2, radius: float) -> void:
	var size:=clampf(radius,11.,35.)
	var twist:=view_rng.randf()*TAU
	rig.marks.append({"pos":at,"radius":size,"angle":twist,"start":now})
	if rig.marks.size()>65: rig.marks.pop_front()
	rig.light(now,at,Color("ff7147"),1.9,43.)
	rig.shower(now,at,Color("ff872b"),21,Vector2.ZERO,460)
	visual("flare",at,Color("ff7550"),.19,size*2.8)
	visual("smoke",at,Sim.PINK,1.3,view_rng.randf_range(-1.,1.))
	rig.shock=Vector3(at.x,at.y,now)
	if not rig.simple:
		for i in 7:
			var v:=Vector2.from_angle(twist+i*.89)*view_rng.randf_range(43.,162.)
			visual("chunk",at,Sim.PINK,view_rng.randf_range(.42,.95),v)

func reset_effects() -> void:
	loaded_at.fill(-1.)
	rig.reset()
	camera_kick=Vector2.ZERO
	fx.clear()
	finger=-1

func preview_track(track: int) -> void:
	reset_effects()
	for a in voices: a.stop()
	score.stop()
	game.soundcheck(track)
	buttons.clear()

func action(key: String) -> void:
	var g:=game
	match key:
		"start","classic","again":
			reset_effects()
			var opening:="classic" if key=="classic" or (key=="again" and g.classic) else "standard"
			g.start(opening,randi())
			g.aim=pointer-OFFSET
		"guide": g.state="guide"
		"soundcheck": preview_track(Sim.SYNTH)
		"home":
			if g.state=="soundcheck":
				for a in voices: a.stop()
			g.state="home"
		"pause":
			if g.state=="play": g.state="paused"
			elif g.state=="paused": g.state="play"
		"mute":
			muted=not muted
			if muted:
				for a in voices: a.stop()
			save()
		"screen":
			var win:=get_window()
			win.mode=Window.MODE_WINDOWED if win.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		"effects":
			rig.simple=not rig.simple
			save()
		"god_mode": g.toggle_god_mode()
		"cursor_dash":
			g.dash_to_cursor=not g.dash_to_cursor
			save()
		"fps":
			show_fps=not show_fps
			save()
		"vsync":
			vsync=not vsync
			apply_frame_settings()
			save()
		"limit":
			cap=FPS_OPTIONS[(FPS_OPTIONS.find(cap)+1)%FPS_OPTIONS.size()]
			Engine.max_fps=cap
			save()
		"earlier","later":
			g.offset_ms=clampi(g.offset_ms+(5 if key=="later" else -5),-100,100)
			save()
		_:
			if key.begins_with("pick"):
				if g.state!="draft" or g.pick_delay>0: return
				buttons.clear()
				reset_effects()
				g.choose(int(key.right(1)))
			elif key.begins_with("track"):
				preview_track(int(key.right(1)))
			elif key.begins_with("mix"):
				g.arrangement=int(key.right(1))
			elif key.begins_with("ammo"):
				g.select(int(key.right(1)))
	consume()
	score.follow(g,muted)
	queue_redraw()

func key_press(k: Key) -> void:
	var g:=game
	match k:
		KEY_M: action("mute")
		KEY_G, KEY_F11: action("screen")
		KEY_F3: action("fps")
		KEY_F4: action("limit")
		KEY_F5: action("vsync")
		KEY_F6: action("effects")
		KEY_F7: action("cursor_dash")
		KEY_F8: action("god_mode")
		KEY_BRACKETLEFT: action("earlier")
		KEY_BRACKETRIGHT: action("later")
		KEY_P,KEY_ESCAPE:
			if g.state in ["play","paused"]: action("pause")
			elif g.state in ["guide","win","lost","soundcheck"]: action("home")
		KEY_LEFT,KEY_RIGHT:
			if g.state=="soundcheck":
				preview_track(1+posmod(g.level-1+(1 if k==KEY_RIGHT else -1),Sim.GENRES.size()))
		KEY_ENTER,KEY_KP_ENTER:
			match g.state:
				"home": action("start")
				"guide": action("start")
				"win","lost": action("again")
				"paused": action("pause")
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6:
			if g.state=="soundcheck": preview_track(k-KEY_1+1)
			elif g.state=="draft": action("pick%d"%(k-KEY_1))
			elif g.state=="play": g.select(k-KEY_1)
		KEY_Q: g.select((g.selected+1)%g.available())
		KEY_SPACE: g.dash(pointer-OFFSET if g.dash_to_cursor else g.aim)
		KEY_F:
			var best:=INF
			for m in g.mobs:
				var d:=g.pos.distance_squared_to(m.pos)
				if d<best and m.hp>0:
					g.aim=m.pos
					best=d
			if best<INF: g.fire()

func hovered() -> String:
	for b in buttons:
		if b.rect.has_point(pointer): return b.key
	return ""

func _input(e: InputEvent) -> void:
	if benchmark or screen_dir!="": return
	if e is InputEventKey and e.pressed and not e.echo and not e.ctrl_pressed and not e.alt_pressed:
		key_press(e.keycode)
	elif e is InputEventMouse:
		pointer=e.position*.5
		if game.state=="play": game.aim=pointer-OFFSET
		if e is InputEventMouseButton:
			if not e.pressed:
				if e.button_index==MOUSE_BUTTON_LEFT: game.held=false
				return
			if e.button_index==MOUSE_BUTTON_LEFT and hovered()!="":
				action(hovered())
				return
			if game.state!="play": return
			match e.button_index:
				MOUSE_BUTTON_LEFT:
					game.held=true
					game.fire()
				MOUSE_BUTTON_RIGHT: game.dash()
				MOUSE_BUTTON_WHEEL_UP: game.select(posmod(game.selected-1,game.available()))
				MOUSE_BUTTON_WHEEL_DOWN: game.select((game.selected+1)%game.available())
	elif e is InputEventScreenTouch:
		pointer=e.position*.5
		if e.pressed and hovered()!="":
			action(hovered())
		elif game.state=="play":
			if e.pressed:
				touch_at=pointer
				finger=e.index
				hold_time=now
				game.aim=pointer-OFFSET
			elif finger==e.index:
				if not game.held:
					if touch_at.distance_to(pointer)<18: game.fire()
					else:
						game.aim=game.pos+(pointer-touch_at)*5
						game.dash(pointer-OFFSET if game.dash_to_cursor else game.aim)
				finger=-1
				game.held=false
	elif e is InputEventScreenDrag and finger==e.index:
		pointer=e.position*.5
		game.aim=pointer-OFFSET

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		shutdown()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and not benchmark and screen_dir=="" and game and game.state=="play":
		finger=-1
		action("pause")

func _physics_process(_delta: float) -> void:
	if screen_dir!="" or exiting: return
	var g:=game
	if g.state in ["soundcheck","complete"]:
		g.tick()
		score.follow(g,muted)
		consume()
		return
	if g.state in ["reward","intro","draft"]:
		g.tick()
		if g.state=="play":
			reset_effects()
			g.aim=pointer-OFFSET
			consume()
			if not get_window().has_focus(): action("pause")
		return
	if g.state not in ["play","burst"]: return
	if benchmark:
		g.xp=0 # Keep the stress scene running through the measurement.
		g.invulnerable=5
		g.moving=Vector2.from_angle(g.seconds*2)
		g.aim=Vector2(650,250)
		while g.mobs.size()<29: g.spawn_random()
	else:
		g.moving=Vector2(int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))).normalized()
		if finger!=-1 and not g.held and "auto" in g.build and now-hold_time>.18 and touch_at.distance_to(pointer)<18:
			g.held=true
			g.fire()
	g.tick()
	score.follow(g,muted)
	consume()

func _process(dt: float) -> void:
	if exiting: return
	if game.state!="paused":
		if screen_dir=="": now+=dt
		camera_kick*=exp(-26.*dt) if screen_dir=="" else 0.
		last_shake=Vector2(sin(now*181.),cos(now*136.))*.44*game.shake+camera_kick
		alpha=Engine.get_physics_interpolation_fraction() if screen_dir=="" else 1.
		for i in range(fx.size()-1,-1,-1):
			if now-fx[i].start>fx[i].ttl: fx.remove_at(i)
	rig.visible=game.state not in ["home","guide"]
	cylinder.visible=not rig.visible
	if cylinder.visible: cylinder.update_face(now,dt,pointer,rig.simple)
	rig.sparks.visible=game.state in ["play","burst"]
	if rig.visible:
		rig.illuminate(game,now,alpha,OFFSET+(Vector2.ZERO if rig.simple else last_shake))
	var wanted:=Input.MOUSE_MODE_HIDDEN if game.state=="play" and hovered()=="" else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode!=wanted: Input.mouse_mode=wanted
	queue_redraw()
	if benchmark:
		var us:=Time.get_ticks_usec()
		if us<bench_ready: return
		if bench_start==0:
			bench_start=us
		else:
			bench_frames+=1
			bench_times.append(us-last_draw)
		last_draw=us
		if us-bench_start>=5000000:
			bench_times.sort()
			print("BENCH %s %s %.1f FPS, median %.3f ms, p99 %.3f ms, %d trails, %d enemies" % [RenderingServer.get_video_adapter_name(),get_window().size,bench_frames*1e6/(us-bench_start),bench_times[bench_frames/2]/1000.0,bench_times[int(bench_frames*.99)]/1000.0,game.trails.size(),game.mobs.size()])
			shutdown()

func capture_moment(key: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(screen_dir+"/"+key+".png")

func capture_set_clear(splash: String="") -> void:
	game.xp=game.xp_goal()-1
	game.orbs.append(Sim.XPOrb.new(game.pos,game.frame))
	game.tick()
	consume()
	if splash!="":
		for i in Sim.QUARTER: game.tick()
		await capture_moment(splash)
	for i in game.reward_left: game.tick()
	consume()

func capture_screens() -> void:
	muted=true
	await capture_moment("reference")
	view_rng.seed=67
	rig.rand.seed=79
	game.mobs.clear()
	game.events.clear()
	for pair in [[110,115],[213,185],[275,320],[671,318],[690,100],[537,204],[585,330],[57,298],[245,82],[445,87],[303,183]]:
		game.spawn(Vector2(pair[0],pair[1]),"bug")
	game.spawn(Vector2(181,271),"gun")
	game.spawn(Vector2(634,187),"tank")
	game.spawn(Vector2(476,289),"dart")
	game.trails.clear()
	game.trails.append(Sim.Trail.new(Vector2(99,317),Vector2(1,-.38),0,2,0,true))
	game.trails.append(Sim.Trail.new(Vector2(362,86),Vector2(.32,1),1,5,1))
	game.trails.append(Sim.Trail.new(Vector2(701,303),Vector2(-.62,-1),2,10,2))
	game.trails.append(Sim.Trail.new(Vector2(117,92),Vector2(1,.44),3,11,0))
	game.aim=Vector2(575,200)
	game.selected=0
	game.frame=1198
	game.step=79
	game.strike(game.trails[0],true)
	game.fire()
	consume()
	for i in 8: game.tick()
	consume()
	now+=.092
	await capture_moment("impact")
	rig.simple=true
	await capture_moment("reduced")
	rig.simple=false
	for i in 16: game.tick()
	consume()
	now+=.118
	await capture_moment("after")
	game.xp=2
	game.orbs.append(Sim.XPOrb.new(Vector2(184,231),game.frame-5*Sim.HZ))
	game.orbs.append(Sim.XPOrb.new(Vector2(531,116),game.frame-2*Sim.HZ))
	await capture_moment("xp")
	game.xp=0
	game.dash()
	for i in 13:
		game.tick()
		consume()
		now+=Sim.DT
	await capture_moment("rush")
	reset_effects()
	game.trails.clear()
	game.mobs.clear()
	game.orbs.clear()
	game.pos=Vector2(255,231)
	game.old=game.pos
	game.aim=Vector2(700,231)
	game.selected=1
	game.recoil=0.
	game.dash_left=0.
	for pair in [[389,273],[534,300],[588,163],[507,119],[356,131]]:
		game.spawn(Vector2(pair[0],pair[1]),"bug")
	game.fire()
	consume()
	for i in 9:
		game.tick()
		consume()
		now+=Sim.DT
	await capture_moment("scatter")
	reset_effects()
	game.start("standard",7)
	game.build.assign(["heavy","stride"])
	game.capacity=3
	game.wave=game.set_count()
	game.start_room()
	for i in 410:
		game.tick()
		game.events.clear()
	await capture_moment("boss")
	game.boss.hp=18
	for i in 61:
		game.tick()
		game.events.clear()
	await capture_moment("rage")
	game.hit(game.boss,18,true)
	game.tick()
	consume()
	for i in 28: game.tick()
	now+=28.*Sim.DT
	await capture_moment("collapse")
	while game.state=="burst": game.tick()
	consume()
	for i in Sim.QUARTER: game.tick()
	await capture_moment("complete")
	for i in game.reward_left: game.tick()
	consume()
	for i in Sim.PICK_DELAY: game.tick()
	await capture_moment("relic")
	action("pick0")
	await capture_moment("next_level")
	for level in range(Sim.SYNTH,Sim.ORCHESTRA+1):
		reset_effects()
		game.level=level
		game.wave=game.set_count()
		game.capacity=Sim.MAX_ROUNDS
		game.start_room()
		game.invulnerable=5.
		for i in 328:
			game.tick()
			game.events.clear()
		for j in 4:
			game.spawn(Vector2(121+j*182,240+j%2*42),["bug","tank","gun","dart"][j])
		game.aim=Vector2(641,134)
		await capture_moment("track_%d"%level)
	game.hit(game.boss,game.boss_health(),true)
	for i in Sim.HZ+Sim.QUARTER: game.tick()
	consume()
	await capture_moment("complete_final")
	reset_effects()
	game.start("standard",9)
	await capture_moment("opening")
	await capture_set_clear("xp_complete")
	for i in Sim.QUARTER: game.tick()
	await capture_moment("reward")
	for i in Sim.REWARD_TICKS-Sim.QUARTER: game.tick()
	reset_effects()
	consume()
	await capture_moment("chamber")
	await capture_set_clear("xp_complete_upgrade")
	await capture_moment("locked")
	for i in Sim.PICK_DELAY: game.tick()
	await capture_moment("draft")
	reset_effects()
	game.level=Sim.ORCHESTRA
	game.wave=0
	game.capacity=Sim.MAX_ROUNDS
	game.build.assign(["auto","armor","arc","heavy","magnet","double","stride","cut","gravity","nova","drop"])
	game.max_hp=7
	game.hp=7
	game.start_room()
	await capture_set_clear()
	for i in Sim.PICK_DELAY: game.tick()
	await capture_moment("final_draft")
	action("pick0")
	game.toggle_god_mode()
	await capture_moment("god_mode")
	game.toggle_god_mode()
	await capture_moment("crescendo")
	await capture_set_clear("xp_complete_intro")
	await capture_moment("intro")
	reset_effects()
	game.start("classic",7)
	game.trails[0].flash=.125
	for screen in ["play","home","paused","guide"]:
		if screen=="paused":
			game.start("classic",7)
			game.build.assign(["heavy","stride","double","auto","drop","armor","cut","gravity","nova","arc","armor","magnet"])
			game.state="paused"
		else: game.state=screen
		await capture_moment(screen)
	preview_track(Sim.CHIP)
	for i in 90: game.tick()
	await capture_moment("soundcheck")
	game.start("classic",7)
	game.state="draft"
	for cards in [["stride","cut","armor"],["drop","arc","nova"],["cross","gravity","double"],["spread","arc","gravity"]]:
		game.offers.assign(cards)
		game.relic=game.catalog.mods[cards[0]].relic
		game.wave=game.set_count() if game.relic else 0
		pointer=Vector2(430,260)
		now+=.18
		await capture_moment("draft_"+cards[0])
	shutdown()

func shutdown() -> void:
	if exiting: return
	exiting=true
	score.stop()
	for a in voices:
		a.stop()
		a.stream=null
	music.clear()
	await get_tree().create_timer(.16).timeout
	get_tree().quit()
