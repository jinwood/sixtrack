extends "res://phosphor/phosphor.gd"
const OFFSET := SCREEN_CENTER-Sim.CENTER
const FPS_OPTIONS := [0,60,90,120,144,165,200,240,360]
# Per-sample playback levels in dB. Warnings need to cut through a volley,
# while repeatable actions and pickups sit behind the player's shots.
const CUE_DB := {
	"warn":8., "hurt":-2., "empty":6., "accent":2., "xp":-6.,
	"switch0":8., "switch1":8., "switch2":8., "chamber":-16.,
	"end0":-6., "end1":-7.
}
var game := Sim.new()
var images: Dictionary = {}
var music: Dictionary = {}
var timbre:=preload("res://src/timbre.gd").new()
var score:=preload("res://src/score.gd").new()
var voices: Array[AudioStreamPlayer] = []
var voice_index := 0
var wake: Array[Vector2]=[]
var loaded_at:=PackedFloat64Array([-1.,-1.,-1.,-1.,-1.,-1.])
var view_corner:=Vector2.ZERO
var panning:=false
var pointer_aim:=true
var camera_kick:=Vector2.ZERO
var last_shake:=Vector2.ZERO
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
var practice_weapon:="pulse"
var practice_modules: Array[String]=[]
var practice_rounds:=Sim.MAX_ROUNDS
const PRACTICE_KEYS:=[KEY_Q,KEY_W,KEY_E,KEY_A,KEY_S,KEY_D]
const LOOP_TEST_SEED:=120 # Same opening formation on every retry and comparison.

func _ready() -> void:
	fit_screen()
	pointer=get_local_mouse_position()
	add_child(score)
	add_child(timbre)
	timbre.position=OFFSET
	setup_phosphor()
	get_tree().auto_accept_quit=false
	Input.use_accumulated_input=false
	Input.emulate_mouse_from_touch=false
	images.logo=preload("res://art/logo.png")
	images.halo=preload("res://art/halo.png")
	for file in ResourceLoader.list_directory("res://art"):
		if file.begins_with("mod_") and file.ends_with(".png"):
			images[file.get_basename()]=load("res://art/"+file)
	for file in ResourceLoader.list_directory("res://audio"):
		if file.ends_with(".wav"):
			music[file.get_basename()]=load("res://audio/"+file)
	score.prepare_synth(music)
	timbre.prepare_xp(music.xp)
	music.xp=timbre.xp_sounds.xp[0]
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
		hdr_auto=benchmark # PNG captures use SDR.
		use_palette(0)
		cap=0
		game.open_stage=false # Diagnostic scenes use fixed coordinates.
		game.start("classic",45)
		game.wave=1
		game.build.assign(["heavy","stride","double"])
		if benchmark: game.modules.assign(["fork","buckshot","rattle"])
		game.start_room()
		for i in 23: game.spawn_random()
		game.pos=Vector2(400,210)
		game.old=game.pos
		for i in 6:
			game.trails.append(Sim.Trail.new(Vector2(170+i*88,65+i%2*294),Vector2(.65-i*.22,1 if i%2==0 else -1),i,i*2,game.modules,i%2==0))
		game.frame=1200
		game.land_arrivals()
		show_fps=benchmark
		bench_ready=Time.get_ticks_usec()+1000000
		if screen_dir!="": capture_screens()
	else:
		progress.load("user://sixtrack.cfg")
		hdr_auto=progress.get_value("video","hdr_auto",true)
		restore_palette(progress.get_value("video","palette","ULTRAVIOLET"))
		record=progress.get_value("game","best",0)
		game.open_stage=progress.get_value("game","open_stage",true)
		muted=progress.get_value("audio","muted",false)
		game.offset_ms=progress.get_value("audio","offset",0)
		game.dash_to_cursor=progress.get_value("controls","dash_to_cursor",false)
		cap=progress.get_value("video","limit",0)
		vsync=progress.get_value("video","vsync",false)
		rig.simple=progress.get_value("video","reduced",false)
		show_fps=progress.get_value("video","counter",false)
	sync_output()
	apply_frame_settings()
	previous_state=game.state
	# Release templates cannot launch a different scene by path.
	for arg in args:
		if arg.begins_with("--weapon-csv="):
			action("lab")
			return
	# Start the theme when the title first appears, after shader compilation.
	await RenderingServer.frame_post_draw
	if game.state=="home" and not exiting: score.follow(game,muted)

