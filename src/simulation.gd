extends RefCounted
const Encounter = preload("res://src/encounter.gd")
## Pure fixed-step combat. The renderer only reads snapshots and drains events.
const HZ := 120
const DT := 1.0 / HZ
const SIZE := Vector2(800,425)
const CENTER := SIZE * 0.5
const ROOMS := ["INTAKE","OVERRIDE","FEEDBACK","REDLINE"]
enum { SYNTH=1, TRANCE, CHIP, METAL, DUBSTEP, ORCHESTRA }
const Pulse=preload("res://src/pulse.gd")
const MODULE_STOPS := [SYNTH, CHIP, DUBSTEP]
const GENRES := ["SYNTH","TRANCE","8-BIT","METAL","DUBSTEP","ORCHESTRA"]
const HEADLINERS := ["THE CONDUCTOR","PRISM","BLUE NOTE","SHREDDER","AFTERSHOCK","THE MAESTRO"]
const ACCENTS := [Color("58efff"),Color("82adff"),Color("ffc467"),Color("ff532e"),Color("d287ff"),Color("ffdc8c")]
const VENTS := [Color("ffb347"),Color("7032dd"),Color("279a9e"),Color("ff133f"),Color("267aff"),Color("bd3168")]
const BOSS := 4
# After the tutorial, split the XP sets evenly around one upgrade draft.
# Quick Start skips ammo sets but still has both halves of each track.
const STANDARD_ROUTES := [[0,1,2,3,BOSS],[0,1,2,3,BOSS],[2,3,BOSS],[2,3,BOSS],[2,3,BOSS],[2,3,BOSS]]
const QUICK_ROUTES := [[1,3,BOSS],[1,3,BOSS],[2,3,BOSS],[2,3,BOSS],[2,3,BOSS],[2,3,BOSS]]
const MAX_ROUNDS := 6
const STATS := {"bug":[12,1,36],"dart":[9,1,83],"tank":[18,3,31],"gun":[14,2,35],
	"flanker":[13,2,110],"shield":[16,3,38],"amp":[14,2,46],"boss":[41,56,0]}
const DEBUT := {TRANCE:"flanker",CHIP:"shield",METAL:"amp"}
const SHIELD_DEPTH := 34.
const SHIELD_SPAN := 56.
const BOOST_RANGE := 155.
const PRISM_HIT_TIME := .2
const HURT_TIME := 1.14
const HEALTH := {"bug":[1,1,2,2,2,3],"dart":[1,1,1,1,2,2],"tank":[3,3,4,4,5,6],"gun":[2,2,2,3,3,4]}
const QUARTER := 60
const STEP := 15
const ARRIVAL_TICKS := QUARTER/2
const SPAWN_CLEARANCE := 168.
const SPAWN_MARGIN := Vector2(38,38)
const BEAT_WINDOW := 0.085
const RUN_SPEED := 210.
const ACCELERATION := 2640.
const DRAG := 1440.
const COUNTER_BRAKE := 3840.
const FOCUS_BRAKE := 4200.
const TURN_RATE := TAU*2.5
const MAX_SPEED := 540.
const EDGE := Vector2(17,17)
const BAR := 4*QUARTER
const GUN_PERIOD := 5*QUARTER
const WARNING_TICKS := 2*QUARTER
# Ticks within a bar, matching the accents in tools/score.py. Blue Note's
# second clang is a triplet, between the regular sixteenth-note steps.
const SHRED_TICK := 6*STEP
const VOLLEY_TICKS := [[0],[30,90,150,210],[0,100,180],[0,SHRED_TICK,120,180],[120,210],[0,90,120,2*QUARTER+SHRED_TICK]]
const REWARD_TICKS := 3*QUARTER
const SET_CLEAR_TICKS := 2*QUARTER
const PICK_DELAY := QUARTER
const BEAT_START := 7*BAR
# XP per set, in route order. Bosses use health instead.
const STANDARD_XP := [[10,22,28,32],[30,32,34,36],[100,101],[118,119],[138,139],[158,159]]
const QUICK_XP := [[6,20],[96,97],[116,117],[136,137],[156,157],[176,177]]
const ORB_LIFETIME := 3*BAR
const PICKUP_RADIUS := 36.
const DASH_SPEED := 1020.
const DASH_RANGE := 150.
const LONG_RANGE := 210.
const BASE_RADIUS := 6.
const WIDE_RADIUS := 9.
const HEAVY_RADIUS := 14.
const SIDE_ANGLE := .45
const MINT := Color("60ffb1")
# Sixteenths between arrivals at each pressure tier for 0–10s, 10–20s and beyond.
const SPACING := [[13,11,8],[10,8,6],[8,6,5],[6,5,3]]
const OPENING_SPACING := [[18,16,11],[14,13,10],[13,10,8],[16,14,11]]
const CROWD_LIMIT := [[4,5,6],[6,9,11],[8,11,15],[11,17,24]]
const ICE := Color("58efff")
const ACID := Color("dcff43")
const GOLD := Color("ffb347")
const PINK := Color("ff4766")
const VIOLET := Color("b296ff")

class XPOrb:
	var pos: Vector2
	var expires_at: int
	var lifetime: int
	func _init(at: Vector2, frame: int, duration:=ORB_LIFETIME) -> void:
		pos=at.clamp(Vector2(14,14),SIZE-Vector2(14,14))
		lifetime=duration
		expires_at=frame+lifetime

class Actor:
	var pos: Vector2
	var old: Vector2
	var vel := Vector2.ZERO
	var kind: String
	var radius: float
	var hp: int
	var speed: float
	var flash := 0.0
	var tag := -1
	var fire_at := 0
	var arrives_at := 0
	var facing:=Vector2.RIGHT
	var target:=Vector2.ZERO
	func _init(at: Vector2, what: String, stats: Array) -> void:
		pos = at
		old = at
		kind = what
		radius = stats[0]
		hp = stats[1]
		speed = stats[2]

class Trail:
	var origin: Vector2
	var ends: Array[Vector2] = []
	var impacts: Array[Vector2] = []
	var slot: int
	var beat: int
	var pattern: Pulse
	var axis: Vector2
	var active: Pulse.Strike
	var synced: bool
	var radius := BASE_RADIUS
	var flash := 0.0
	func _init(start: Vector2, direction: Vector2, index: int, pulse: int, modules: Array=[], boost:=false, focus:=false) -> void:
		origin=start
		slot=index
		beat=pulse
		pattern=Pulse.new(modules,focus)
		axis=direction.normalized()
		synced=boost
		for angle in pattern.angles:
			var v:=axis.rotated(angle)
			var length:=pattern.reach
			if absf(v.x) > 0.00001:
				length = minf(length,((795.0 if v.x>0 else 5.0)-start.x)/v.x)
			if absf(v.y) > 0.00001:
				length = minf(length,((420.0 if v.y>0 else 5.0)-start.y)/v.y)
			ends.append(start+v*length)
	func nearest(point: Vector2) -> Vector2:
		var best := origin
		for tip in ends:
			var a := Geometry2D.get_closest_point_to_segment(point,origin,tip)
			if point.distance_squared_to(a)<point.distance_squared_to(best):
				best = a
		return best

