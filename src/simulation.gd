extends RefCounted
const Encounter = preload("res://src/encounter.gd")
## Pure fixed-step combat. The renderer only reads snapshots and drains events.
const HZ := 120
const DT := 1.0 / HZ
const SIZE := Vector2(920,425) # Visible playfield and boss arena.
const OPEN_SIZE := Vector2(1600,850)
const SPAWN_AREA := OPEN_SIZE*.5 # Keep open-stage encounter distances independent of camera width.
const CENTER := SIZE * 0.5
const ROOMS := ["INTAKE","OVERRIDE","FEEDBACK","REDLINE"]
enum { SYNTH=1, TRANCE, DARK_BREAKBEAT, DUB_TECHNO, DUBSTEP, ORCHESTRA }
const Pulse=preload("res://src/pulse.gd")
const MODULE_STOPS := [SYNTH, DARK_BREAKBEAT, DUBSTEP]
enum Mix { KICK, DRUMS, BASS, TEXTURE, FULL }
const PULSE_LOOPS := [DARK_BREAKBEAT, DUB_TECHNO]
const BOSS_LOOPS := [SYNTH, TRANCE, DARK_BREAKBEAT, DUB_TECHNO]
const GENRES := ["SYNTH","TRANCE","DARK BREAKBEAT","DUB TECHNO","DUBSTEP","ORCHESTRA"]
const HEADLINERS := ["THE CONDUCTOR","PRISM","BLUE NOTE","SHREDDER","AFTERSHOCK","THE MAESTRO"]
const ACCENTS := [Color("58efff"),Color("82adff"),Color("ffc467"),Color("ff532e"),Color("d287ff"),Color("ffdc8c")]
const VENTS := [Color("ffb347"),Color("7032dd"),Color("279a9e"),Color("ff133f"),Color("267aff"),Color("bd3168")]
const BOSS := 4
# After the tutorial, split the XP sets evenly around one upgrade draft.
# Quick Start skips the longer opening but still has both halves of each track.
const STANDARD_ROUTES := [[0,1,2,3,BOSS],[0,1,2,3,BOSS],[2,3,BOSS],[2,3,BOSS],[2,3,BOSS],[2,3,BOSS]]
const QUICK_ROUTES := [[1,3,BOSS],[1,3,BOSS],[2,3,BOSS],[2,3,BOSS],[2,3,BOSS],[2,3,BOSS]]
const MAX_ROUNDS := 6
const STATS := {"bug":[12,1,36],"dart":[9,1,83],"tank":[18,3,31],"gun":[14,2,35],
	"flanker":[13,2,110],"shield":[16,3,38],"amp":[14,2,46],"shifter":[17,4,48],"boss":[41,64,0]}
const DEBUT := {TRANCE:"flanker",DARK_BREAKBEAT:"shield",DUB_TECHNO:"amp"}
const SHIELD_DEPTH := 34.
const SHIELD_SPAN := 56.
const BOOST_RANGE := 155.
const PRISM_HIT_TIME := .2
const HURT_TIME := 1.14
const HEALTH := {"bug":[1,1,1,1,1,2],"dart":[1,1,1,1,2,2],"tank":[3,3,4,4,5,6],"gun":[2,2,2,3,3,4],
	"boss":[64,88,104,120,135,151]}
const QUARTER := 60
const STEP := 15
const LOOP_TESTS := {"loop2":2,"loop4":4}
const ARRIVAL_TICKS := QUARTER/2
const SPAWN_CLEARANCE := 168.
const SPAWN_MARGIN := Vector2(38,38)
const BEAT_WINDOW := 0.085
const OFFBEAT_WINDOW := 0.060
const ACCENT_GAP := 22 # 183 ms. Leave some room around a 30-tick eighth.
const RHYTHM_GAIN := 1.30
const OFFBEAT_WIDTH := 6.*RHYTHM_GAIN
const PLUCK_CLEAR := 16.
const PLUCK_RADIUS := 15.
const RUN_SPEED := 210.
const SNAP_SPEED := 1.+.25*RHYTHM_GAIN
const SNAP_TICKS := QUARTER/2
const REVERSE_SPEED := 1.20
const BREAKBEAT_RADIUS := 30.*RHYTHM_GAIN
const ACCELERATION := 2640.
const DRAG := 1440.
const COUNTER_BRAKE := 3840.
const FOCUS_BRAKE := 4200.
const TURN_RATE := TAU*2.5
const MAX_SPEED := 540.
const EDGE := Vector2(17,17)
const BAR := 4*QUARTER
const SEVEN := 7*QUARTER/2
const FIVE := 5*QUARTER/2
const GUN_PERIOD := 5*QUARTER
const WARNING_TICKS := 2*QUARTER
# Ticks within a bar, matching the accents in tools/score.py. Blue Note's
# second clang is a triplet, between the regular sixteenth-note steps.
const SHRED_TICK := 6*STEP
const VOLLEY_TICKS := [[0],[30,90,150,210],[0,100,180],[0,SHRED_TICK,120,180],[120,210],[0,90,120,2*QUARTER+SHRED_TICK]]
const REWARD_TICKS := 3*QUARTER
const SET_CLEAR_TICKS := 2*QUARTER
const PICK_DELAY := QUARTER
# XP per set, in route order. Bosses use health instead.
const STANDARD_XP := [[8,20,24,28],[24,26,28,30],[100,101],[118,119],[138,139],[158,159]]
const QUICK_XP := [[6,24],[96,97],[116,117],[136,137],[156,157],[176,177]]
const ORB_LIFETIME := 3*BAR
const PICKUP_RADIUS := 36.
const SOUND_CHANCE := .08
const SOUND_LIFETIME := 4*BAR
const SOUND_RADIUS := 24.
const SOUND_MODULES := {"Delay":Color("68deff"),"Chorus":Color("ff97dd"),"Reverb":Color("ffca69")}
const DASH_SPEED := 1020.
const DASH_RANGE := 150.
const MAX_TIER := 5
const BASE_RADIUS := 6.
const SIDE_ANGLE := .45
const MINT := Color("60ffb1")
# Sixteenths between arrivals at each pressure tier for 0–10s, 10–20s and beyond.
const SPACING := [[13,11,8],[10,8,6],[8,6,5],[6,5,3]]
const SYNTH_SPACING := [[16,12,10],[14,10,8],[10,8,7],[9,7,6]]
const MID_TRACK_SPACING := [7,6,4]
const QUICK_REDLINE_SPACING := [5,4,3]
const SYNTH_SPEED := [.85,.9,.95,1.]
# Reinforce every Nth cue with a pair. Both markers keep the full warning
# time, even when the single arrivals are already three sixteenths apart.
const PAIR_EVERY := [0,10,8,6,5,4]
# Dub Techno's syncopated pushes already add about 15% travel per bar.
const TRACK_SPEED := [1.,1.04,1.10,1.16,1.30,1.36]
const ODD_SPACING := [13,10,8]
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
	func _init(at: Vector2, frame: int, duration:=ORB_LIFETIME, bounds:=SIZE) -> void:
		pos=at.clamp(Vector2(14,14),bounds-Vector2(14,14))
		lifetime=duration
		expires_at=frame+lifetime

class SoundDrop:
	var pos: Vector2
	var expires_at: int
	var module: String
	func _init(at: Vector2, frame: int, key: String) -> void:
		pos=at
		expires_at=frame+SOUND_LIFETIME
		module=key

class Actor:
	var pos: Vector2
	var old: Vector2
	var vel := Vector2.ZERO
	var kind: String
	var radius: float
	var hp: float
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
	var record_strike: Pulse.Strike
	var bursts: Array[Pulse.Strike]=[]
	var orbit: Pulse.Orbit
	var last_strike:=-HZ
	var synced: bool
	var offbeat:=false
	var cleared:=false
	var plucked:=false
	var radius := BASE_RADIUS
	var flash := 0.0
	func _init(start: Vector2, direction: Vector2, index: int, pulse: int, modules: Array=[], boost:=false, focus:=false, bounds:=SIZE, weapon:="pulse") -> void:
		origin=start
		slot=index
		beat=pulse
		pattern=Pulse.new(modules,focus,weapon)
		axis=direction.normalized()
		synced=boost
		if pattern.groove>0.:
			orbit=pattern.create_orbit(start,direction,bounds,HZ)
			return
		for angle in pattern.angles:
			var v:=axis.rotated(angle)
			var length:=pattern.reach
			if absf(v.x) > 0.00001:
				length = minf(length,((bounds.x-5. if v.x>0 else 5.0)-start.x)/v.x)
			if absf(v.y) > 0.00001:
				length = minf(length,((bounds.y-5. if v.y>0 else 5.0)-start.y)/v.y)
			ends.append(start+v*length)
	func nearest(point: Vector2) -> Vector2:
		if orbit: return orbit.nearest(point)
		var best := origin
		for tip in ends:
			var a := Geometry2D.get_closest_point_to_segment(point,origin,tip)
			if point.distance_squared_to(a)<point.distance_squared_to(best):
				best = a
		return best