func apply_frame_settings() -> void:
	Engine.max_fps=cap
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)

func save() -> void:
	if benchmark or screen_dir!="": return
	progress.set_value("game","best",record)
	progress.set_value("game","open_stage",game.open_stage)
	progress.set_value("audio","muted",muted)
	progress.set_value("audio","offset",game.offset_ms)
	progress.set_value("controls","dash_to_cursor",game.dash_to_cursor)
	progress.set_value("video","palette",palette.name)
	progress.set_value("video","hdr_auto",hdr_auto)
	progress.set_value("video","counter",show_fps)
	progress.set_value("video","reduced",rig.simple)
	progress.set_value("video","limit",cap)
	progress.set_value("video","vsync",vsync)
	progress.save("user://sixtrack.cfg")

func play_voice(key: String) -> void:
	if muted: return
	if key.begins_with("boss_"):
		score.boss_cue(key,game)
		return
	var xp_index:=0
	if key in timbre.xp_sounds and game.xp>1 and not game.boss:
		# The first pickup starts at the root. A sweep uses the total after collection.
		var progress:=float(game.xp-1)/(game.xp_goal()-1)
		xp_index=roundi(progress*(timbre.xp_sounds.xp.size()-1))
	if key in timbre.CUES:
		timbre.cue(key,now,xp_index)
		return
	if not music.has(key) and key.begins_with("beat"):
		var bits:=key.split("_")
		key=bits[0]+"_0_"+bits[2]
	if not music.has(key): return
	var a:=voices[voice_index]
	voice_index=(voice_index+1)%voices.size()
	# Pool slots can play either a menu beat or a combat sound on their next use.
	a.volume_db=CUE_DB.get(key,-3.)
	a.pitch_scale=1.
	if key=="warn" and game.boss:
		# The original rising warning starts on E. Keep its contour and level.
		a.pitch_scale=score.BossMusic.tuning(game)
	if key.begins_with("beat") or key=="kick":
		if game.state not in ["play","soundcheck"] or game.waiting_for_boss_music():
			a.volume_db=-7.
		a.volume_db+=score.track_db(game.level)
		if game.level==Sim.DUBSTEP and key!="kick":
			# Keep all four scoring kicks, but leave the backbeat to the half-time snare.
			var step:=int(key.get_slice("_",2))
			if step in [4,12]:
				key="kick"
				a.volume_db-=6.
			elif step%4!=0:
				a.volume_db-=12.
	var layered:=game.level==Sim.SYNTH and key in score.synth_hits
	# Web sample playback cannot mix the synchronized note and hat.
	a.playback_type=AudioServer.PLAYBACK_TYPE_STREAM if layered else AudioServer.PLAYBACK_TYPE_DEFAULT
	if layered:
		a.stream=score.synth_hits[key]
	elif key=="xp": a.stream=timbre.xp_sounds.xp[xp_index]
	else: a.stream=music[key]
	a.play()