var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://src/catalog.json"))
var rng := RandomNumberGenerator.new()
var heal_rng := RandomNumberGenerator.new()
var events: Array[Dictionary] = []
var mobs: Array[Actor] = []
var incoming: Array[Actor] = []
var bullets: Array[Actor] = []
var trails: Array[Trail] = []
var orbs: Array[XPOrb] = []
var xp := 0
var last_pickup := -HZ
var build: Array[String] = []
var offers: Array[String] = []
var relic := false
var pick_delay := 0
var arrangement := 0
var louder_beats := 0
var quieter_beats := 0
var god_mode := false
var test_run := false
var state := "home"
var classic := false
var rush := false
var practice := false
var checkpoint: Dictionary={}
var level := 1
var wave := 0
var reward_left := 0
var score := 0
var kills := 0
var loops := 0
var reclaims := 0
var perfects := 0
var attempts := 0
var streak := 0
var chain := 0.0
var hp := 5
var max_hp := 5
var capacity := 1
var modules: Array[String]=[]
var frame := 0
var song_offset := 0
var song_frame: int:
	get: return song_offset+frame
var song_seconds: float:
	get: return float(song_frame)/HZ
var step := -1
var seconds: float:
	get: return float(frame)/HZ
var pos := CENTER
var old := CENTER
var aim := Vector2(612,212)
var moving := Vector2.ZERO
var velocity := Vector2.ZERO
var focused := false
var charged_until := 0.
var held := false
var recoil := 0.0
var dash_left := 0.0
var dash_dir := Vector2.ZERO
var cooldown := 0.0
var invulnerable := 0.0
var dash_id := 0
var dash_to_cursor := false
var shake := 0.0
var hurt := 0.0
var dry := 0.0
var boss: Actor
var encounter:=Encounter.new()
var shield: Actor
var amplifier: Actor
var warning := -1.0
var spawn_in := 0.0
var serial := 0
var last_perfect := -1
var finale := 0.0
var offset_ms := 0

func sound(key: String) -> void:
	events.append({"audio":key})

func effect(kind: String, at: Vector2, color: Color, value: Variant = null) -> void:
	events.append({"kind":kind,"pos":at,"color":color,"data":value})

func choice_count() -> int:
	if state in ["module","draft"]: return offers.size()
	return 0

func route() -> Array:
	return (QUICK_ROUTES if classic else STANDARD_ROUTES)[level-1]

func set_count() -> int:
	return route().size()-1

func room_index() -> int:
	return route()[wave]

func xp_goal() -> int:
	return (QUICK_XP if classic else STANDARD_XP)[level-1][wave]

func set_reward() -> String:
	var upgrade:=room_index()%2==1 if level==SYNTH else (wave+1)*2==set_count()
	if upgrade: return "draft"
	# Track three closes with the sixth round. Trance ends with the boss intro.
	if capacity<MAX_ROUNDS and (wave+1<set_count() or level==CHIP): return "reward"
	return "intro"

func genre() -> String:
	return GENRES[level-1]

func accent() -> Color:
	return ACCENTS[level-1]

func headliner() -> String:
	return HEADLINERS[level-1]

func boss_health() -> int:
	return STATS.boss[1]+12*(level-1)

func raging() -> bool:
	return boss!=null and boss.hp*2<boss_health()

func set_title(room: int) -> String:
	if room==BOSS: return headliner()
	match level:
		TRANCE: return ["DUSK","DESCENT","HYPNOSIS","BLACKOUT"][room]
		CHIP: return "NIGHT SHIFT" if room==2 else "SWING TIME"
		METAL: return "RIFF" if room==2 else "BREAKDOWN"
		DUBSTEP: return "BUILDUP" if room==2 else "THE DROP"
		ORCHESTRA: return "OVERTURE" if room==2 else "CRESCENDO"
	return ROOMS[room]

func room_name() -> String:
	return set_title(room_index())

func stage_label() -> String:
	return "TRACK %02d  /  "%level+("BOSS" if room_index()==BOSS else "SET %02d"%(wave+1))

func completion_title() -> String:
	return "TRACK COMPLETE" if boss else "SET COMPLETE"

func next_name() -> String:
	if state=="module": return "TRACK %02d  /  %s"%[level+1,GENRES[level]]
	if rush and not relic: return "RELIC CHOICE"
	if state=="draft" and relic and level in MODULE_STOPS: return "PULSE MODULE"
	if relic: return "TRACK %02d  /  %s"%[level+1,GENRES[level]]
	return set_title(route()[wave+1])

func timed() -> bool:
	return classic or level>1 or wave>0 or frame>=BEAT_START

func nearest_beat() -> int:
	return roundi((song_seconds-offset_ms*.001)*2)

func beat_time(beat: int) -> float:
	return beat*.5+offset_ms*.001

func on_beat(beat: int) -> bool:
	return timed() and absf(song_seconds-beat_time(beat))<=BEAT_WINDOW

func charged() -> bool:
	return song_seconds<charged_until

func run_speed() -> float:
	return 256. if "stride" in build else RUN_SPEED

func dash_range() -> float:
	return LONG_RANGE if "reach" in build else DASH_RANGE

func dash_cooldown() -> float:
	return .45 if "reset" in build else .75

func pickup_radius() -> float:
	return PICKUP_RADIUS*(1.5 if "pickup" in build else 1.)

func charge_beats() -> int:
	return 2 if "battery" in build else 1

func period() -> int:
	return 8 if "double" in build else 16

func toggle_god_mode() -> void:
	god_mode=not god_mode
	if god_mode and state in ["play","paused","draft","module","reward","intro","burst","complete"]:
		test_run=true

func reset_run(opening: String, seed_value: int) -> void:
	rush=opening in ["rush","practice"]
	practice=opening=="practice"
	test_run=god_mode or rush
	checkpoint.clear()
	rng.seed=seed_value
	heal_rng.seed=seed_value ^ 0x51A7
	classic=opening=="classic"
	score=0
	kills=0
	loops=0
	reclaims=0
	perfects=0
	attempts=0
	level=1
	wave=0
	capacity=MAX_ROUNDS if classic else 1
	modules.clear()
	max_hp=5
	hp=5
	build.clear()