var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://src/catalog.json"))
var rng := RandomNumberGenerator.new()
var heal_rng := RandomNumberGenerator.new()
var sound_rng := RandomNumberGenerator.new()
var events: Array[Dictionary] = []
var mobs: Array[Actor] = []
var incoming: Array[Actor] = []
var bullets: Array[Actor] = []
var trails: Array[Trail] = []
var orbs: Array[XPOrb] = []
var sound_drops: Array[SoundDrop] = []
var xp := 0
var last_pickup := -HZ
var last_xp_tap := -HZ
# One entry per pick. Copies advance a basic upgrade by exactly one tier.
var build: Array[String] = []
var offers: Array[String] = []
var relic := false
var pick_delay := 0
var arrangement := 0
var bar_threats := 0.
var bar_start_kills := 0
var quiet_bars := 0
var god_mode := false
var test_run := false
var state := "home"
var classic := false
var loop_test_beats := 0 # Zero outside the paired Quick Start playtests.
var combat_ticks := 0
var empty_rack_ticks := 0
var odd_time := false
var shifter: Actor
var bar_start := 0
var bar_length := BAR
var bar_number := 0
enum Accent { TURN, DASH, SHOT, CHARGE, BREAKBEAT, PLUCK }
var rhythm_flash := -HZ
var rhythm_text := ""
var rhythm_tint := GOLD
var rhythm_note := -1
var rhythm_priority := Accent.TURN
var movement_beat := -1
var steer_dir := Vector2.ZERO
var turn_from := Vector2.ZERO
var turn_at := 0
var snap_until := 0
var reverse_until := 0
var breakbeat := false
var open_stage := true
var world_size := SIZE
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
var plucks := 0
var perfects := 0
var offbeats := 0
var attempts := 0
var streak := 0
var chain := 0.0
var hp := 5
var max_hp := 5
var capacity := 1
# A single weapon is shared by every pitch, including rounds unlocked later.
var weapon := "pulse"
var modules: Array[String]=[]
var chamber_cursor:=0
# Sound processing belongs to the pitch, even while its trail is looping.
var sound_modules: Dictionary[int,Dictionary]={}
var loop_cursor:=0
var sound_pickup_slot:=-1
var sound_pickup_at:=-BAR
var frame := 0
var song_offset := 0
var boss_downbeat := 0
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
var boss_attempt:=0
var shield: Actor
var amplifier: Actor
var warning := -1.0
var spawn_in := 0.0
var serial := 0
var last_perfect := -1
var last_offbeat := -1
var last_manual := -HZ
var last_pluck := -1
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
	if odd_time: return 30
	return (QUICK_XP if classic else STANDARD_XP)[level-1][wave]

func set_reward() -> String:
	var upgrade:=room_index()%2==1 if level==SYNTH else (wave+1)*2==set_count()
	if upgrade: return "draft"
	return "intro" if wave+1==set_count() else "next"

func standard() -> bool:
	return not (classic or rush or odd_time)

func track_chamber() -> bool:
	return standard() and level>SYNTH and wave==0

func genre() -> String:
	return GENRES[level-1]

func accent() -> Color:
	return ACCENTS[level-1]

func headliner() -> String:
	return HEADLINERS[level-1]

func boss_health() -> int:
	# Standard faces these bosses with just one and two chambers.
	if standard():
		if level==SYNTH: return 24
		if level==TRANCE: return 60
	return HEALTH.boss[level-1]

func raging() -> bool:
	return boss!=null and boss.hp*2<boss_health()

func core_guarded() -> bool:
	return boss!=null and level==SYNTH and encounter.full_damage_left<=0.

func set_title(room: int) -> String:
	if room==BOSS: return headliner()
	match level:
		TRANCE: return ["DUSK","DESCENT","HYPNOSIS","BLACKOUT"][room]
		DARK_BREAKBEAT: return "NIGHT SHIFT" if room==2 else "SWING TIME"
		DUB_TECHNO: return "ECHO CHAMBER" if room==2 else "BREAKDOWN"
		DUBSTEP: return "BUILDUP" if room==2 else "THE DROP"
		ORCHESTRA: return "OVERTURE" if room==2 else "CRESCENDO"
	return ROOMS[room]

func room_name() -> String:
	if odd_time: return "ODD TIME"
	return set_title(room_index())

func stage_label() -> String:
	return "TRACK %02d  /  "%level+("BOSS" if room_index()==BOSS else "SET %02d"%(wave+1))

func completion_title() -> String:
	return "TRACK COMPLETE" if boss else "SET COMPLETE"

func track_complete() -> bool:
	return state=="complete" and boss!=null

func has_module_reward() -> bool:
	# Even a full rack can trade its weapon at these stops in Full Rush.
	return level in MODULE_STOPS

func chamber_modules(_slot: int) -> Array:
	return modules

func next_slot() -> int:
	if trails.size()>=capacity: return -1
	var used:=0
	for trail in trails: used|=1<<trail.slot
	for i in capacity:
		var slot:=(chamber_cursor+i)%capacity
		if not (used & (1<<slot)): return slot
	return -1

func sound_slot() -> int:
	return loop_cursor if trails.size()>=capacity else next_slot()

func select_chamber(slot: int) -> void:
	if state!="play" or slot<0 or slot>=capacity: return
	if trails.size()>=capacity:
		loop_cursor=slot
		return
	for trail in trails:
		if trail.slot==slot: return
	chamber_cursor=slot

func next_name() -> String:
	if state=="module": return "TRACK %02d  /  %s"%[level+1,GENRES[level]]
	if rush and not relic: return "RELIC CHOICE"
	if state=="draft" and relic and has_module_reward(): return "WEAPON CHOICE"
	if relic: return "TRACK %02d  /  %s"%[level+1,GENRES[level]]
	return set_title(route()[wave+1])

func next_bar_length() -> int:
	if not odd_time: return BAR
	return FIVE if shifter and shifter.hp>0 else SEVEN

func bar_tick() -> int:
	return song_frame-bar_start if odd_time else song_frame%BAR

# Odd bars group eighths as 2+2+3 or 2+3. Stretch only the final kick.
func kick_start() -> int:
	var phase:=bar_tick()
	return song_frame-phase+mini(phase/QUARTER,bar_length/QUARTER-1)*QUARTER

func next_kick(at: int) -> int:
	var end:=song_frame-bar_tick()+bar_length
	if at<end and end-at<2*QUARTER: return end
	return at+QUARTER

func kick_phase(fraction:=0.) -> float:
	var at:=kick_start()
	return (song_frame-at+fraction)/(next_kick(at)-at)

# Use absolute song ticks as beat IDs so early inputs agree across bar changes.
func nearest_beat() -> int:
	var at:=kick_start()
	var following:=next_kick(at)
	return at if song_frame-offset_ms*.001*HZ<(at+following)*.5 else following

func beat_time(beat: int) -> float:
	return float(beat)/HZ+offset_ms*.001

func on_downbeat() -> bool:
	var beat:=nearest_beat()
	var start:=song_frame-bar_tick()
	return (beat==start or beat==start+bar_length) and absf(song_seconds-beat_time(beat))<=BEAT_WINDOW

# A turn and a dash share a movement accent. Shooting has its own allowance.
func claim_movement_beat(beat: int) -> bool:
	if beat==movement_beat: return false
	movement_beat=beat
	return true

func mark_rhythm(note: int, priority: Accent, label: String, tint: Color) -> void:
	# Keep one readable result per note, even when several actions coincide.
	if rhythm_note==note and priority<rhythm_priority: return
	rhythm_note=note
	rhythm_priority=priority
	rhythm_flash=frame
	rhythm_text=label
	rhythm_tint=tint

func on_beat(beat: int) -> bool:
	return absf(song_seconds-beat_time(beat))<=BEAT_WINDOW

func shot_accent_ready() -> bool:
	return frame-last_manual>=ACCENT_GAP

# Return the absolute eighth note so both sides of a calibrated click
# place the same loop. Odd Time also has two eighths between its last kicks.
func between_kicks() -> int:
	var eighth:=QUARTER/2
	var at:=roundi((song_frame-offset_ms*.001*HZ)/eighth)*eighth
	if at<=0 or at==nearest_beat(): return -1
	return at if absf(song_seconds-beat_time(at))<=OFFBEAT_WINDOW else -1

func offbeat_tick() -> int:
	var at:=between_kicks()
	return at if at!=last_offbeat and shot_accent_ready() else -1

func tank_open(beat: int) -> bool:
	return not odd_time and beat%(2*QUARTER)==QUARTER

func charged() -> bool:
	return song_seconds<charged_until