func consume() -> void:
	var arrivals:=0
	var accents:=0
	var deaths:=0
	var largest: Sim.Actor
	for event in game.events:
		if not event.has("voice"): continue
		if event.arrival: arrivals+=1
		else: accents+=1
	for event in game.events:
		if event.has("voice"):
			if not muted: timbre.enemy(event,game,arrivals if event.arrival else accents)
			continue
		if event.has("audio"):
			play_voice(event.audio)
			continue
		if event.kind=="mark":
			var actor: Sim.Actor=event.data.actor
			deaths+=1
			if not largest or actor.radius>largest.radius: largest=actor
			destroy(event.pos,actor,event.data.impulse)
			continue
		if event.kind=="blast":
			blast_effect(event.pos,event.data)
			continue
		if event.kind=="sound_module":
			if not muted: timbre.install(event.data)
			continue
		if event.kind=="rattle":
			if not muted: timbre.rattle(music,event.data)
			visual("flare",event.pos,event.color,.085,12)
			continue
		if event.kind=="muzzle":
			if not muted: timbre.shot(music,game.build,event.data)
			discharge(event.pos,event.color,event.data)
			continue
		if event.kind=="spark":
			var many:=int(event.data)
			rig.shower(now,event.pos,event.color,many*2,Vector2.ZERO,530 if many>50 else 280)
			if many>=8: rig.light(now,event.pos,event.color,1.35 if many<50 else 2.7,46 if many<50 else 126)
			continue
		if event.kind=="recover":
			loaded_at[event.data.slot]=now
			if not rig.simple: visual("recall",event.pos,event.color,.27,event.data)
			rig.light(now,event.pos,event.color,1.6,32)
			rig.shower(now,event.pos,event.color,28,-game.dash_dir,280)
			visual("flare",event.pos,event.color,.22,27)
			continue
		if event.kind=="launch":
			var tint: Color=palette.ship if event.color==Sim.ACID else event.color
			rig.shower(now,event.pos,tint,31,-event.data,245)
			rig.light(now,event.pos,tint,1.4,42)
			if not rig.simple: visual("jet",event.pos,tint,.32,event.data)
			continue
		if event.kind in ["beam","chain"]:
			rig.light(now,event.data,event.color,.9,32)
			rig.shower(now,event.data,event.color,9,event.data.direction_to(event.pos),200)
		if event.kind=="pulse":
			for j in 14: rig.shower(now,Vector2(25+58*j,event.pos.y),Sim.PINK,9)
		if event.kind=="ghost" and rig.simple: continue
		event.start=now
		event.ttl=.16 if event.kind=="ghost" else .28
		fx.append(event)
	if largest and not muted:
		timbre.shatter(music["kill"],largest,deaths,game.streak,now)
	game.events.clear()
	if previous_state!=game.state:
		if game.state in ["draft","module","home","rush_menu","playtests","paused","soundcheck"]:
			timbre.stop()
		if game.state in ["lost","win"] and not game.test_run:
			record=maxi(record,game.score)
			save()
		if game.state!="play":
			panning=false
			game.held=false
			finger=-1
		previous_state=game.state
		buttons.clear()

func visual(kind: String, at: Vector2, color: Color, life: float, data: Variant=null) -> void:
	fx.append({"kind":kind,"pos":at,"color":color,"ttl":life,"start":now,"data":data})

func discharge(at: Vector2, col: Color, payload: Dictionary) -> void:
	var dir: Vector2=payload.axis
	if payload.blade!="":
		var edge: Vector2=payload.tips[payload.tips.size()/2]
		rig.light(now,edge,col,1.15,38.)
		rig.shower(now,edge,col,12,dir if payload.blade=="lance" else dir.orthogonal(),235)
		return
	var tip:=at if payload.echo else at+dir*minf(30.,at.distance_to(payload.tips[0]))
	var scale_factor:=1.4 if payload.kind==2 else 1.
	if payload.perfect: scale_factor*=1.22
	if not payload.echo:
		camera_kick=-dir*scale_factor*2.4
	rig.light(now,tip,col,1.6*scale_factor,41)
	rig.shower(now,tip,col,16,dir,400)
	visual("flare",tip,col,.17,32*scale_factor)
	if payload.disc: return
	for end in payload.tips:
		var axis:=at.direction_to(end)
		rig.light(now,end,col,.98,27)
		rig.shower(now,end,col,maxi(5,22/payload.tips.size()),-axis if payload.kind!=1 else axis,310)
		visual("flare",end,col,.2,24)

func blast_effect(at: Vector2, radius: float) -> void:
	visual("ring",at,Sim.GOLD,.28,radius)
	if not rig.simple:
		visual("fracture",at,GOLD,RIPPLE_LIFE,{"power":radius/55.,"pieces":[]})

func destroy(at: Vector2, actor: Sim.Actor, impulse: Vector2) -> void:
	var tint:=shell_tint(actor.kind)
	var boss:=actor.kind=="boss"
	rig.light(now,at,tint,1.65,62.)
	visual("flare",at,tint,.12,actor.radius*2.1)
	if rig.simple:
		rig.shower(now,at,tint,34,impulse,380.)
		visual("ring",at,tint,.24,actor.radius*2.1)
		return
	var t:=game.song_seconds
	var angle:=Shell.heading(actor,at,game.pos,t)
	var pieces:=Shell.break_apart(actor,t,angle,impulse,view_rng,game.level)
	rig.scatter(now,at,tint,pieces,impulse)
	var life:=1. if boss else RIPPLE_LIFE
	visual("fracture",at,tint,life,{"power":actor.radius/12.,"pieces":pieces})