func start(opening: String, seed_value: int) -> void:
	reset_run(opening,seed_value)
	start_room()

func start_rush(track: int, loadout: Array, rounds: int, seed_value: int) -> void:
	reset_run("practice" if track else "rush",seed_value)
	level=maxi(1,track)
	if practice:
		for key in loadout:
			if modules.size()==Pulse.LIMIT: break
			if key in catalog.modules and key not in modules: modules.append(key)
	capacity=rounds if practice else 3
	enter_boss()

func enter_boss() -> void:
	wave=set_count()
	hp=max_hp
	checkpoint={"score":score,"kills":kills,"loops":loops,"reclaims":reclaims,
		"attempts":attempts,"perfects":perfects,"seed":rng.state,"heal_seed":heal_rng.state}
	start_room()

func retry_boss() -> void:
	if not rush or state not in ["play","paused","lost","win"]: return
	for key in ["score","kills","loops","reclaims","attempts","perfects"]:
		set(key,checkpoint[key])
	rng.state=checkpoint.seed
	heal_rng.state=checkpoint.heal_seed
	enter_boss()

func start_room(continue_song:=false) -> void:
	encounter=Encounter.new()
	shield=null
	amplifier=null
	state="play"
	offers.clear()
	relic=false
	reward_left=0
	pick_delay=0
	arrangement=0
	louder_beats=0
	quieter_beats=0
	song_offset=song_frame if continue_song else 0
	frame=0
	step=song_frame/STEP if continue_song else -1
	serial=0
	streak=0
	chain=0
	last_perfect=-1
	spawn_in=1.
	shake=0
	hurt=0
	dry=0
	finale=0
	held=false
	recoil=0
	dash_left=0
	cooldown=0
	invulnerable=0
	moving=Vector2.ZERO
	velocity=Vector2.ZERO
	focused=false
	charged_until=0.
	warning=-1
	events.clear()
	trails.clear()
	orbs.clear()
	xp=0
	last_pickup=-HZ
	mobs.clear()
	incoming.clear()
	bullets.clear()
	boss=null
	pos=Vector2(397,268)
	if room_index()==BOSS:
		pos.y=340
		boss=spawn(Vector2(400,119),"boss")
		boss.hp=boss_health()
		enemy_sound(boss,true)
		spawn_in=2.9 if classic else 4.5
	elif level==1 and wave==0 and classic:
		trails.append(Trail.new(Vector2(117,307),Vector2(1,-.37),0,2,modules))
		trails.append(Trail.new(Vector2(295,77),Vector2(.97,1),1,10,modules))
		for i in 6: announce("bug")
	elif level==1 and wave==0:
		spawn_in=2.
		announce("bug")
	elif wave==0 and level in DEBUT:
		announce(DEBUT[level])
		spawn_in=2.
	else:
		if not classic: spawn_in=1.5
		for i in (5+wave if classic else 2+pressure()):
			spawn_random()
	old=pos
	if continue_song: update_mix(true)
	if "slow" in build and continue_song: sound("slow")

func pressure() -> int:
	return mini(3,room_index()+level-1)

func spawn(at: Vector2, kind: String) -> Actor:
	var m:=Actor.new(at,kind,STATS[kind])
	activate(m)
	return m

func activate(m: Actor) -> void:
	var kind:=m.kind
	if kind in HEALTH: m.hp=HEALTH[kind][level-1]
	if kind=="bug": m.speed+=pressure()*7
	if kind=="dart": m.speed+=pressure()*6
	if not classic and room_index()!=BOSS:
		if level==SYNTH: m.speed*=.8
		elif level==TRANCE: m.speed*=.9
	if kind=="gun": m.fire_at=gun_entry()
	if kind=="shield":
		shield=m
		m.facing=m.pos.direction_to(pos)
	if kind=="amp": amplifier=m
	mobs.append(m)

func gun_entry() -> int:
	# Allow at least three beats to react, then take the least crowded beat.
	var first:=ceili(float(song_frame)/QUARTER)*QUARTER+3*QUARTER
	var slots: Array[int]=[]
	slots.resize(GUN_PERIOD/QUARTER)
	for m in mobs:
		if m.kind=="gun" and m.hp>0:
			slots[posmod(m.fire_at-first,GUN_PERIOD)/QUARTER]+=1
	return first+slots.find(slots.min())*QUARTER

func enemy_sound(m: Actor, arrival:=false) -> void:
	events.append({"voice":m.kind,"pos":m.pos,"arrival":arrival})

func spawn_point() -> Vector2:
	# Avoid the ship and its projected course. Recheck at landing in case it turns.
	var ahead:=pos+velocity*ARRIVAL_TICKS*DT+dash_dir*dash_left
	var best:=Vector2.ZERO
	var space:=-INF
	for i in 32:
		var at:=Vector2(rng.randf_range(SPAWN_MARGIN.x,SIZE.x-SPAWN_MARGIN.x),
			rng.randf_range(SPAWN_MARGIN.y,SIZE.y-SPAWN_MARGIN.y))
		if at.distance_to(pos)<SPAWN_CLEARANCE or at.distance_to(ahead)<SPAWN_CLEARANCE: continue
		var gap:=INF
		for group in [mobs,incoming]:
			for other in group:
				gap=minf(gap,at.distance_to(other.pos)-other.radius)
		if gap>=48.: return at
		if gap>space:
			best=at
			space=gap
	if space>-INF: return best
	# Even if every sample was inside the exclusion circle, the far corner is safe.
	return Vector2(SPAWN_MARGIN.x if pos.x>CENTER.x else SIZE.x-SPAWN_MARGIN.x,
		SPAWN_MARGIN.y if pos.y>CENTER.y else SIZE.y-SPAWN_MARGIN.y)

func announce(kind: String) -> void:
	var m:=Actor.new(spawn_point(),kind,STATS[kind])
	m.arrives_at=frame+ARRIVAL_TICKS
	m.facing=m.pos.direction_to(pos)
	incoming.append(m)
	enemy_sound(m,true)

func land_arrivals() -> void:
	# A blocked marker keeps its spot and crowd slot. Let other due arrivals
	# land in announcement order without rerolling or replaying the chime.
	var i:=0
	while i<incoming.size() and incoming[i].arrives_at<=frame:
		var m:=incoming[i]
		if m.pos.distance_to(pos)<SPAWN_CLEARANCE:
			i+=1
			continue
		incoming.remove_at(i)
		activate(m)