func tier(key: String) -> int:
	return build.count(key)

func equipped_items() -> Array[String]:
	var items: Array[String]=[]
	for key in build:
		if key not in items: items.append(key)
	return items

static func tier_value(entry: Dictionary, rank: int, stat:="per_tier") -> float:
	return entry.get("base",0.)+rank*entry[stat]

func bonus(key: String, stat:="per_tier") -> float:
	return tier_value(catalog.mods[key],tier(key),stat)

func run_speed() -> float:
	return RUN_SPEED*(1.+bonus("stride")/100.)

func dash_range() -> float:
	return DASH_RANGE*(1.+bonus("reach")/100.)

func dash_cooldown(timed_launch:=false) -> float:
	# Recover before the next window. Repeating the instant recovery ends drifts off the kick.
	# Save 0.45 s instead of 0.35 s, rounded to a whole simulation tick.
	if timed_launch: return .30
	return .75*(1.-bonus("reset")/100.)

func pickup_radius() -> float:
	return PICKUP_RADIUS*(1.+bonus("pickup")/100.)

func charge_beats() -> int:
	return int(bonus("battery"))

func base_loop_steps() -> int:
	return loop_test_beats*QUARTER/STEP if loop_test_beats else BAR/STEP

func period() -> int:
	var steps:=base_loop_steps()
	return steps/2 if "double" in build else steps

func toggle_god_mode() -> void:
	god_mode=not god_mode
	if god_mode and state in ["play","paused","draft","module","intro","burst","complete"]:
		test_run=true

func reset_run(opening: String, seed_value: int) -> void:
	rush=opening in ["rush","practice"]
	practice=opening=="practice"
	odd_time=opening=="odd"
	loop_test_beats=LOOP_TESTS.get(opening,0)
	combat_ticks=0
	empty_rack_ticks=0
	test_run=god_mode or rush or odd_time or loop_test_beats>0
	checkpoint.clear()
	boss_attempt=0
	rng.seed=seed_value
	heal_rng.seed=seed_value ^ 0x51A7
	sound_rng.seed=seed_value ^ 0x5F58
	classic=opening=="classic" or loop_test_beats>0
	score=0
	kills=0
	loops=0
	reclaims=0
	plucks=0
	perfects=0
	offbeats=0
	attempts=0
	level=1
	wave=0
	capacity=MAX_ROUNDS if classic or odd_time else 1
	weapon="pulse"
	modules.clear()
	sound_modules.clear()
	max_hp=5
	hp=5
	build.clear()

func start(opening: String, seed_value: int) -> void:
	reset_run(opening,seed_value)
	start_room()

func start_rush(track: int, loadout: Array, rounds: int, seed_value: int, starting_weapon:="pulse") -> void:
	reset_run("practice" if track else "rush",seed_value)
	if starting_weapon in Pulse.WEAPONS: weapon=starting_weapon
	level=maxi(1,track)
	capacity=rounds if practice else 3
	for key in loadout:
		if modules.size()==Pulse.LIMIT: break
		if key in catalog.modules and key not in modules: modules.append(key)
	enter_boss()

func enter_boss(attempt:=0) -> void:
	boss_attempt=attempt
	wave=set_count()
	hp=max_hp
	checkpoint={"score":score,"kills":kills,"loops":loops,"reclaims":reclaims,"plucks":plucks,
		"sounds":sound_modules.duplicate(true),"sound_seed":sound_rng.state,
		"attempts":attempts,"perfects":perfects,"offbeats":offbeats,"seed":rng.state,"heal_seed":heal_rng.state}
	start_room()

func retry_boss() -> void:
	if not rush or state not in ["play","paused","lost","win"]: return
	for key in ["score","kills","loops","reclaims","plucks","attempts","perfects","offbeats"]:
		set(key,checkpoint[key])
	rng.state=checkpoint.seed
	heal_rng.state=checkpoint.heal_seed
	sound_rng.state=checkpoint.sound_seed
	sound_modules=checkpoint.sounds.duplicate(true)
	enter_boss(boss_attempt+1)

func start_room(continue_song:=false) -> void:
	if standard(): capacity=level
	encounter=Encounter.new()
	shifter=null
	bar_start=0
	bar_number=0
	bar_length=next_bar_length()
	rhythm_flash=-HZ
	rhythm_note=-1
	movement_beat=-1
	steer_dir=Vector2.ZERO
	turn_from=Vector2.ZERO
	snap_until=0
	reverse_until=0
	breakbeat=false
	shield=null
	amplifier=null
	state="play"
	offers.clear()
	relic=false
	reward_left=0
	pick_delay=0
	song_offset=song_frame if continue_song else 0
	frame=0
	step=song_frame/STEP if continue_song else -1
	serial=0
	streak=0
	chain=0
	last_perfect=-1
	last_offbeat=-1
	last_manual=-HZ
	last_pluck=-1
	chamber_cursor=0
	loop_cursor=0
	sound_pickup_slot=-1
	sound_pickup_at=-BAR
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
	sound_drops.clear()
	xp=0
	last_pickup=-HZ
	last_xp_tap=-HZ
	mobs.clear()
	incoming.clear()
	bullets.clear()
	boss=null
	world_size=OPEN_SIZE if open_stage and room_index()!=BOSS else SIZE
	var offset:=(world_size-SPAWN_AREA)*.5
	pos=world_size*.5 if open_stage else Vector2(CENTER.x-3,268)
	if room_index()==BOSS:
		encounter.begin(hash([rng.seed,level,boss_attempt]))
		pos=Vector2(CENTER.x-3,340)
		boss=spawn(Vector2(CENTER.x,119),"boss")
		# The fight starts now. Keep the outgoing groove until beat one.
		boss_downbeat=song_frame+posmod(-song_frame,BAR)
		spawn_in=2.9 if classic else 4.5
	elif odd_time:
		announce("shifter")
		for i in 3: announce("bug")
	elif level==SYNTH and wave==0 and classic:
		# In both playtests the player places all six notes from scratch.
		if not loop_test_beats:
			trails.append(Trail.new(offset+Vector2(117,307),Vector2(1,-.37),0,2,chamber_modules(0),false,false,world_size))
			trails.append(Trail.new(offset+Vector2(295,77),Vector2(.97,1),1,6,chamber_modules(1),false,false,world_size))
		for i in 6: announce("bug")
	elif level==SYNTH:
		if not classic: spawn_in=2. if wave==0 else 1.5
		var opening:=8 if classic else 1+2*wave
		for i in opening: spawn_random()
	elif wave==0 and level in DEBUT:
		announce(DEBUT[level])
		spawn_in=2.
	else:
		if not classic: spawn_in=1.5
		for i in (5+wave if classic else 2+pressure()):
			spawn_random()
	old=pos
	# A mid-bar pick holds the previous set's mix until the next downbeat.
	bar_threats=0.
	bar_start_kills=kills
	quiet_bars=0
	if boss:
		if not waiting_for_boss_music(): boss_beat()
	elif not continue_song or wave==0:
		arrangement=mini(room_mix(),mix_limit())
	elif song_frame%BAR==0:
		advance_mix()
	if "slow" in build and continue_song: sound("slow")

func pressure() -> int:
	if odd_time: return 2
	return mini(3,room_index()+level-1)

func spawn(at: Vector2, kind: String) -> Actor:
	var m:=Actor.new(at,kind,STATS[kind])
	activate(m)
	return m

func enemy_health(kind: String) -> int:
	if kind=="boss": return boss_health()
	return HEALTH[kind][level-1] if kind in HEALTH else STATS[kind][1]

func activate(m: Actor) -> void:
	var kind:=m.kind
	m.hp=enemy_health(kind)
	if kind=="bug": m.speed+=pressure()*7
	if kind=="dart": m.speed+=pressure()*6
	if room_index()!=BOSS:
		if level>SYNTH: m.speed*=TRACK_SPEED[level-1]
		elif not classic: m.speed*=.8 if odd_time else SYNTH_SPEED[wave]
	if kind=="gun": m.fire_at=gun_entry()
	if kind=="shield":
		shield=m
		m.facing=m.pos.direction_to(pos)
	if kind=="amp": amplifier=m
	if kind=="shifter": shifter=m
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

# Only look ahead when steering into motion. Recoil alone should never
# steer the view or change which side of the ship gets reinforcements.
func travel_direction() -> Vector2:
	var motion:=dash_dir*DASH_SPEED if dash_left>0. else velocity
	return moving*clampf(motion.dot(moving)/RUN_SPEED,0.,1.)