func reset_effects() -> void:
	timbre.stop()
	wake.clear()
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
	view_corner=Vector2.ZERO
	timbre.position=OFFSET
	buttons.clear()

func action(key: String) -> void:
	var g:=game
	var room:=g.encounter
	match key:
		"lab":
			if g.state not in ["playtests","home"]: return # CSV export starts at home.
			g.state="lab"
			var lab:=preload("res://weapon_lab.tscn").instantiate()
			lab.closed.connect(func():
				lab.queue_free()
				action("playtests"))
			add_child(lab)
		"home","rush_menu","playtests":
			g.state=key
			for a in voices: a.stop()
		"rush","retry","boss1","boss2","boss3","boss4","boss5","boss6":
			reset_effects()
			score.stop()
			for a in voices: a.stop()
			if key=="retry": g.retry_boss()
			else: g.start_rush(0 if key=="rush" else int(key.right(1)),practice_modules,practice_rounds,randi(),practice_weapon)
		"pass_module":
			if g.state!="module" or g.pick_delay>0: return
			reset_effects()
			g.pass_module()
		"continue":
			if not g.track_complete(): return
			g.resolve_completion()
		"rounds": practice_rounds=practice_rounds%Sim.MAX_ROUNDS+1
		"stage_size":
			if g.state!="home": return
			g.open_stage=not g.open_stage
			save()
		"start","classic","odd","loop2","loop4","again":
			if key=="again" and g.rush:
				action("rush" if g.state=="win" and not g.practice else "retry")
				return
			reset_effects()
			var mode:="standard" if key=="start" else key
			if key=="again":
				mode="classic" if g.classic else "standard"
				if g.odd_time: mode="odd"
				if g.loop_test_beats: mode="loop%d"%g.loop_test_beats
			if mode in Sim.LOOP_TESTS:
				for a in voices: a.stop()
				g.start(mode,LOOP_TEST_SEED)
			else:
				g.start(mode,randi())
		"guide": g.state="guide"
		"finale":
			if g.state=="soundcheck" and g.level==Sim.ORCHESTRA:
				g.finale_index=(g.finale_index+1)%Sim.FINALES.size()
				for voice in voices: voice.stop()
		"soundcheck": preview_track(Sim.SYNTH)
		"pause":
			if g.state=="play": g.state="paused"
			elif g.state=="paused": g.state="play"
		"mute":
			muted=not muted
			if muted:
				timbre.stop()
				for a in voices: a.stop()
			save()
		"screen":
			var win:=get_window()
			win.mode=Window.MODE_WINDOWED if win.mode==Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN
		"colour":
			use_palette((palette_index+1)%PALETTES.size())
			palette_until=now+1.5
			save()
		"hdr":
			hdr_auto=not hdr_auto
			sync_output()
			save()
		"effects":
			rig.simple=not rig.simple
			save()
		"skip":
			if g.state!="play": return
			reset_effects()
			score.stop()
			g.skip_stage()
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
			if key.begins_with("weapon_") and g.state=="rush_menu":
				var id:=key.trim_prefix("weapon_")
				if id in Sim.Pulse.WEAPONS and id!=practice_weapon:
					practice_weapon=id
					g.sound("switch%d"%Sim.Pulse.WEAPONS.find(id))
			elif key.begins_with("chamber_"):
				g.select_chamber(int(key.right(1)))
			elif key.begins_with("socket_") and g.state=="rush_menu":
				var id:=key.trim_prefix("socket_")
				if id in practice_modules: practice_modules.erase(id)
				elif id in g.catalog.modules and practice_modules.size()<Sim.Pulse.LIMIT:
					practice_modules.append(id)
			elif key.begins_with("pick"):
				var index:=int(key.right(1))
				if g.pick_delay>0 or index>=g.choice_count(): return
				reset_effects()
				g.choose(index)
				timbre.prepare(g.build)
			elif key.begins_with("track"):
				preview_track(int(key.right(1)))
			elif key.begins_with("mix"):
				g.arrangement=int(key.right(1))
	if g.state=="play" and g.encounter!=room:
		reset_view()
	consume()
	score.follow(g,muted)
	queue_redraw()