func spawn_random() -> void:
	serial+=1
	var kind:="bug"
	var tier:=pressure()
	var advanced:=classic or tier>=2
	if tier>0 and serial%6==0 and (advanced or seconds>=22.): kind="gun"
	elif tier>0 and serial%5==0 and (advanced or seconds>=6.): kind="tank"
	elif serial%4==0 and (advanced or seconds>=(10. if tier==1 else 30.)): kind="dart"
	if not boss and level>=TRANCE and kind=="bug":
		# Substitute for a bug, leaving the crowd and XP budget intact.
		var slot:=serial%24
		var role: String={7:"flanker",13:"shield",19:"amp"}.get(slot,"")
		if role!="" and level>=DEBUT.find_key(role):
			var count:=0
			for other in mobs+incoming:
				if other.kind==role: count+=2
				elif other.kind in ["flanker","shield","amp"]: count+=1
			if count<2: kind=role
	announce(kind)

# Audition a complete mix without advancing combat or drawing from the run RNG.
func soundcheck(track: int) -> void:
	level=track
	wave=set_count()
	start_room()
	state="soundcheck"
	events.clear()
	boss.pos=CENTER
	boss.old=CENTER
	pos=CENTER
	old=pos
	aim=CENTER+Vector2.RIGHT
	for kind in ["bug","dart","tank","bug","dart","gun"]: spawn(CENTER,kind)
	arrangement=4

func update_mix(initial:=false) -> void:
	var alive:=incoming.size()
	for m in mobs:
		if m.hp>0: alive+=1
	var target:=int(alive>=1)+int(alive>=2)+int(alive>=4)+int(alive>=6)
	var minimum:=0
	if boss and boss.hp>0:
		minimum=4 if level!=SYNTH and raging() else 3
	if initial or step==0:
		arrangement=maxi(target,minimum)
		return
	# Vote on each kick, then change just one layer on the next downbeat.
	# A short clear should leave the groove intact until reinforcements arrive.
	if target>arrangement: louder_beats+=1
	if target<arrangement: quieter_beats+=1
	if step%16==0:
		if louder_beats>=3: arrangement+=1
		elif quieter_beats==4: arrangement-=1
		louder_beats=0
		quieter_beats=0
	# The boss entrance and rage cue don't have to wait for a new bar.
	arrangement=maxi(arrangement,minimum)

func music_step() -> void:
	if step%4==0 and state!="soundcheck": update_mix()
	synth_step(step,arrangement)

func synth_step(index: int, density: int) -> void:
	var subdivision:=index%16
	var phrase:=(index>>5)%4
	if density<=1:
		if subdivision%4==0: sound("kick")
		elif density==1 and subdivision%8==2: sound("beat0_%d_%d"%[phrase,subdivision])
		return
	# The three denser patterns share the same bar and harmonic progression.
	if subdivision in [1,9]: return
	if subdivision==5 and density<3: return
	if subdivision in [3,7,11] and density<4: return
	sound("beat%d_%d_%d"%[density-2,phrase,subdivision])

func pace_room() -> void:
	spawn_in-=DT
	# Keep reinforcements and their arrival chimes on the song's sixteenths.
	if spawn_in>0.00001 or song_frame%STEP!=0: return
	var limit:=44
	if boss:
		spawn_in=2. if classic else 2.5
	elif classic:
		# Even at peak density, leave one sixteenth between landing and the next cue.
		spawn_in=maxf((ARRIVAL_TICKS+STEP)*DT,.84-.14*wave-seconds*.016)
	else:
		var section:=mini(2,int(frame/(10*HZ)))
		var tier:=pressure()
		limit=CROWD_LIMIT[tier][section]
		spawn_in=(OPENING_SPACING if level==SYNTH else SPACING)[tier][section]*STEP*DT
	# A full room drops its next arrival. Never bank a backlog of enemies.
	if mobs.size()+incoming.size()<limit: spawn_random()

func collect_xp() -> void:
	var radius:=pickup_radius()
	# Sweep the whole movement segment so a fast cursor dash cannot skip an orb.
	for i in range(orbs.size()-1,-1,-1):
		var orb:=orbs[i]
		if frame>=orb.expires_at:
			orbs.remove_at(i)
			continue
		var nearest:=pos if old==pos else Geometry2D.get_closest_point_to_segment(orb.pos,old,pos)
		if orb.pos.distance_squared_to(nearest)>radius*radius: continue
		orbs.remove_at(i)
		xp+=1
		# Treat a sweep through several orbs as one tap.
		if frame-last_pickup>=QUARTER/2:
			sound("xp")
			for key in ["pickup","sustain"]:
				if key in build: sound(key)
		last_pickup=frame
		effect("ring",orb.pos,MINT,23)
		if xp>=xp_goal():
			finish_set()
			return

func finish_set() -> void:
	incoming.clear()
	orbs.clear()
	held=false
	state="complete"
	reward_left=SET_CLEAR_TICKS

func award_set() -> void:
	score+=1000
	hp=mini(hp+1,max_hp)
	state=set_reward()
	if state=="draft":
		draft()
		return
	if state=="reward": capacity+=1
	reward_left=REWARD_TICKS

func draft(is_relic := false) -> void:
	state="draft"
	held=false
	relic=is_relic
	pick_delay=PICK_DELAY
	offers.clear()
	var pool: Array[String]=[]
	for key in catalog.mods:
		if rush and key in ["pickup","sustain"]: continue
		if catalog.mods[key].relic==relic and not key in build:
			pool.append(key)
	if not relic and build.is_empty():
		offers.append("auto")
		pool.erase("auto")
	while offers.size()<3 and not pool.is_empty():
		offers.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))

func draft_modules() -> void:
	state="module"
	relic=false
	pick_delay=PICK_DELAY
	offers.clear()
	var pool: Array=catalog.modules.keys()
	for key in modules: pool.erase(key)
	# A module deal must not advance the spawn and relic random stream.
	var deal:=RandomNumberGenerator.new()
	deal.seed=rng.seed ^ (level<<16)
	for i in 3: offers.append(pool.pop_at(deal.randi_range(0,pool.size()-1)))

func pass_module() -> void:
	if state=="module" and pick_delay==0: next_level()

func choose(index: int) -> void:
	if pick_delay>0 or index<0 or index>=choice_count(): return
	var key:=offers[index]
	if state=="module":
		modules.append(key)
		next_level()
		sound("switch0")
		return
	build.append(key)
	if key=="armor":
		max_hp+=2
		hp=mini(hp+3,max_hp)
	if rush and not relic:
		draft(true)
	elif not relic:
		advance_room()
	elif level in MODULE_STOPS:
		draft_modules()
	else:
		next_level()