func spawn_point() -> Vector2:
	# Avoid the ship and its projected course. Recheck at landing in case it turns.
	var ahead:=pos+velocity*ARRIVAL_TICKS*DT+dash_dir*dash_left
	# Keep the same local pressure even when the player is near a wall.
	# Spawn independently of camera pan and render frame rate.
	var bias:=travel_direction()*Vector2(86,46) if world_size!=SIZE else Vector2.ZERO
	var area:=SPAWN_AREA if world_size==OPEN_SIZE else SIZE
	var corner:=(pos+bias-area*.5).clamp(Vector2.ZERO,world_size-area)
	var best:=Vector2.ZERO
	var space:=-INF
	for i in 32:
		var at:=corner+Vector2(rng.randf_range(SPAWN_MARGIN.x,area.x-SPAWN_MARGIN.x),
			rng.randf_range(SPAWN_MARGIN.y,area.y-SPAWN_MARGIN.y))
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
	return corner+Vector2(SPAWN_MARGIN.x if pos.x>corner.x+area.x*.5 else area.x-SPAWN_MARGIN.x,
		SPAWN_MARGIN.y if pos.y>corner.y+area.y*.5 else area.y-SPAWN_MARGIN.y)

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
	var darts:=true
	var tanks:=true
	var guns:=true
	if not classic and tier<2:
		if level==SYNTH:
			# Count arrivals so a fast clear still introduces each threat.
			darts=wave>0 or serial>=8
			tanks=wave>0
			guns=wave>0 and serial>=12
		else: # Trance still introduces its flanker first.
			darts=seconds>=10.
			tanks=seconds>=6.
			guns=seconds>=22.
	if odd_time and serial%6==0:
		# Replace the gunner slot. Give the player a return to 7/8 after a kill.
		if bar_length==SEVEN and next_bar_length()==SEVEN:
			kind="shifter"
			for other in incoming:
				if other.kind=="shifter": kind="bug"
	elif guns and serial%6==0: kind="gun"
	elif tanks and serial%5==0: kind="tank"
	elif darts and serial%4==0: kind="dart"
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
	odd_time=false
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
	arrangement=Mix.FULL

func room_mix() -> int:
	if boss: return Mix.FULL if level==SYNTH or raging() else Mix.TEXTURE
	# Keep a minimum arrangement even when the player clears the arena.
	if odd_time: return mini(Mix.FULL,Mix.DRUMS+bar_number/4)
	if wave>=2: return Mix.FULL
	if wave==1 and set_count()==2:
		if level!=SYNTH or 4*xp>=3*xp_goal(): return Mix.FULL
	return Mix.DRUMS+wave+int(2*xp>=xp_goal())

func mix_limit() -> int:
	if odd_time or wave>=2: return Mix.FULL
	if level==SYNTH:
		# A fast Quick Start clear can cross into set two during the intro.
		# Count the opening drums on the song clock and the next phrases
		# in combat time so a long draft can't rush the pad or melody.
		if song_frame<4*BAR: return Mix.DRUMS
		if wave==0 or frame<3*BAR: return Mix.BASS
		if not classic or frame<6*BAR: return Mix.TEXTURE
		return Mix.FULL
	if wave==0:
		var bars:=frame/BAR
		return Mix.DRUMS+int(bars>=2)+int(bars>=5)+int(bars>=10)
	return Mix.FULL

func advance_mix() -> void:
	# A kill still counts for this bar, even if the screen is empty on beat one.
	var intensity:=bar_threats+(kills-bar_start_kills)
	# A normal crowd grows with the track. Scale kills and projectiles with
	# it, including the lower thresholds used to release a layer.
	if level>SYNTH:
		intensity/=1.+.2*(level-1)+(.25 if classic else 0.)
	bar_threats=0.
	bar_start_kills=kills
	var base:=Mix.DRUMS+wave
	var rise:=base+int(intensity>=2)+int(intensity>=5)+int(intensity>=9)
	# Lower thresholds on the way down prevent oscillation at the boundary.
	var hold:=base+int(intensity>=1)+int(intensity>=3)+int(intensity>=6)
	var minimum:=room_mix()
	# Neither XP nor a burst of kills should bypass the opening phrases.
	var target:=mini(mix_limit(),maxi(minimum,rise))
	if wave>=2:
		arrangement=Mix.FULL
	elif arrangement<target:
		# Even a fast first clear gets a bar of bass before the next layer.
		arrangement=mini(Mix.FULL,arrangement+1)
	if arrangement>maxi(minimum,hold):
		quiet_bars+=1
		if quiet_bars>=2:
			arrangement-=1
			quiet_bars=0
	else:
		quiet_bars=0

func waiting_for_boss_music() -> bool:
	return boss!=null and song_frame<boss_downbeat

func boss_beat() -> void:
	arrangement=room_mix()
	var elapsed:=song_frame-boss_downbeat
	if elapsed==0: enemy_sound(boss,true)
	# Anchor later accents to the entrance, even on an odd-numbered bar.
	if level not in BOSS_LOOPS and elapsed%(2*BAR)==0: sound("boss_accent")

# The pulse loops also carry the scoring kick across choices and victory.
# Soundcheck displays a boss but always plays the normal track.
func baked_beat() -> bool:
	# Synth keeps its live sequencer for variable-length bars and solo kick.
	if level==SYNTH: return not odd_time and arrangement!=Mix.KICK
	return level in PULSE_LOOPS or (state=="play" and boss!=null and not waiting_for_boss_music() and level in BOSS_LOOPS)

func music_step() -> void:
	if state=="play" and not boss and step>0:
		# Average the threats over the actual bar, including shortened bars.
		# A volley can add pressure without a single burst dominating the mix.
		var threats:=mobs.size()+incoming.size()+.5*mini(8,bullets.size())
		bar_threats+=threats*STEP/(bar_length if odd_time else BAR)
	if not odd_time:
		if state=="play":
			if boss and step%4==0 and not waiting_for_boss_music():
				boss_beat()
			elif not boss and step%16==0:
				advance_mix()
		if not baked_beat(): synth_step(step,arrangement)
		return
	# Keep step absolute for fixed-length weapon loops.
	if bar_tick()==bar_length:
		bar_start=song_frame
		bar_number+=1
		bar_length=next_bar_length()
		if state=="play": advance_mix()
	var subdivision:=bar_tick()/STEP
	if subdivision==0: sound("one")
	# Use the synth's pickup instead of an extra kick in the long group.
	if subdivision>=bar_length/STEP-2: subdivision+=16-bar_length/STEP
	synth_step(bar_number*16+subdivision,arrangement)

func synth_step(index: int, mix: int) -> void:
	var subdivision:=index%16
	if mix==Mix.KICK:
		if subdivision%4==0: sound("kick")
		return
	if mix==Mix.DRUMS:
		# The quarter hits include the backbeat on two and four. Only the
		# last offbeat hat is free of the pitched bass sample.
		if subdivision%4==0: sound("beat0_0_%d"%subdivision)
		elif subdivision%4==2: sound("beat0_0_14")
		return
	var phrase:=(index>>5)%4
	if subdivision in [1,9]: return
	if subdivision==5 and mix<Mix.TEXTURE: return
	if subdivision in [3,7,11] and mix<Mix.FULL: return
	sound("beat%d_%d_%d"%[mix-Mix.BASS,phrase,subdivision])

func pace_room() -> void:
	spawn_in-=DT
	# Keep reinforcements and their arrival chimes on the song's sixteenths.
	if spawn_in>0.00001 or song_frame%STEP!=0: return
	var limit:=44
	var batch:=1
	if boss:
		spawn_in=2. if classic else 2.5
	elif classic and (level!=SYNTH or wave==0):
		# Even at peak density, leave one sixteenth between landing and the next cue.
		var opening:=.84 if level==SYNTH else .78
		spawn_in=maxf((ARRIVAL_TICKS+STEP)*DT,opening-.14*wave-seconds*.016)
	else:
		var tier:=pressure()
		var section:=mini(2,frame/(10*HZ))
		var spacing: Array=SPACING[tier]
		if odd_time:
			spacing=ODD_SPACING
		elif level==SYNTH:
			# Fast clears can advance the ramp at each third of the XP bar.
			section=maxi(section,3*xp/xp_goal())
			spacing=QUICK_REDLINE_SPACING if classic else SYNTH_SPACING[tier]
			# In Intake and Override the third and fourth arrivals come together.
			if tier<2 and serial%4==2: batch=2
		elif tier==3 and level in [TRANCE,DARK_BREAKBEAT]:
			# Save the fastest waves for four or more rounds.
			spacing=MID_TRACK_SPACING
		limit=CROWD_LIMIT[tier][section]
		spawn_in=spacing[section]*STEP*DT
	if not boss and level>SYNTH:
		var interval: int=PAIR_EVERY[level-1]
		if serial%(interval+1)==interval-1: batch=2
		limit=mini(44,limit+level-1)
	# A full room drops its next arrival. Never bank a backlog of enemies.
	for i in batch:
		if mobs.size()+incoming.size()>=limit: break
		spawn_random()