# The camera is presentation only. Shake never changes the cursor's target.
func world_origin() -> Vector2:
	return OFFSET-view_corner+(Vector2.ZERO if rig.simple else last_shake)

func cursor_target() -> Vector2:
	return pointer-OFFSET+view_corner

func reset_view() -> void:
	panning=false
	pointer_aim=true
	view_corner=(game.world_size-Sim.SIZE)*.5
	timbre.position=OFFSET-view_corner
	game.aim=cursor_target()

func update_view(dt: float, drag:=Vector2.ZERO) -> void:
	if game.world_size==Sim.SIZE: return
	var pilot:=game.old.lerp(game.pos,alpha)
	var limit:=game.world_size-Sim.SIZE
	if panning:
		view_corner-=drag
	else:
		var lead:=Vector2.ZERO if rig.simple else game.travel_direction()*Vector2(74,48)
		var target:=(pilot+lead-Sim.CENTER).clamp(Vector2.ZERO,limit)
		view_corner=view_corner.lerp(target,1.-exp(-9.*dt))
	# Keep the ship and room to dodge on screen, even during a drag or dash.
	var reach:=Sim.CENTER-Vector2(100,86)
	view_corner=view_corner.clamp(pilot-Sim.CENTER-reach,pilot-Sim.CENTER+reach).clamp(Vector2.ZERO,limit)
	timbre.position=OFFSET-view_corner
	if pointer_aim: game.aim=cursor_target()

func dash_target() -> Vector2:
	return cursor_target() if game.dash_to_cursor else game.aim

func key_press(k: Key) -> void:
	var g:=game
	if g.track_complete():
		action("continue")
		return
	if g.state=="rush_menu" and k in PRACTICE_KEYS:
		action("socket_"+g.catalog.modules.keys()[PRACTICE_KEYS.find(k)])
		return
	match k:
		KEY_TAB:
			if g.state=="soundcheck": action("finale")
			elif g.state=="rush_menu":
				var weapons:=Sim.Pulse.WEAPONS
				action("weapon_"+weapons[(weapons.find(practice_weapon)+1)%weapons.size()])
		KEY_C: action("colour")
		KEY_M: action("mute")
		KEY_G, KEY_F11: action("screen")
		KEY_F3: action("fps")
		KEY_F4: action("limit")
		KEY_F5: action("vsync")
		KEY_F6: action("effects")
		KEY_F7: action("cursor_dash")
		KEY_F8: action("god_mode")
		KEY_F9: action("skip")
		KEY_BRACKETLEFT: action("earlier")
		KEY_BRACKETRIGHT: action("later")
		KEY_P,KEY_ESCAPE:
			if g.state in ["play","paused"]: action("pause")
			elif g.state in ["guide","win","lost","soundcheck","rush_menu","playtests"]: action("home")
		KEY_R:
			if g.rush and g.state in ["play","paused","lost","win"]: action("retry")
			elif g.loop_test_beats and g.state in ["play","paused","lost","win"]: action("again")
		KEY_LEFT,KEY_RIGHT:
			if g.state=="soundcheck":
				preview_track(1+posmod(g.level-1+(1 if k==KEY_RIGHT else -1),Sim.GENRES.size()))
		KEY_ENTER,KEY_KP_ENTER:
			match g.state:
				"home": action("start")
				"playtests": action("loop4")
				"rush_menu": action("rush")
				"guide": action("start")
				"win","lost": action("again")
				"paused": action("pause")
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6:
			if g.state=="soundcheck": preview_track(k-KEY_1+1)
			elif g.state=="rush_menu": action("boss%d"%(k-KEY_1+1))
			elif g.state in ["draft","module"]: action("pick%d"%(k-KEY_1))
			elif g.state=="play": g.select_chamber(k-KEY_1)
			elif g.state=="playtests" or (g.loop_test_beats and g.state in ["paused","lost","win"]):
				if k in [KEY_2,KEY_4]: action("loop%d"%(k-KEY_1+1))
		KEY_0: action("pass_module")
		KEY_SPACE: g.dash(dash_target())
		KEY_F:
			var best:=INF
			for m in g.mobs:
				var d:=g.pos.distance_squared_to(m.pos)
				if d<best and m.hp>0:
					g.aim=m.pos
					best=d
			if best<INF:
				pointer_aim=false
				g.fire()