func next_level() -> void:
	level+=1
	if rush:
		capacity=mini(MAX_ROUNDS,capacity+1)
		enter_boss()
		return
	wave=0
	start_room(true)

func hit(m: Actor, amount: int, echo: bool) -> void:
	if m.hp<=0 or amount<=0: return
	m.hp-=amount
	m.flash=PRISM_HIT_TIME if m==boss and level==TRANCE else .09
	effect("spark",m.pos,GOLD if m==boss else PINK,4)
	if m.hp>0: return
	effect("spark",m.pos,PINK,16)
	effect("ring",m.pos,PINK,m.radius*2.1)
	sound("kill")
	kills+=1
	if not boss: orbs.append(XPOrb.new(m.pos,frame,ORB_LIFETIME*3/2 if "sustain" in build else ORB_LIFETIME))
	if echo: loops+=1
	streak=mini(8,streak+1) if chain>0 else 1
	chain=1.4
	var points:=(5000 if m==boss else (150 if echo else 100))*streak
	score+=points
	shake=maxf(shake,1.5)
	effect("mark",m.pos,PINK,m.radius)

func blast(at: Vector2, radius: float, echo: bool) -> void:
	effect("ring",at,GOLD,radius)
	effect("spark",at,GOLD,8)
	for m in mobs:
		if m.pos.distance_to(at)<radius+m.radius: hit(m,1,echo)
	for i in range(bullets.size()-1,-1,-1):
		if bullets[i].pos.distance_to(at)<=radius: bullets.remove_at(i)

func hit_target(m: Actor, damage: int, strike_data: Pulse.Strike) -> void:
	var echo:=strike_data.echo
	hit(m,damage,echo)
	# One roll per enemy across the entire strike, including both Fracture rays.
	if strike_data.touched.has(m): return
	strike_data.touched[m]=true
	if "tap" in build and hp<max_hp:
		if heal_rng.randi_range(1,100)==1:
			hp+=1
			sound("tap")
			effect("heal",pos,MINT)
	if "arc" in build:
		for other in mobs:
			if other!=m and other.hp>0 and m.pos.distance_to(other.pos)<130:
				sound("arc")
				effect("chain",m.pos,VIOLET,other.pos)
				hit(other,1,echo)
				break

func shielding() -> bool:
	return shield!=null and shield.hp>0 and song_frame%BAR<3*QUARTER

func boosted(m: Actor) -> bool:
	return amplifier!=null and amplifier.hp>0 and song_frame%BAR<2*QUARTER and m.kind in HEALTH and m.pos.distance_squared_to(amplifier.pos)<BOOST_RANGE*BOOST_RANGE

func crossfire(l: Trail, a: Vector2, b: Vector2) -> void:
	for other in trails:
		if other==l or other.slot in l.active.crossings: continue
		for end in other.ends:
			var pt: Variant=Geometry2D.segment_intersects_segment(a,b,other.origin,end)
			if pt==null or pt==l.origin or pt==other.origin or pt==end: continue
			l.active.crossings[other.slot]=true
			sound("cross")
			blast(pt,47,true)
			break

func sweep(l: Trail, wave: Pulse.Wave, side:=false) -> void:
	var shot:=l.active
	var moving:=l.pattern.discs
	var travel:=wave.distance+Pulse.DISC_SPEED*DT if moving else 1000.
	var hits: Dictionary={}
	var live:=shielding()
	var front:=shield.pos+shield.facing*SHIELD_DEPTH if live else Vector2.ZERO
	var arm:=shield.facing.orthogonal()*SHIELD_SPAN if live else Vector2.ZERO
	var crossed:=not side and shot.echo and "cross" in build
	# Resolve all lanes against the same living crowd before paying out damage.
	for i in l.ends.size():
		var bit:=1<<i
		if wave.stopped & bit: continue
		var end:=l.ends[i]
		var axis:=l.origin.direction_to(end)
		var a:=l.origin+axis*wave.distance
		var b:=l.origin+axis*travel
		if travel>=l.origin.distance_to(end):
			b=end
			wave.stopped|=bit
		var covered:=false
		var blocked:=false
		if live and (a-front).dot(shield.facing)>0.:
			# The rim of a wide disc can reach a protected target a few ticks
			# before its centre reaches the shield. Check the remaining lane.
			var contact: Variant=Geometry2D.segment_intersects_segment(a,end,front-arm,front+arm)
			if contact!=null:
				covered=true
				if a.distance_squared_to(contact)<=a.distance_squared_to(b):
					b=contact
					blocked=true
					wave.stopped|=bit
		var first: Actor
		var nearest:=INF
		var impact:=b
		for m in mobs:
			if m.hp<=0 or (covered and (m.pos-front).dot(shield.facing)<0.): continue
			if moving and (int(wave.contacts.get(m,0)) & bit): continue
			var point:=Geometry2D.get_closest_point_to_segment(m.pos,a,b)
			var radius:=m.radius+l.radius
			if m.pos.distance_squared_to(point)>radius*radius: continue
			if l.pattern.piercing:
				hits[m]=int(hits.get(m,0))|bit
			elif a.distance_squared_to(point)<nearest:
				first=m
				nearest=a.distance_squared_to(point)
				impact=point
		if first:
			hits[first]=int(hits.get(first,0))|bit
			wave.stopped|=bit
			if l.pattern.damage>1: effect("impact",impact,GOLD,l.radius)
		elif blocked: effect("spark",b,ICE,5)
		if not moving: l.impacts[i]=impact
		if crossed: crossfire(l,a,impact)
	for m: Actor in hits:
		if m.hp<=0: continue
		var prior:=int(wave.contacts.get(m,0))
		var mask:=prior|int(hits[m])
		wave.contacts[m]=mask
		var amount:=0
		if prior==0: amount=shot.damage if wave.opening else 1
		# Award the overlap bonus exactly when a second lane connects.
		if wave.opening and l.pattern.pellets and (prior & (prior-1))==0 and (mask & (mask-1))!=0:
			amount+=1
		if amount>0: hit_target(m,amount,shot)
	wave.distance=travel

func launch_wave(l: Trail, first: bool) -> void:
	var wave:=Pulse.Wave.new(first)
	if l.pattern.discs:
		l.active.moving.append(wave)
	else:
		l.flash=.18
		sweep(l,wave)
	if not first: effect("rattle",l.origin,l.pattern.tint,l.slot)