func within_reach(at: Vector2, radius: float) -> bool:
	# Sweep the whole movement segment so a fast cursor dash cannot skip a pickup.
	var nearest:=pos if old==pos else Geometry2D.get_closest_point_to_segment(at,old,pos)
	return at.distance_squared_to(nearest)<=radius*radius

func drop_sound(at: Vector2) -> void:
	if sound_rng.randf()>=SOUND_CHANCE: return
	# Leave the XP note visible and keep the label inside the stage.
	if not boss: at.x+=34. if at.x<world_size.x*.5 else -34.
	var margin:=Vector2(26,32)
	var keys:=SOUND_MODULES.keys()
	var key: String=keys[sound_rng.randi_range(0,keys.size()-1)]
	sound_drops.append(SoundDrop.new(at.clamp(margin,world_size-margin),frame,key))

func collect_sounds() -> void:
	var slot:=sound_slot()
	var collected: SoundDrop
	var pickups: Array[Dictionary]=[]
	for i in range(sound_drops.size()-1,-1,-1):
		var drop:=sound_drops[i]
		if frame>=drop.expires_at:
			sound_drops.remove_at(i)
			continue
		if not within_reach(drop.pos,SOUND_RADIUS): continue
		sound_drops.remove_at(i)
		# Copy once per sweep. Queued shots still refer to their original mix.
		if not collected: sound_modules[slot]=sound_modules.get(slot,{}).duplicate()
		var stack:=sound_modules[slot]
		stack[drop.module]=stack.get(drop.module,0)+1
		collected=drop
		pickups.append({"key":drop.module,"copies":stack[drop.module]})
		effect("ring",drop.pos,SOUND_MODULES[drop.module],34)
	if collected:
		sound_pickup_slot=slot
		sound_pickup_at=frame
		effect("sound_module",collected.pos,SOUND_MODULES[collected.module],{"slot":slot,"stack":sound_modules[slot],"pickups":pickups})

func collect_xp() -> void:
	var radius:=pickup_radius()
	for i in range(orbs.size()-1,-1,-1):
		var orb:=orbs[i]
		if frame>=orb.expires_at:
			orbs.remove_at(i)
			continue
		if not within_reach(orb.pos,radius): continue
		orbs.remove_at(i)
		xp+=1
		# Group a sweep without extending the cooldown on silent pickups.
		if frame-last_xp_tap>=QUARTER/2:
			last_xp_tap=frame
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
	sound_drops.clear()
	held=false
	state="complete"
	reward_left=SET_CLEAR_TICKS

func award_set() -> void:
	score+=1000
	hp=mini(hp+1,max_hp)
	state=set_reward()
	if state=="next":
		advance_room()
		return
	if state=="draft":
		draft()
		return
	reward_left=REWARD_TICKS

func draft(is_relic := false) -> void:
	state="draft"
	held=false
	relic=is_relic
	pick_delay=PICK_DELAY
	var pool: Array[String]=[]
	var upgrades: Array[String]=[]
	for key in catalog.mods:
		if rush and key in ["pickup","sustain"]: continue
		if catalog.mods[key].relic!=relic: continue
		if key not in build: pool.append(key)
		elif not relic and tier(key)<MAX_TIER: upgrades.append(key)
	# With only seven campaign picks, reserve a slot for improving an item
	# whenever possible. Keep the other two slots open for new abilities.
	deal_cards(pool,rng,3 if upgrades.is_empty() else 2)
	while offers.size()<3 and not upgrades.is_empty():
		var key: String=upgrades.pop_at(rng.randi_range(0,upgrades.size()-1))
		offers.insert(rng.randi_range(0,offers.size()),key)

func deal_cards(pool: Array, random: RandomNumberGenerator, count:=3) -> void:
	offers.clear()
	while offers.size()<count and not pool.is_empty():
		offers.append(pool.pop_at(random.randi_range(0,pool.size()-1)))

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
	if modules.size()<Pulse.LIMIT:
		for i in 3: offers.append(pool.pop_at(deal.randi_range(0,pool.size()-1)))
	for option in Pulse.WEAPONS:
		if option!=weapon: offers.append(option)

func pass_module() -> void:
	if state=="module" and pick_delay==0: next_level()

func choose(index: int) -> void:
	if pick_delay>0 or index<0 or index>=choice_count(): return
	var key:=offers[index]
	if state=="module":
		if key in Pulse.WEAPONS:
			weapon=key
		else:
			if modules.size()>=Pulse.LIMIT or key in modules: return
			modules.append(key)
		next_level()
		sound("switch%d"%Pulse.WEAPONS.find(weapon))
		return
	if tier(key)>=(1 if relic else MAX_TIER): return
	build.append(key)
	if key=="armor":
		max_hp+=int(catalog.mods.armor.per_tier)
		hp=mini(hp+2,max_hp)
	if rush and not relic:
		draft(true)
	elif not relic:
		advance_room()
	elif has_module_reward():
		draft_modules()
	else:
		next_level()

func next_level() -> void:
	level+=1
	hp=max_hp
	if rush:
		capacity=mini(MAX_ROUNDS,capacity+1)
		enter_boss()
		return
	wave=0
	start_room(true)
	if track_chamber():
		sound("collect%d"%(capacity-1))

func hit(m: Actor, amount: float, echo: bool, impulse:=Vector2.ZERO) -> void:
	if m.hp<=0 or amount<=0: return
	m.hp-=amount
	# Decimal bonuses can leave a sliver of health on an exact lethal hit.
	if is_zero_approx(m.hp): m.hp=0.
	m.flash=PRISM_HIT_TIME if m==boss and level==TRANCE else .09
	effect("spark",m.pos,GOLD if m==boss else PINK,4)
	if m.hp>0: return
	kills+=1
	if not boss: orbs.append(XPOrb.new(m.pos,frame,ORB_LIFETIME+roundi(bonus("sustain")*HZ),world_size))
	if m.kind!="boss": drop_sound(m.pos)
	if echo: loops+=1
	streak=mini(8,streak+1) if chain>0 else 1
	chain=1.4
	var points:=(5000 if m==boss else (150 if echo else 100))*streak
	score+=points
	shake=maxf(shake,1.5)
	# Dead actors stop moving and may leave mobs before the renderer drains events.
	effect("mark",m.pos,PINK,{"actor":m,"impulse":impulse})

func blast(at: Vector2, radius: float, echo: bool, damage:=1.) -> void:
	effect("blast",at,GOLD,radius)
	effect("spark",at,GOLD,8)
	for m in mobs:
		if m.pos.distance_to(at)<radius+m.radius: hit(m,damage,echo,at.direction_to(m.pos))
	for i in range(bullets.size()-1,-1,-1):
		if bullets[i].pos.distance_to(at)<=radius: bullets.remove_at(i)

func hit_target(m: Actor, damage: float, strike_data: Pulse.Strike, axis: Vector2) -> void:
	var echo:=strike_data.echo
	if strike_data.pluck: damage*=RHYTHM_GAIN
	if m.kind=="tank" and strike_data.breaks_armour and not strike_data.touched.has(m):
		damage+=RHYTHM_GAIN
		effect("ring",m.pos,GOLD,30.)
	if m==boss and level==SYNTH: damage=encounter.conductor_damage(damage)
	hit(m,damage,echo,axis)
	# One roll per enemy across the entire strike, including both Fracture rays.
	if strike_data.touched.has(m): return
	strike_data.touched[m]=true
	if "tap" in build and hp<max_hp:
		if heal_rng.randi_range(1,1000)<=roundi(10*bonus("tap")):
			hp+=1
			sound("tap")
			effect("heal",pos,MINT)
	if "arc" in build:
		for other in mobs:
			if other!=m and other.hp>0 and m.pos.distance_to(other.pos)<130:
				sound("arc")
				effect("chain",m.pos,VIOLET,other.pos)
				hit(other,1,echo,m.pos.direction_to(other.pos))
				break

func shielding() -> bool:
	return shield!=null and shield.hp>0 and song_frame%BAR<3*QUARTER

func boosted(m: Actor) -> bool:
	return amplifier!=null and amplifier.hp>0 and song_frame%BAR<2*QUARTER and m.kind in HEALTH and m.pos.distance_squared_to(amplifier.pos)<BOOST_RANGE*BOOST_RANGE

func crossfire(l: Trail, shot: Pulse.Strike, a: Vector2, b: Vector2) -> void:
	for other in trails:
		if other==l or other.slot in shot.crossings: continue
		if other.orbit:
			var o:=other.orbit
			if o.elapsed<o.arrival: continue
			# Test from the outside, including a disc leaving a second groove.
			var start:=a if a.distance_squared_to(o.center)>b.distance_squared_to(o.center) else b
			var end:=b if start==a else a
			var t:=Geometry2D.segment_intersects_circle(start,end,o.center,o.radius)
			if t>=0.:
				shot.crossings[other.slot]=true
				sound("cross")
				blast(start.lerp(end,t),47,true)
			continue
		for end in other.ends:
			var pt: Variant=Geometry2D.segment_intersects_segment(a,b,other.origin,end)
			if pt==null or pt==l.origin or pt==other.origin or pt==end: continue
			shot.crossings[other.slot]=true
			sound("cross")
			blast(pt,47,true)
			break