func hovered() -> String:
	for b in buttons:
		if b.rect.has_point(pointer): return b.key
	return ""

func _input(e: InputEvent) -> void:
	if benchmark or screen_dir!="" or game.state=="lab": return
	# Clicks and F fire immediately, potentially before the next physics tick.
	if game.state=="play": game.focused=Input.is_key_pressed(KEY_SHIFT)
	if e is InputEventKey and e.pressed and not e.echo and not e.ctrl_pressed and not e.alt_pressed:
		key_press(e.keycode)
	elif e is InputEventMouse:
		var previous:=pointer
		pointer=to_local(e.position)
		if game.state=="play":
			pointer_aim=true
			if panning and e is InputEventMouseMotion: update_view(0.,pointer-previous)
			game.aim=cursor_target()
		if e is InputEventMouseButton:
			if e.button_index==MOUSE_BUTTON_MIDDLE and game.state=="play":
				panning=e.pressed and game.state=="play" and game.world_size!=Sim.SIZE and Rect2(OFFSET,Sim.SIZE).has_point(pointer)
				return
			if not e.pressed:
				if e.button_index==MOUSE_BUTTON_LEFT: game.held=false
				return
			var button:=hovered()
			if e.button_index==MOUSE_BUTTON_LEFT and button!="":
				# A double-click is one selection, not equip followed by unequip.
				if e.double_click and button.begins_with("socket_"): return
				action(button)
				return
			if game.track_complete() and e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT,MOUSE_BUTTON_MIDDLE]:
				action("continue")
				return
			if game.state!="play": return
			match e.button_index:
				MOUSE_BUTTON_LEFT:
					game.held=true
					game.fire()
				MOUSE_BUTTON_RIGHT: game.dash()
	elif e is InputEventScreenTouch:
		pointer=to_local(e.position)
		if e.pressed and hovered()!="":
			action(hovered())
		elif e.pressed and game.track_complete():
			action("continue")
		elif game.state=="play":
			if e.pressed:
				pointer_aim=true
				touch_at=pointer
				finger=e.index
				hold_time=now
				game.aim=cursor_target()
			elif finger==e.index:
				if not game.held:
					if touch_at.distance_to(pointer)<18: game.fire()
					else:
						game.aim=game.pos+(pointer-touch_at)*5
						game.dash(dash_target())
				finger=-1
				game.held=false
	elif e is InputEventScreenDrag and finger==e.index:
		pointer=to_local(e.position)
		game.aim=cursor_target()

func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST:
		shutdown()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and not benchmark and screen_dir=="" and game and game.state=="play":
		finger=-1
		action("pause")

func track_motion() -> void:
	if game.dash_left>0 or rig.simple:
		wake.clear()
	elif game.frame%2==0:
		wake.push_front(game.old)
		if wake.size()>16: wake.pop_back()