func advance_strike(l: Trail) -> void:
	var shot:=l.active
	shot.age+=1
	for wave in shot.moving:
		sweep(l,wave)
	for i in range(shot.moving.size()-1,-1,-1):
		if shot.moving[i].stopped==(1<<l.ends.size())-1: shot.moving.remove_at(i)
	if shot.age%STEP==0 and shot.age/STEP<l.pattern.waves: launch_wave(l,false)
	if shot.age>=(l.pattern.waves-1)*STEP and shot.moving.is_empty(): l.active=null

func strike(l: Trail, echo: bool) -> void:
	var lead:=not echo and "lead" in build and trails.size()==1
	var heavy:=echo and "heavy" in build
	var extra:=echo and "double" in build and posmod(step-l.beat,16)==8
	var boost:=not echo and charged()
	l.radius=HEAVY_RADIUS if heavy else (WIDE_RADIUS if not echo and "bore" in build else BASE_RADIUS)
	if l.pattern.discs: l.radius*=3.
	l.active=Pulse.Strike.new(echo,l.pattern.damage+int(l.synced)+int(heavy)+int(lead)+int(boost))
	l.impacts=l.ends.duplicate()
	l.flash=.18
	launch_wave(l,true)
	effect("muzzle",l.origin,l.pattern.tint,{"tips":l.impacts,"echo":echo,"kind":l.pattern.sample_index,
		"perfect":l.synced,"slot":l.slot,"lead":lead,"extra":extra,"charged":boost,"disc":l.pattern.discs,"axis":l.axis})
	if echo and "spread" in build:
		for a in [-SIDE_ANGLE,SIDE_ANGLE]:
			var side:=Trail.new(l.origin,l.axis.rotated(a),0,0,["rail"])
			side.active=l.active
			side.impacts=side.ends.duplicate()
			sweep(side,Pulse.Wave.new(false),true)
			effect("beam",l.origin,l.pattern.tint,side.impacts[0])
	if l.pattern.waves==1 and not l.pattern.discs: l.active=null

func fire(manual := true) -> void:
	if state!="play" or dash_left>0 or recoil>0: return
	if trails.size()>=capacity:
		if dry<=0: sound("empty")
		dry=.9
		return
	if aim.distance_to(pos)<1: return
	var slot:=0
	var taken:=0
	for trail in trails: taken|=1<<trail.slot
	while taken & (1<<slot): slot+=1
	var beat:=nearest_beat()
	var synced:=manual and on_beat(beat) and last_perfect!=beat
	var pulse:=posmod(beat*4,16) if synced else (song_frame/STEP)%16
	var l:=Trail.new(pos,aim-pos,slot,pulse,modules,synced,focused)
	trails.append(l)
	recoil=l.pattern.delay
	var kick:=l.pattern.kick
	velocity=(velocity-pos.direction_to(aim)*kick*(.4 if focused else 1.)*(.6 if "stable" in build else 1.)).limit_length(MAX_SPEED)
	strike(l,false)
	charged_until=0.
	shake=maxf(shake,1.8)
	if manual and timed(): attempts+=1
	if synced:
		perfects+=1
		last_perfect=beat
		sound("accent")
		effect("ring",pos,ACID,39)
		if "drop" in build:
			sound("drop")
			blast(pos,95,false)

func dash(target:=aim) -> void:
	if state!="play" or cooldown>0: return
	if dash_to_cursor: target=target.clamp(EDGE,SIZE-EDGE)
	if pos.distance_to(target)<1: return
	velocity=Vector2.ZERO
	dash_dir=pos.direction_to(target)
	dash_left=minf(dash_range(),pos.distance_to(target))
	cooldown=dash_cooldown()
	invulnerable=maxf(invulnerable,.27)
	dash_id+=1
	effect("launch",pos,ACID,dash_dir)
	sound("dash")
	for key in ["reach","stride","cut"]:
		if key in build: sound(key)

func steer() -> void:
	var speed:=run_speed()
	var target:=moving.limit_length()*speed
	if focused:
		velocity=velocity.move_toward(target*.45,FOCUS_BRAKE*DT)
	elif target==Vector2.ZERO:
		# Settle a tap quickly, but let a full-speed glide play out.
		var brake:=lerpf(COUNTER_BRAKE,DRAG,smoothstep(0.,speed*.65,velocity.length()))
		velocity=velocity.move_toward(Vector2.ZERO,brake*DT)
	elif velocity.dot(target)<0:
		velocity=velocity.move_toward(target,COUNTER_BRAKE*DT)
	elif velocity.length_squared()>0.:
		# Steer through corners without losing speed halfway around the bend.
		var turn:=velocity.angle_to(target)
		var limit:=TURN_RATE*DT
		var heading:=target.normalized() if absf(turn)<=limit else velocity.normalized().rotated(signf(turn)*limit)
		velocity=heading*move_toward(velocity.length(),target.length(),ACCELERATION*DT)
	else:
		velocity=velocity.move_toward(target,ACCELERATION*DT)
	pos+=velocity*DT

func move() -> void:
	old=pos
	if dash_left>0:
		var d:=minf(dash_left,DASH_SPEED*DT)
		dash_left-=d
		pos+=dash_dir*d
		dash_contact()
		effect("ghost",pos,ACID)
		# Carry speed only when steering out of the dash. Neutral lands exactly.
		if dash_left==0 and not focused:
			var alignment:=clampf(moving.dot(dash_dir),0.,1.)
			velocity=dash_dir*run_speed()*1.5*alignment
	else:
		steer()
	pos=pos.clamp(EDGE,SIZE-EDGE)
	# Shed only the component pressing into a wall, so strafing still works.
	if (pos.x<=EDGE.x and velocity.x<0) or (pos.x>=SIZE.x-EDGE.x and velocity.x>0): velocity.x=0
	if (pos.y<=EDGE.y and velocity.y<0) or (pos.y>=SIZE.y-EDGE.y and velocity.y>0): velocity.y=0

func dash_contact() -> void:
	for i in range(trails.size()-1,-1,-1):
		var l:=trails[i]
		if pos.distance_to(l.nearest(pos))>(30 if "magnet" in build else 15): continue
		trails.remove_at(i)
		reclaims+=1
		dry=0
		# Judge the crossing, not the launch. Several trails grant one shot.
		var beat:=nearest_beat()
		if on_beat(beat):
			var until:=beat_time(beat+charge_beats())+BEAT_WINDOW
			if until>charged_until:
				charged_until=until
				recoil=0.
				effect("ring",pos,GOLD,43)
				sound("accent")
		effect("recover",pos,l.pattern.tint,l)
		sound("collect%d"%l.slot)
		if "magnet" in build: sound("magnet")
		if "nova" in build:
			sound("nova")
			blast(pos,70,false)
	if "cut" in build:
		for m in mobs:
			if m.tag!=dash_id and m.pos.distance_to(pos)<m.radius+18:
				m.tag=dash_id
				hit(m,2,false)