func sweep(l: Trail, shot: Pulse.Strike, opening: bool, side:=false) -> void:
	var hits: Dictionary={}
	var width:=l.radius if side else shot.radius
	var live:=shielding()
	var front:=shield.pos+shield.facing*SHIELD_DEPTH if live else Vector2.ZERO
	var arm:=shield.facing.orthogonal()*SHIELD_SPAN if live else Vector2.ZERO
	var crossed:=not side and shot.echo and "cross" in build
	# Resolve all lanes against the same living crowd before paying out damage.
	for i in l.ends.size():
		var a:=l.origin
		var b:=l.ends[i]
		var blocked:=false
		if live and (a-front).dot(shield.facing)>0.:
			var contact: Variant=Geometry2D.segment_intersects_segment(a,b,front-arm,front+arm)
			if contact!=null:
				b=contact
				blocked=true
		var first: Actor
		var nearest:=INF
		var impact:=b
		for m in mobs:
			if m.hp<=0 or (blocked and (m.pos-front).dot(shield.facing)<0.): continue
			var point:=Geometry2D.get_closest_point_to_segment(m.pos,a,b)
			var radius:=m.radius+width
			if m.pos.distance_squared_to(point)>radius*radius: continue
			if l.pattern.piercing:
				if not hits.has(m): hits[m]=i
			elif a.distance_squared_to(point)<nearest:
				first=m
				nearest=a.distance_squared_to(point)
				impact=point
		if first:
			if not hits.has(first): hits[first]=i
			if l.pattern.damage>1: effect("impact",impact,GOLD,width)
		elif blocked: effect("spark",b,ICE,5)
		l.impacts[i]=impact
		# Only a manual, on-beat cut can parry, and only along the actual
		# stroke. A shield or the first target can shorten that stroke.
		if opening and not shot.echo and l.synced and l.pattern.blade!="":
			for j in range(bullets.size()-1,-1,-1):
				var at:=bullets[j].pos
				var closest:=Geometry2D.get_closest_point_to_segment(at,a,impact)
				if closest.distance_to(at)>(width+8.)*RHYTHM_GAIN: continue
				bullets.remove_at(j)
				effect("spark",at,l.pattern.tint,5)
		if crossed: crossfire(l,shot,a,impact)
	# Fracture is independent of Rattle's two lighter follow-ups.
	var amount:=shot.damage if opening else (1. if side else Pulse.RATTLE_FOLLOWUP)
	for m: Actor in hits:
		if m.hp<=0: continue
		var lane: int=hits[m]
		var close:=opening and l.pattern.point_blank and l.origin.distance_to(m.pos)<=Pulse.CLOSE_RANGE
		hit_target(m,amount+int(close),shot,l.origin.direction_to(l.ends[lane]))

func advance_orbit(l: Trail) -> void:
	var o:=l.orbit
	var pattern:=l.pattern
	var cycle:=period()*STEP
	o.advance(l.origin,cycle*(2 if pattern.damage>1 else 1))
	if o.elapsed<o.arrival: return
	var live:=shielding()
	var front:=shield.pos+shield.facing*SHIELD_DEPTH if live else Vector2.ZERO
	var arm:=shield.facing.orthogonal()*SHIELD_SPAN if live else Vector2.ZERO
	var crossed:=l.record_strike.echo and "cross" in build
	for i in o.points.size():
		var a:=o.previous[i]
		var b:=o.points[i]
		if crossed: crossfire(l,l.record_strike,a,b)
		if frame<o.ready[i]: continue
		# The launch is just placement. Start cutting at the spindle, then
		# sweep the disc's actual path rather than testing the whole circle.
		if o.elapsed==o.arrival: a=b
		for m in mobs:
			if m.hp<=0: continue
			var radius:=m.radius+l.radius
			if m.pos.distance_squared_to(Geometry2D.get_closest_point_to_segment(m.pos,a,b))>radius*radius: continue
			if live and (a-front).dot(shield.facing)>=0. and (m.pos-front).dot(shield.facing)<0.:
				if Geometry2D.segment_intersects_segment(a,m.pos,front-arm,front+arm)!=null: continue
			# Separate cuts by a quarter cycle, even when the discs overlap.
			var amount:=o.damage_for(m,i,l.record_strike.damage,cycle/4)
			if amount==0: continue
			hit_target(m,amount,l.record_strike,a.direction_to(b) if a!=b else l.axis)
			if not pattern.piercing:
				o.ready[i]=frame+STEP
				break

func advance_bursts(l: Trail) -> void:
	# A pluck can overlap the tail of a burst or precede the next loop by an eighth.
	for shot in l.bursts:
		shot.age+=1
		if shot.age%STEP==0:
			l.flash=.18
			sweep(l,shot,false)
			effect("rattle",l.origin,l.pattern.tint,{"slot":l.slot,"stack":sound_modules.get(l.slot,{}),"blade":l.pattern.blade})
	while not l.bursts.is_empty() and l.bursts[0].age>=(l.pattern.waves-1)*STEP:
		l.bursts.pop_front()

func shot_radius(pattern: Pulse, radius:=BASE_RADIUS) -> float:
	if pattern.groove>0.: radius+=pattern.disc_radius-BASE_RADIUS
	return radius+pattern.width_bonus

func strike(l: Trail, echo: bool, automatic:=false, pluck:=false) -> void:
	var lead:=not echo and "lead" in build and trails.size()==1
	var extra:=echo and not pluck and "double" in build and posmod(step-l.beat,base_loop_steps())==period()
	var boost:=not echo and charged()
	var radius:=BASE_RADIUS+(bonus("heavy","radius_per_tier") if echo else bonus("bore"))
	if l.offbeat: radius+=OFFBEAT_WIDTH
	l.radius=shot_radius(l.pattern,radius)
	if not pluck: l.last_strike=frame
	l.plucked=pluck
	# Plucks multiply the whole hit, including the original kick. Count its gain once.
	var accent:=1. if pluck else RHYTHM_GAIN
	var shot:=Pulse.Strike.new(echo,l.pattern.damage+accent*(int(l.synced)+int(boost)))
	shot.pluck=pluck
	shot.radius=l.radius
	# Score the launch once, including records that reach the target later.
	shot.breaks_armour=(pluck or l.synced) and tank_open(song_frame if echo and not pluck else nearest_beat())
	if echo: shot.damage+=l.pattern.loop_bonus+bonus("heavy")
	if lead: shot.damage+=bonus("lead")
	if automatic: shot.damage+=bonus("auto")
	l.impacts=l.ends.duplicate()
	l.flash=.18
	var source:=l.origin
	if l.orbit:
		l.orbit.refresh()
		l.record_strike=shot
		l.impacts.append(l.orbit.center)
		if echo: source=l.orbit.points[0]
	else:
		sweep(l,shot,true)
		if l.pattern.waves>1: l.bursts.append(shot)
	effect("muzzle",source,l.pattern.tint,{"tips":l.impacts,"echo":echo,"kind":l.pattern.sample_index,
		"stack":sound_modules.get(l.slot,{}),"blade":l.pattern.blade,"pluck":pluck,
		"perfect":l.synced,"slot":l.slot,"voices":l.pattern.voices,"lead":lead,"extra":extra,"charged":boost,"disc":l.orbit!=null,"axis":l.axis})
	if echo and "spread" in build:
		for a in [-SIDE_ANGLE,SIDE_ANGLE]:
			var side:=Trail.new(source,l.axis.rotated(a),0,0,["rail"],false,false,world_size)
			side.impacts=side.ends.duplicate()
			sweep(side,shot,false,true)
			effect("beam",source,l.pattern.tint,side.impacts[0])