func _physics_process(_delta: float) -> void:
	if screen_dir!="" or exiting: return
	var g:=game
	if g.state=="soundcheck" or g.in_intermission():
		g.tick()
		score.follow(g,muted)
		if g.state=="play":
			reset_effects()
			reset_view()
		consume()
		if g.state=="play" and not get_window().has_focus(): action("pause")
		return
	if g.state!="play": return
	if benchmark:
		g.xp=0 # Keep the stress scene running through the measurement.
		g.invulnerable=5
		g.moving=Vector2.from_angle(g.seconds*2)
		g.aim=Vector2(650,250)
		while g.mobs.size()+g.incoming.size()<29: g.spawn_random()
	else:
		g.focused=Input.is_key_pressed(KEY_SHIFT)
		g.moving=Vector2(int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))).normalized()
		if finger!=-1 and not g.held and "auto" in g.build and now-hold_time>.18 and touch_at.distance_to(pointer)<18:
			g.held=true
			g.fire()
	g.tick()
	track_motion()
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
	if game.state=="play": update_view(dt)
	rig.visible=game.state in ["play","burst","soundcheck"]
	portrait.visible=game.state=="intro"
	if portrait.visible: rig.tune_rotor(game,0. if rig.simple else game.song_seconds,true)
	cylinder.visible=game.state=="home"
	if cylinder.visible: cylinder.update_face(now,dt,pointer,rig.simple)
	rig.sparks.visible=game.state in ["play","burst"]
	if rig.visible:
		rig.illuminate(game,now,alpha,world_origin())
	sync_output()
	update_glow(game.state in ["play","burst"],get_window().get_output_max_linear_value())
	update_phosphor()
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
	game.trails.append(Sim.Trail.new(Vector2(99,317),Vector2(1,-.38),0,2,[],true))
	game.trails.append(Sim.Trail.new(Vector2(362,86),Vector2(.32,1),1,5))
	game.trails.append(Sim.Trail.new(Vector2(701,303),Vector2(-.62,-1),2,10))
	game.trails.append(Sim.Trail.new(Vector2(117,92),Vector2(1,.44),3,11))
	game.aim=Vector2(575,200)
	game.modules.clear()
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
	game.aim=Vector2(530,231)
	game.level=Sim.TRANCE
	game.modules.assign(["vinyl","fork","rail"])
	game.select_chamber(0)
	game.recoil=0.
	game.dash_left=0.
	for pair in [[389,273],[534,300],[588,163],[507,119],[356,131]]:
		game.spawn(Vector2(pair[0],pair[1]),"bug")
	game.fire()
	consume()
	for i in 60:
		game.tick()
		consume()
		now+=Sim.DT
	await capture_moment("vinyl")
	reset_effects()
	game.start("standard",7)
	game.build.assign(["heavy","stride"])
	game.wave=game.set_count()
	game.start_room()
	for i in 410:
		game.tick()
		game.events.clear()
	await capture_moment("boss")
	game.boss.hp=game.boss_health()/2-1
	for i in 61:
		game.tick()
		game.events.clear()
	await capture_moment("rage")
	game.hit(game.boss,game.boss.hp,true)
	game.tick()
	consume()
	for i in 28: game.tick()
	now+=28.*Sim.DT
	await capture_moment("collapse")
	while game.state=="burst": game.tick()
	consume()
	for i in Sim.QUARTER: game.tick()
	await capture_moment("complete")
	action("continue")
	for i in Sim.PICK_DELAY: game.tick()
	await capture_moment("relic")
	action("pick0")
	for i in Sim.PICK_DELAY: game.tick()
	await capture_moment("module_1")
	action("pick1")
	await capture_moment("next_level")
	for i in Sim.QUARTER: game.tick()
	await capture_moment("chamber")
	for level in range(Sim.SYNTH,Sim.ORCHESTRA+1):
		reset_effects()
		game.level=level
		game.modules.assign(["fork","rail","vinyl"].slice(0,level/2))
		game.wave=game.set_count()
		game.start_room()
		game.invulnerable=5.
		for i in 328:
			game.tick()
			game.events.clear()
		for j in 4:
			game.spawn(Vector2(121+j*182,240+j%2*42),["bug","tank","gun","dart"][j])
		game.aim=Vector2(641,134)
		await capture_moment("track_%d"%level)
		if level in [Sim.DARK_BREAKBEAT,Sim.DUBSTEP]:
			game.hit(game.boss,game.boss_health(),true)
			game.tick()
			while game.state=="burst": game.tick()
			action("continue")
			for i in Sim.PICK_DELAY: game.tick()
			consume()
			action("pick0")
			for i in Sim.PICK_DELAY: game.tick()
			await capture_moment("module_%d"%level)
			action("pick2")
	game.hit(game.boss,game.boss_health(),true)
	for i in Sim.HZ+Sim.QUARTER: game.tick()
	consume()
	await capture_moment("complete_final")
	reset_effects()
	game.start("standard",9)
	for i in Sim.ARRIVAL_TICKS: game.tick()
	await capture_moment("opening")
	await capture_set_clear("xp_complete")
	reset_effects()
	consume()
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
	game.xp=game.xp_goal()-12
	for i in 40:
		game.moving=Vector2.RIGHT if i<30 else Vector2.UP
		game.tick()
		track_motion()
		consume()
	await capture_moment("corner")
	await capture_set_clear("xp_complete_intro")
	await capture_moment("intro")
	reset_effects()
	game.start("classic",7)
	game.trails[0].flash=.125
	for screen in ["play","home","paused","guide"]:
		if screen=="paused":
			game.start("classic",7)
			game.build.assign(["heavy","stride","double","auto","drop","armor","cut","gravity","nova","arc","reach","magnet"])
			game.modules.assign(["fork","vinyl","rail"])
			game.state="paused"
		else: game.state=screen
		await capture_moment(screen)
	for screen in ["lost","win"]:
		game.state=screen
		await capture_moment(screen)
	preview_track(Sim.DARK_BREAKBEAT)
	for i in 90: game.tick()
	await capture_moment("soundcheck")
	game.start("classic",7)
	for cards in [["bore","stable","lead"],["reach","reset","pickup"],["sustain","tap","slow"],["heavy","battery","auto"],["stride","cut","armor"],["drop","arc","nova"],["cross","gravity","double"],["spread","arc","gravity"]]:
		game.wave=game.set_count() if game.catalog.mods[cards[0]].relic else 0
		game.start_room()
		game.state="draft"
		game.offers.assign(cards)
		game.relic=game.catalog.mods[cards[0]].relic
		pointer=Vector2(430,260)
		now+=.18
		await capture_moment("draft_"+cards[0])
	game.start("classic",7)
	game.build.assign(["heavy","spread","double","battery","stable","bore","lead"])
	game.modules.assign(["fork","buckshot","rattle"])
	game.trails.clear()
	game.aim=game.pos+Vector2.RIGHT*260
	for i in 6:
		var origin:=Vector2(120+103*i,90+240*(i%2))
		var trail:=Sim.Trail.new(origin,origin.direction_to(game.pos),i,i*2,game.modules)
		game.trails.append(trail)
		game.projectile_at(origin.lerp(game.pos,.65),Vector2.DOWN*100.)
	game.strike(game.trails[2],true)
	consume()
	await capture_moment("stacked")
	rig.simple=true
	await capture_moment("stacked_reduced")
	rig.simple=false
	reset_effects()
	action("rush_menu")
	await capture_moment("rush_menu")
	for track in range(Sim.TRANCE,Sim.ORCHESTRA+1):
		game.start_rush(track,[],6,7)
		game.invulnerable=12.
		game.boss.hp=game.boss_health()/4
		for tick in [0,3*Sim.BAR,205,270,560,1010][track-1]:
			game.tick()
			game.events.clear()
		await capture_moment("rush_%d"%track)
	game.start("standard",7)
	game.level=Sim.DUB_TECHNO
	game.start_room()
	game.spawn_in=99.
	game.spawn(Vector2(572,98),"tank")
	game.spawn(Vector2(725,173),"bug")
	for i in 40: game.tick()
	await capture_moment("amplifier")
	game.level=Sim.DARK_BREAKBEAT
	game.start_room()
	game.spawn(Vector2(155,132),"flanker")
	game.spawn(Vector2(732,210),"tank")
	for i in 145: game.tick()
	await capture_moment("specialists")
	rig.simple=true
	await capture_moment("specialists_reduced")
	# A single round, its playable crossing and the exposed tank core.
	reset_effects()
	game.start("standard",7)
	game.incoming.clear()
	game.aim=game.pos+Vector2.RIGHT*230.
	game.fire()
	game.spawn(game.pos+Vector2.RIGHT*160.,"tank")
	for i in 68:
		game.moving=Vector2.UP if i<36 else Vector2.DOWN
		game.tick()
		track_motion()
		consume()
		now+=Sim.DT
		if i==6: await capture_moment("kick_reduced")
		if i==49: await capture_moment("pluck_ready_reduced")
	rig.simple=false
	await capture_moment("pluck")
	shutdown()

func shutdown() -> void:
	if exiting: return
	exiting=true
	timbre.stop()
	score.stop()
	for a in voices:
		a.stop()
		a.stream=null
	music.clear()
	await get_tree().create_timer(.16).timeout
	get_tree().quit()