func injure() -> void:
	if god_mode or invulnerable>0: return
	hp-=1
	invulnerable=HURT_TIME
	shake=6
	hurt=HURT_TIME
	chain=0
	streak=0
	sound("hurt")
	if "armor" in build: sound("armor")
	effect("spark",pos,PINK,20)

func projectile(m: Actor, velocity: Vector2) -> void:
	projectile_at(m.pos,velocity)

func projectile_at(origin: Vector2, velocity: Vector2) -> void:
	var shot:=Actor.new(origin,"bullet",[5,1,0])
	shot.vel=velocity
	bullets.append(shot)

func volley(count: int, angle: float, speed: float, spacing:=0.) -> void:
	if spacing==0.: spacing=TAU/count
	for i in count:
		projectile(boss,Vector2.from_angle(angle+spacing*i)*speed)

func volley_ready(at: int) -> bool:
	if at<=song_offset: return false
	if level==CHIP: return at>=song_offset+BAR
	if level==METAL: return at>=BAR
	return true

# Progress between consecutive volleys, including intervals across a bar line.
func volley_phase() -> float:
	var accents: Array=VOLLEY_TICKS[level-1]
	var tick:=song_frame%BAR
	var last: int=accents.back()-BAR
	var next: int=BAR+accents[0]
	for accent: int in accents:
		if tick<accent:
			next=accent
			break
		last=accent
	var progress:=float(tick-last)/(next-last)
	# During the entrance, wind up for the first shot without a false recoil.
	if boss and state!="soundcheck" and not volley_ready(song_frame-tick+last):
		return maxf(.5,progress) if volley_ready(song_frame-tick+next) else .5
	return progress

func perform() -> void:
	# Ease along the same path between kicks without accumulating phase drift.
	var beat:=float(song_frame)/QUARTER
	var motion:=beat+.05*sin(TAU*beat)
	match level:
		SYNTH: boss.pos=Vector2(400+sin(motion*PI/8)*205,145-cos(motion*PI/5)*42)
		TRANCE: encounter.prism(self)
		CHIP: boss.pos=Vector2(400+sin(motion*PI/6)*187,147-34*cos(motion*PI/2))
		METAL: boss.pos=boss.pos.move_toward(Vector2(400+sin(motion*PI/5)*176,133+39*pow(sin(motion*PI/2),2)),185.*DT)
		DUBSTEP: boss.pos=Vector2(400+sin(motion*PI/8)*217,133+46*sin(motion*PI/2))
		ORCHESTRA: boss.pos=boss.pos.move_toward(Vector2(400+sin(motion*PI/7)*212,158-64*cos(motion*PI/4)),185.*DT)
	encounter.advance(self)
	var can_sweep:=level==SYNTH or (level==ORCHESTRA and frame>=QUARTER)
	if can_sweep and song_frame%(2*BAR)==2*BAR-WARNING_TICKS:
		warning=pos.y
		sound("warn")
	if song_frame%(2*BAR)==0 and warning>=0:
		if absf(pos.y-warning)<27: injure()
		effect("pulse",Vector2(0,warning),PINK)
		shake=4
		warning=-1

	var phase:=song_frame%BAR
	if phase not in VOLLEY_TICKS[level-1] or not volley_ready(song_frame): return
	enemy_sound(boss)
	var rage:=raging()
	var aim_angle:=boss.pos.angle_to_point(pos)
	if not encounter.teeth.is_empty() and frame==encounter.launch+SHRED_TICK:
		encounter.shred(self)
		return
	match level:
		SYNTH:
			volley(16 if rage else 12,song_seconds*.25,104 if rage else 86)
		TRANCE:
			volley(4 if rage else 3,beat*.41,112 if rage else 94)
		CHIP:
			var wings:=2 if rage else 1
			volley(2*wings+1,aim_angle-wings*.27,126,.27)
		METAL:
			if phase==2*QUARTER:
				# Catch a continuous strafe, but leave room to reverse or brake.
				var lead:=boss.pos.angle_to_point(pos+(velocity*.72).limit_length(145.))
				var wings:=2 if rage else 1
				volley(2*wings+1,lead-wings*.34,236,.34)
			else:
				volley(7 if rage else 6,floorf(step/2.)*.37,175 if rage else 152)
		DUBSTEP:
			if phase==2*QUARTER: volley(14 if rage else 11,beat*.22,83)
			else: volley(3,aim_angle-.28,144,.28)
		ORCHESTRA:
			if phase%(2*QUARTER)==0: volley(8 if rage else 6,beat*.32,103)
			elif not encounter.reflections.is_empty():
				# Split the usual three-shot fan across the three cores.
				projectile(boss,Vector2.from_angle(aim_angle)*138.)
				for at in encounter.reflections:
					if at.distance_to(pos)>64.: projectile_at(at,at.direction_to(pos)*138.)
			else: volley(3,aim_angle-.32,138,.32)

# A brief push followed by a slower glide. Subtract the pulse's average
# over the cycle so changing its width doesn't change distance travelled.
func pulse(tick: int, cycle: int, width: int) -> float:
	return 1.-smoothstep(0.,width,tick%cycle)-float(width+1)/(2*cycle)

# Small track accents layered over each enemy's own rhythm.
func groove() -> float:
	match level:
		TRANCE: return -.16*cos(TAU*song_frame/QUARTER)
		CHIP: return .4*(1.-smoothstep(0.,.32,volley_phase()))-.05
		METAL: return .72*(1.-smoothstep(0.,.36,volley_phase()))
		DUBSTEP: return .04+.95*pulse(song_frame+2*QUARTER,BAR,47)
		ORCHESTRA: return .06+.17*cos(TAU*song_frame/BAR)
	return 0.

