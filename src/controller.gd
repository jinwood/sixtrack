extends Node2D
const Sim = preload("res://src/simulation.gd")
const OFFSET := Vector2(20,50)
const FPS_OPTIONS := [0,60,90,120,144,165,200,240,360]
var game := Sim.new()
var images: Dictionary = {}
var music: Dictionary = {}
var voices: Array[AudioStreamPlayer] = []
var voice_index := 0
var fx: Array[Dictionary]=[]
var marks: Array[Vector2]=[]
var view_rng:=RandomNumberGenerator.new()
var progress:=ConfigFile.new()
var record:=0
var completed:=false
var muted:=false
var show_fps:=false
var cap:=0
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
	get_tree().auto_accept_quit=false
	Input.use_accumulated_input=false
	Input.emulate_mouse_from_touch=false
	for file in ResourceLoader.list_directory("res://art"):
		if file.ends_with(".png"):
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
		game.wave=2
		game.build.assign(["heavy","stride","double"])
		game.start_room()
		for i in 23: game.spawn_random()
		game.pos=Vector2(400,210)
		game.old=game.pos
		for i in 6:
			game.trails.append(Sim.Trail.new(Vector2(170+i*88,65+i%2*294),Vector2(.65-i*.22,1 if i%2==0 else -1),i,i*2,i%3,i%2==0))
		game.cue_time=0
		game.frame=1200
		show_fps=benchmark
		bench_ready=Time.get_ticks_usec()+1000000
		if screen_dir!="": capture_screens()
	else:
		progress.load("user://sixtrack.cfg")
		record=progress.get_value("game","best",0)
		completed=progress.get_value("game","lesson",false)
		muted=progress.get_value("audio","muted",false)
		game.offset_ms=progress.get_value("audio","offset",0)
		cap=progress.get_value("video","limit",0)
		show_fps=progress.get_value("video","counter",false)
	Engine.max_fps=cap
	previous_state=game.state

func save() -> void:
	if benchmark or screen_dir!="": return
	progress.set_value("game","best",record)
	progress.set_value("game","lesson",completed)
	progress.set_value("audio","muted",muted)
	progress.set_value("audio","offset",game.offset_ms)
	progress.set_value("video","counter",show_fps)
	progress.set_value("video","limit",cap)
	progress.save("user://sixtrack.cfg")

func play_voice(key: String) -> void:
	if muted: return
	if not music.has(key) and key.begins_with("beat"):
		var bits:=key.split("_")
		key=bits[0]+"_0_"+bits[2]
	if not music.has(key): return
	var a:=voices[voice_index]
	voice_index=(voice_index+1)%voices.size()
	a.stream=music[key]
	a.play()

func consume() -> void:
	for event in game.events:
		if event.has("audio"):
			play_voice(event.audio)
			continue
		if event.kind=="mark":
			marks.append(event.pos)
			if marks.size()>85: marks.pop_front()
			continue
		if event.kind=="spark":
			for j in int(event.data):
				var v:=Vector2.from_angle(view_rng.randf()*TAU)*view_rng.randf_range(40,190)
				fx.append({"kind":"chip","pos":event.pos,"color":event.color,"velocity":v,"start":now,"ttl":view_rng.randf_range(.14,.43)})
			continue
		event.start=now
		event.ttl=.55 if event.kind=="text" else (.16 if event.kind=="ghost" else .28)
		fx.append(event)
	game.events.clear()
	if game.learned and not completed:
		completed=true
		save()
	if previous_state!=game.state:
		if game.state in ["lost","win"]:
			record=maxi(record,game.score)
			save()
		if game.state!="play": game.held=false
		previous_state=game.state
		buttons.clear()

func reset_effects() -> void:
	fx.clear()
	marks.clear()
	finger=-1

func action(key: String) -> void:
	var g:=game
	match key:
		"start","guided","classic","again":
			reset_effects()
			var opening:="standard" if completed else "guided"
			if key in ["guided","classic"]: opening=key
			if key=="again" and g.classic: opening="classic"
			g.start(opening,randi())
			g.aim=pointer-OFFSET
		"guide": g.state="guide"
		"home": g.state="home"
		"pause":
			if g.state=="play": g.state="paused"
			elif g.state=="paused": g.state="play"
		"skip":
			reset_effects()
			g.skip()
		"mute":
			muted=not muted
			if muted:
				for a in voices: a.stop()
			save()
		"screen":
			var win:=get_window()
			win.mode=Window.MODE_WINDOWED if win.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		"fps":
			show_fps=not show_fps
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
				reset_effects()
				g.choose(int(key.right(1)))
			elif key.begins_with("ammo"):
				g.select(int(key.right(1)))
	consume()
	queue_redraw()

func key_press(k: Key) -> void:
	var g:=game
	match k:
		KEY_M: action("mute")
		KEY_G, KEY_F11: action("screen")
		KEY_F3: action("fps")
		KEY_F4: action("limit")
		KEY_BRACKETLEFT: action("earlier")
		KEY_BRACKETRIGHT: action("later")
		KEY_P,KEY_ESCAPE:
			if g.state in ["play","paused"]: action("pause")
			elif g.state in ["guide","win","lost"]: action("home")
		KEY_ENTER,KEY_KP_ENTER:
			match g.state:
				"home": action("start")
				"guide": action("guided")
				"win","lost": action("again")
				"paused": action("pause")
		KEY_1,KEY_2,KEY_3:
			if g.state=="draft": action("pick%d"%(k-KEY_1))
			elif g.state=="play": g.select(k-KEY_1)
		KEY_Q: g.select((g.selected+1)%g.available())
		KEY_SPACE: g.dash()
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
						game.dash()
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
	if g.state not in ["play","burst"]: return
	if benchmark:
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
	consume()

func _process(dt: float) -> void:
	if exiting: return
	if game.state!="paused":
		now+=dt
		alpha=Engine.get_physics_interpolation_fraction()
		for i in range(fx.size()-1,-1,-1):
			if now-fx[i].start>fx[i].ttl: fx.remove_at(i)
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

func capture_screens() -> void:
	for screen in ["play","home","draft","guided","paused","guide"]:
		if screen=="draft": game.draft()
		elif screen=="guided": game.start("guided",7)
		else: game.state=screen
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(screen_dir+"/"+screen+".png")
	shutdown()

func shutdown() -> void:
	if exiting: return
	exiting=true
	for a in voices:
		a.stop()
		a.stream=null
	music.clear()
	await get_tree().create_timer(.16).timeout
	get_tree().quit()