func fire(manual:=true) -> void:
	if state!="play" or dash_left>0 or recoil>0: return
	var slot:=next_slot()
	if slot<0:
		if dry<=0: sound("empty")
		dry=.9
		return
	if aim.distance_to(pos)<1: return
	var beat:=nearest_beat()
	var synced:=manual and shot_accent_ready() and on_beat(beat) and last_perfect!=beat
	var between:=offbeat_tick() if manual and not synced else -1
	var placement:=beat if synced else (between if between>=0 else song_frame)
	var l:=Trail.new(pos,aim-pos,slot,placement/STEP%16,chamber_modules(slot),synced,focused,world_size,weapon)
	l.offbeat=between>=0
	trails.append(l)
	chamber_cursor=(slot+1)%capacity
	loop_cursor=slot
	recoil=l.pattern.delay
	if weapon!="pulse": recoil*=1.-bonus("stable","melee_per_tier")/100.
	var kick:=l.pattern.kick
	velocity=(velocity-pos.direction_to(aim)*kick*(.4 if focused else 1.)*(1.-bonus("stable")/100.)).limit_length(MAX_SPEED)
	strike(l,false,not manual)
	shake=maxf(shake,1.8)
	if manual:
		last_manual=frame
		attempts+=1
	if synced:
		var downbeat:=on_downbeat()
		var bonus_damage:=RHYTHM_GAIN*(2 if charged() else 1)
		var label:=("DOWNBEAT" if downbeat else "KICK")+" +%.1f"%bonus_damage
		var tint:=GOLD if downbeat else ACID
		mark_rhythm(beat,Accent.SHOT,label,tint)
		perfects+=1
		last_perfect=beat
		sound("accent")
		effect("ring",pos,tint,51)
		if "drop" in build:
			sound("drop")
			blast(pos,95.*RHYTHM_GAIN,false,RHYTHM_GAIN)
	elif l.offbeat:
		last_offbeat=between
		offbeats+=1
		mark_rhythm(between,Accent.SHOT,"OFFBEAT WIDE",MINT)
		sound("offbeat")
		effect("ring",pos,MINT,46)
	charged_until=0.

func dash(target:=aim) -> void:
	if state!="play" or cooldown>0: return
	if dash_to_cursor: target=target.clamp(EDGE,world_size-EDGE)
	if pos.distance_to(target)<1: return
	velocity=Vector2.ZERO
	steer_dir=Vector2.ZERO
	turn_from=Vector2.ZERO
	snap_until=0
	reverse_until=0
	dash_dir=pos.direction_to(target)
	dash_left=minf(dash_range(),pos.distance_to(target))
	var beat:=nearest_beat()
	var timed_launch:=on_beat(beat) and claim_movement_beat(beat)
	cooldown=dash_cooldown(timed_launch)
	invulnerable=maxf(invulnerable,.27)
	dash_id+=1
	breakbeat=timed_launch and on_downbeat()
	if breakbeat:
		mark_rhythm(beat,Accent.BREAKBEAT,"BREAKBEAT",GOLD)
		sound("breakbeat")
	elif timed_launch:
		mark_rhythm(beat,Accent.DASH,"DASH %.2fs"%cooldown,MINT)
		effect("ring",pos,MINT,42)
	effect("launch",pos,GOLD if breakbeat else (MINT if timed_launch else ACID),dash_dir)
	sound("dash")
	for key in ["reach","stride","cut"]:
		if key in build: sound(key)

func check_snap() -> void:
	# Compare steering inputs so recoil and holding a reversal through the
	# window cannot trigger Snap. Keep the last direction while coasting.
	if velocity.is_zero_approx():
		steer_dir=moving
		turn_from=Vector2.ZERO
		return
	if moving==Vector2.ZERO or moving==steer_dir: return
	var sharp:=steer_dir!=Vector2.ZERO and moving.dot(steer_dir)<=0.
	var reverse:=moving.normalized().dot(steer_dir.normalized())<-.95
	# Allow 50 ms of key overlap when a right-angle turn passes through a diagonal.
	if frame-turn_at<=6 and turn_from!=Vector2.ZERO and moving.dot(turn_from)<=0.:
		sharp=true
		reverse=reverse or moving.normalized().dot(turn_from.normalized())<-.95
	turn_from=Vector2.ZERO if sharp else steer_dir
	turn_at=frame
	steer_dir=moving
	if not sharp: return
	var beat:=nearest_beat()
	if on_beat(beat) and claim_movement_beat(beat):
		var boost:=on_downbeat()
		if boost: snap_until=frame+SNAP_TICKS
		var tint:=GOLD if boost else ACID
		mark_rhythm(beat,Accent.TURN,"SNAP +%.1f%%"%((SNAP_SPEED-1.)*100.) if boost else "QUICK TURN",tint)
		effect("ring",pos,tint,34)
		velocity=moving.normalized()*minf(MAX_SPEED,velocity.length()*(SNAP_SPEED if boost else 1.))
	elif reverse:
		var eighth:=between_kicks()
		if eighth>=0 and claim_movement_beat(eighth):
			reverse_until=frame+STEP
			mark_rhythm(eighth,Accent.TURN,"REVERSE +%.0f%%"%((REVERSE_SPEED-1.)*100.),MINT)
			effect("ring",pos,MINT,34)
			velocity=moving.normalized()*minf(MAX_SPEED,velocity.length()*REVERSE_SPEED)

func steer() -> void:
	check_snap()
	var speed:=run_speed()
	if frame<snap_until: speed*=SNAP_SPEED
	elif frame<reverse_until: speed*=REVERSE_SPEED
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
	var dashing:=dash_left>0
	if dashing:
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
	pos=pos.clamp(EDGE,world_size-EDGE)
	# Shed only the component pressing into a wall, so strafing still works.
	if (pos.x<=EDGE.x and velocity.x<0) or (pos.x>=world_size.x-EDGE.x and velocity.x>0): velocity.x=0
	if (pos.y<=EDGE.y and velocity.y<0) or (pos.y>=world_size.y-EDGE.y and velocity.y>0): velocity.y=0
	if not dashing and old!=pos: check_pluck()

func pluck_available(l: Trail, beat: int) -> bool:
	# A note already striking on this kick can't be doubled by arriving early or late.
	return (l.synced or l.offbeat) and not l.plucked and beat!=last_pluck and posmod(beat/STEP-l.beat,period())!=0

func check_pluck() -> void:
	var beat:=nearest_beat()
	var playing:=moving!=Vector2.ZERO and on_beat(beat)
	for l in trails:
		if not (l.synced or l.offbeat): continue
		var distance:=pos.distance_squared_to(l.nearest(pos))
		if distance>PLUCK_CLEAR*PLUCK_CLEAR:
			l.cleared=true
		elif l.cleared and distance<=PLUCK_RADIUS*PLUCK_RADIUS:
			# Allow the hull to enter just before a kick, while still steering
			# towards the trail. Coasting, waiting on it or leaving won't play it.
			if old.distance_squared_to(l.nearest(old))<=distance:
				l.cleared=false
				continue
			if not playing or not pluck_available(l,beat): continue
			l.cleared=false
			last_pluck=beat
			plucks+=1
			strike(l,true,false,true)
			mark_rhythm(beat,Accent.PLUCK,"PLUCK +1 NOTE",MINT)
			effect("ring",pos,MINT,49)

func dash_contact() -> void:
	var reach:=15.*(1.+bonus("magnet")/100.)
	for i in range(trails.size()-1,-1,-1):
		var l:=trails[i]
		if pos.distance_to(l.nearest(pos))>reach: continue
		trails.remove_at(i)
		reclaims+=1
		dry=0
		# Judge the crossing, not the launch. Several trails grant one shot.
		var beat:=nearest_beat()
		if on_beat(beat):
			var end:=beat
			for pulse_index in charge_beats(): end=next_kick(end)
			var until:=beat_time(end)+BEAT_WINDOW
			if until>charged_until:
				charged_until=until
				recoil=0.
				mark_rhythm(beat,Accent.CHARGE,"CHARGE +%.1f"%RHYTHM_GAIN,GOLD)
				effect("ring",pos,GOLD,56)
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
				hit(m,bonus("cut"),false,dash_dir)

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

func radial_volley(count: int, speed: float) -> void:
	# Rotate the entire ring together so the gaps always stay dodgeable.
	var spacing:=TAU/count
	var angle:=encounter.rng.randf_range(0.,spacing)
	for i in count:
		projectile(boss,Vector2.from_angle(angle+spacing*i)*speed)

func fan(wings: int, aim_angle: float, speed: float, spread: float) -> void:
	var spacing:=spread*encounter.rng.randf_range(.8,1.2)
	for i in range(-wings,wings+1):
		projectile(boss,Vector2.from_angle(aim_angle+spacing*i)*speed)