func flank(m: Actor, stride: float) -> Vector2:
	var offset:=pos-m.pos
	if m.fire_at==0 and song_frame%BAR==2*QUARTER and offset.length()<245.:
		m.fire_at=song_frame+2*QUARTER
		var predicted:=pos+velocity.limit_length(RUN_SPEED)*.35
		m.target=(predicted+m.pos.direction_to(predicted)*100.).clamp(EDGE,SIZE-EDGE)
		m.facing=m.pos.direction_to(m.target)
	if m.fire_at>0:
		if song_frame<m.fire_at: return Vector2.ZERO
		if m.pos.distance_to(m.target)>1.:
			return m.facing*minf(630.,m.pos.distance_to(m.target)/DT)
		m.fire_at=0
	var radial:=offset.normalized()
	var tangent:=radial.orthogonal()
	var closing:=clampf((offset.length()-142.)/75.,-1.,1.)
	m.facing=(tangent*(1.-absf(closing)*.75)+radial*closing).normalized()
	return m.facing*m.speed*stride

func enemy_beat() -> void:
	var phase:=song_frame%BAR
	for m in mobs:
		match m.kind:
			"boss": continue # Cued by the actual volley, including triplets.
			"tank","shield","flanker":
				if phase%(2*QUARTER)!=0: continue
			"dart":
				if phase%(2*QUARTER)!=QUARTER: continue
			"amp":
				if phase>=2*QUARTER: continue
		enemy_sound(m)

func enemies() -> void:
	var base:=1.+groove()
	var stride:=base+.75*pulse(song_frame,QUARTER,23)
	var dart:=base+1.55*pulse(song_frame+QUARTER,2*QUARTER,17)
	var tank:=base+1.2*pulse(song_frame,2*QUARTER,39)
	for m in mobs:
		if m.hp<=0: continue
		m.old=m.pos
		m.flash-=DT
		var d:=m.pos.distance_to(pos)
		if m==boss:
			perform()
		else:
			var speed:=m.speed*stride
			match m.kind:
				"dart": speed=m.speed*dart
				"tank": speed=m.speed*tank
				"shield":
					var turn:=m.facing.angle_to(pos-m.pos)
					m.facing=m.facing.rotated(clampf(turn,-.62*DT,.62*DT))
					speed=m.speed*tank
				"amp":
					if d<170: speed=0.
				"gun":
					if song_frame>=m.fire_at and song_frame%QUARTER==0:
						projectile(m,m.pos.direction_to(pos)*128)
						m.fire_at=song_frame+GUN_PERIOD
					# Plant for the last sixteenth before firing.
					if m.fire_at-song_frame<=STEP or (d>=140 and d<=230): speed=0.
					elif d<140: speed=-speed
			if boosted(m): speed*=1.45
			m.vel=flank(m,stride) if m.kind=="flanker" else m.pos.direction_to(pos)*speed
			if "slow" in build: m.vel*=.85
			m.pos+=m.vel*DT
			if m.kind!="flanker" or m.fire_at==0: separate(m)
			m.pos=m.pos.clamp(Vector2(7,7),Vector2(793,418))
		if d<m.radius+9 and invulnerable<=0:
			injure()
			if m!=boss: m.hp=0
	for i in range(mobs.size()-1,-1,-1):
		if mobs[i].hp<=0: mobs.remove_at(i)
	for i in range(bullets.size()-1,-1,-1):
		var s:=bullets[i]
		s.old=s.pos
		s.pos+=s.vel*DT
		if s.pos.distance_to(pos)<15:
			injure()
			bullets.remove_at(i)
		elif not Rect2(Vector2.ZERO,SIZE).has_point(s.pos):
			bullets.remove_at(i)

func separate(m: Actor) -> void:
	for other in mobs:
		if other==m or other.hp<=0: continue
		var r:=m.radius+other.radius+2
		if m.pos.distance_squared_to(other.pos)<r*r:
			m.pos+=other.pos.direction_to(m.pos)*DT*49
	if "gravity" in build:
		for l in trails:
			if posmod(l.beat-step,period())>4: continue
			var q:=l.nearest(m.pos)
			if q.distance_to(m.pos)<81: m.pos=m.pos.lerp(q,5*DT)

func resolve_completion() -> void:
	if not boss:
		award_set()
	elif practice or level==STANDARD_ROUTES.size():
		state="win"
	else:
		draft(not rush)

func advance_room() -> void:
	wave+=1
	start_room(true)

# Testing shortcut. Skip the timers, but use the same reward and draft paths.
func skip_stage() -> void:
	if state!="play": return
	test_run=true
	held=false
	events.clear()
	if boss:
		boss.hp=0
		mobs.clear()
		incoming.clear()
		bullets.clear()
		warning=-1
	else:
		xp=xp_goal()
		orbs.clear()
	resolve_completion()
	if state in ["reward","intro"]: advance_room()

func intermission() -> void:
	if state in ["reward","intro","complete"]:
		reward_left-=1
		if reward_left>0: return
		if state=="complete": resolve_completion()
		else: advance_room()
		return
	if state in ["draft","module"]:
		pick_delay=maxi(0,pick_delay-1)
		return
	if state=="burst":
		finale-=DT
		shake=maxf(0,shake-18*DT)
		if finale<=0:
			state="complete"
			reward_left=REWARD_TICKS
			sound("end1")

func tick() -> void:
	if state=="soundcheck":
		frame+=1
		if step!=frame/STEP:
			step=frame/STEP
			music_step()
		return
	if state in ["burst","complete","draft","module","reward","intro"]:
		# Let the shared synth run while combat, pickups and the spawn clock rest.
		song_offset+=1
		intermission()
		if state!="win" and song_frame%STEP==0: synth_step(song_frame/STEP,2)
		return
	if state!="play": return
	frame+=1
	recoil-=DT
	if cooldown>0.:
		cooldown-=DT
		if cooldown<.000001:
			cooldown=0.
			if "reset" in build: sound("reset")
	invulnerable-=DT
	hurt-=DT
	dry-=DT
	chain-=DT
	shake=maxf(0,shake-18*DT)
	for l in trails:
		l.flash=maxf(0,l.flash-DT)
		if l.active: advance_strike(l)
	var next:=song_frame/STEP
	var new_step:=next!=step
	if new_step:
		step=next
		music_step()
		for l in trails:
			var until:=posmod(l.beat-step,period())
			if until==1 and "gravity" in build: sound("gravity")
			if until==0 and l.flash<.03: strike(l,true)
	move()
	if held and "auto" in build: fire(false)
	pace_room()
	enemies()
	land_arrivals()
	if song_frame%QUARTER==0: enemy_beat()
	if boss and boss.hp<=0:
		state="burst"
		finale=1
		shake=11
		warning=-1
		mobs.clear()
		incoming.clear()
		bullets.clear()
		effect("spark",boss.pos,ACID,90)
		sound("hurt")
	elif hp<=0:
		state="lost"
		sound("end0")
	elif not boss:
		collect_xp()