func volley_ready(at: int) -> bool:
	if at<=song_offset: return false
	if level==DARK_BREAKBEAT: return at>=song_offset+BAR
	if level==DUB_TECHNO: return at>=BAR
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
	# Start at the entrance even when the campaign song is already in progress.
	var motion:=(float(frame)/QUARTER+.05*sin(TAU*song_frame/QUARTER))*PI*encounter.swing_sign
	var x:=encounter.path_center(self)
	match level:
		SYNTH: boss.pos=Vector2(x+sin(motion/8)*205,145-cos(motion/5)*42)
		TRANCE: encounter.prism(self,x)
		DARK_BREAKBEAT: boss.pos=Vector2(x+sin(motion/6)*187,147-34*cos(motion/2))
		DUB_TECHNO: boss.pos=boss.pos.move_toward(Vector2(x+sin(motion/5)*176,133+39*pow(sin(motion/2),2)),185.*DT)
		DUBSTEP: boss.pos=Vector2(x+sin(motion/8)*217,133+46*sin(motion/2))
		ORCHESTRA: boss.pos=boss.pos.move_toward(Vector2(x+sin(motion/7)*212,158-64*cos(motion/4)),185.*DT)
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
			radial_volley(16 if rage else 12,104 if rage else 86)
		TRANCE:
			radial_volley(4 if rage else 3,112 if rage else 94)
		DARK_BREAKBEAT:
			fan(2 if rage else 1,aim_angle,126,.27)
		DUB_TECHNO:
			if phase==2*QUARTER:
				# Catch a continuous strafe, but leave room to reverse or brake.
				var lead:=boss.pos.angle_to_point(pos+(velocity*encounter.rng.randf_range(.35,.8)).limit_length(145.))
				fan(2 if rage else 1,lead,236,.34)
			else:
				radial_volley(7 if rage else 6,175 if rage else 152)
		DUBSTEP:
			if phase==2*QUARTER: radial_volley(14 if rage else 11,83)
			else: fan(1,aim_angle,144,.28)
		ORCHESTRA:
			if phase%(2*QUARTER)==0: radial_volley(8 if rage else 6,103)
			elif not encounter.reflections.is_empty():
				# Split the usual three-shot fan across the three cores.
				projectile(boss,Vector2.from_angle(aim_angle)*138.)
				for at in encounter.reflections:
					if at.distance_to(pos)>64.: projectile_at(at,at.direction_to(pos)*138.)
			else: fan(1,aim_angle,138,.32)

# A brief push followed by a slower glide. Subtract the pulse's average
# over the cycle so changing its width doesn't change distance travelled.
func pulse(tick: int, cycle: int, width: int) -> float:
	return 1.-smoothstep(0.,width,tick%cycle)-float(width+1)/(2*cycle)

# Small track accents layered over each enemy's own rhythm.
func groove() -> float:
	match level:
		TRANCE: return -.16*cos(TAU*song_frame/QUARTER)
		DARK_BREAKBEAT: return .4*(1.-smoothstep(0.,.32,volley_phase()))-.05
		DUB_TECHNO: return .72*(1.-smoothstep(0.,.36,volley_phase()))
		DUBSTEP: return .04+.95*pulse(song_frame+2*QUARTER,BAR,47)
		ORCHESTRA: return .06+.17*cos(TAU*song_frame/BAR)
	return 0.

func flank(m: Actor, stride: float) -> Vector2:
	var offset:=pos-m.pos
	if m.fire_at==0 and song_frame%BAR==2*QUARTER and offset.length()<245.:
		m.fire_at=song_frame+2*QUARTER
		var predicted:=pos+velocity.limit_length(RUN_SPEED)*.35
		m.target=(predicted+m.pos.direction_to(predicted)*100.).clamp(EDGE,world_size-EDGE)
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
	var phase:=bar_tick()
	for m in mobs:
		match m.kind:
			"boss": continue # Cued by the actual volley, including triplets.
			"shifter":
				if phase!=0: continue
			"tank","shield","flanker":
				if phase%(2*QUARTER)!=0: continue
			"dart":
				if phase%(2*QUARTER)!=QUARTER: continue
			"amp":
				if phase>=2*QUARTER: continue
		enemy_sound(m)

func enemies() -> void:
	var base:=1.+groove()
	var drag:=1.-bonus("slow")/100.
	var stride:=base+.75*pulse(song_frame,QUARTER,23)
	var dart:=base+1.55*pulse(song_frame+QUARTER,2*QUARTER,17)
	var tank:=base+1.2*pulse(song_frame,2*QUARTER,39)
	if odd_time:
		var phase:=bar_tick()
		stride=base+.75*pulse(song_frame-kick_start(),bar_length,23)
		dart=base+1.55*pulse(phase+bar_length-QUARTER,bar_length,17)
		tank=base+1.2*pulse(phase,2*QUARTER if bar_length==SEVEN else bar_length,39)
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
				"amp","shifter":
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
			m.vel*=drag
			m.pos+=m.vel*DT
			if m.kind!="flanker" or m.fire_at==0: separate(m)
			m.pos=m.pos.clamp(Vector2(7,7),world_size-Vector2(7,7))
		if d<m.radius+9 and invulnerable<=0:
			injure()
			if m!=boss: m.hp=0
	for i in range(mobs.size()-1,-1,-1):
		if mobs[i].hp<=0: mobs.remove_at(i)
	for i in range(bullets.size()-1,-1,-1):
		var s:=bullets[i]
		s.old=s.pos
		s.pos+=s.vel*DT
		# Sweep in ship space, including the final partial step of the dash.
		if breakbeat and Geometry2D.get_closest_point_to_segment(Vector2.ZERO,s.old-old,s.pos-pos).length_squared()<=BREAKBEAT_RADIUS*BREAKBEAT_RADIUS:
			effect("spark",s.pos,GOLD,6)
			bullets.remove_at(i)
		elif s.pos.distance_to(pos)<15:
			injure()
			bullets.remove_at(i)
		elif not Rect2(Vector2.ZERO,world_size).has_point(s.pos):
			bullets.remove_at(i)

func separate(m: Actor) -> void:
	for other in mobs:
		if other==m or other.hp<=0: continue
		var r:=m.radius+other.radius+2
		if m.pos.distance_squared_to(other.pos)<r*r:
			m.pos+=other.pos.direction_to(m.pos)*DT*49
	if "gravity" in build:
		for l in trails:
			if posmod(l.beat-step,period())>period()/4: continue
			var q:=l.nearest(m.pos)
			if q.distance_to(m.pos)<81: m.pos=m.pos.lerp(q,5*DT)

func resolve_completion() -> void:
	if odd_time:
		state="win"
	elif not boss:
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
	sound_drops.clear()
	if boss:
		boss.hp=0
		arrangement=Mix.DRUMS
		mobs.clear()
		incoming.clear()
		bullets.clear()
		warning=-1
	else:
		xp=xp_goal()
		orbs.clear()
	resolve_completion()
	if state=="intro": advance_room()

func in_intermission() -> bool:
	return state in ["burst","complete","draft","module","intro"] or (state=="win" and boss!=null)

func intermission() -> void:
	if track_complete(): return
	if state in ["intro","complete"]:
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
		# Leave the first beat to the record stop, then bring the drums back.
		if finale<=.5: arrangement=Mix.DRUMS
		if finale<=0:
			state="complete"

func tick() -> void:
	if state=="soundcheck":
		frame+=1
		if step!=frame/STEP:
			step=frame/STEP
			music_step()
		return
	if in_intermission():
		# The song keeps its phase while combat, pickups and the spawn clock rest.
		song_offset+=1
		intermission()
		# A timed reward can end exactly on a step in the new arrangement.
		if song_frame%STEP==0:
			if odd_time:
				if state!="win": music_step()
			elif not baked_beat() and arrangement>0:
				synth_step(song_frame/STEP,arrangement)
		return
	if state!="play": return
	if loop_test_beats:
		combat_ticks+=1
		if trails.size()==capacity: empty_rack_ticks+=1
	frame+=1
	# Open the core before any discs, burst tails or repeats on the downbeat.
	if boss and level==SYNTH and song_frame%BAR==0:
		encounter.full_damage_left=Encounter.GUARD_THRESHOLD
	# An exact eighth-note delay must unlock on tick 30, not tick 31.
	if recoil>0.:
		recoil-=DT
		if recoil<.000001: recoil=0.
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
		if l.record_strike: advance_orbit(l)
		if not l.bursts.is_empty(): advance_bursts(l)
	var next:=song_frame/STEP
	var new_step:=next!=step
	if new_step:
		step=next
		music_step()
		for l in trails:
			var until:=posmod(l.beat-step,period())
			if until==1 and "gravity" in build: sound("gravity")
			# Ignore the nearby grid line for early inputs. Rattle flashes
			# independently and must never cause a scheduled repeat to skip.
			if until==0 and frame-l.last_strike>2*STEP: strike(l,true)
	move()
	if held and "auto" in build: fire(false)
	pace_room()
	enemies()
	if dash_left<=0: breakbeat=false
	land_arrivals()
	if song_frame==kick_start(): enemy_beat()
	if boss and boss.hp<=0:
		state="burst"
		arrangement=0
		sound_drops.clear()
		finale=1
		shake=11
		warning=-1
		mobs.clear()
		incoming.clear()
		bullets.clear()
		effect("spark",boss.pos,ACID,90)
		sound("boss_out")
	elif hp<=0:
		state="lost"
		sound("end0")
	else:
		if not sound_drops.is_empty(): collect_sounds()
		if not boss: collect_xp()
