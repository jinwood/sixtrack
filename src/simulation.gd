extends RefCounted
## Pure fixed-step combat. The renderer only reads snapshots and drains events.
const HZ := 120
const DT := 1.0 / HZ
const SIZE := Vector2(800,425)
const CENTER := SIZE * 0.5
const ROOMS := ["INTAKE","OVERRIDE","FEEDBACK","REDLINE"]
enum { SYNTH=1, TRANCE, CHIP, METAL, DUBSTEP, ORCHESTRA }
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
const STATS := {"bug":[12,1,36],"dart":[9,1,83],"tank":[18,3,31],"gun":[14,2,35],"boss":[41,56,0]}
const QUARTER := 60
const STEP := 15
const BEAT_WINDOW := 0.085
const BAR := 4*QUARTER
const REWARD_TICKS := 3*QUARTER
const SET_CLEAR_TICKS := 2*QUARTER
const PICK_DELAY := QUARTER
const BEAT_START := 7*BAR
# Trance has four Standard sets. Later tracks spread their XP over just two.
const XP_BASE := [4,9,34,41,48,55]
const QUICK_TRANCE_XP := 24
const ORB_LIFETIME := 3*BAR
const PICKUP_RADIUS := 36.
const MINT := Color("60ffb1")
# Spawn spacing in eighth notes for 0–10s, 10–20s and the rest of the set.
const SPACING := [[8,7,5],[6,5,4],[5,4,3],[4,3,2]]
const CROWD_LIMIT := [[3,4,5],[5,7,9],[6,9,12],[9,14,19]]
const ICE := Color("58efff")
const ACID := Color("dcff43")
const GOLD := Color("ffb347")
const PINK := Color("ff4766")
const VIOLET := Color("b296ff")
const COLORS := [ICE,VIOLET,GOLD]

class XPOrb:
	var pos: Vector2
	var expires_at: int
	func _init(at: Vector2, frame: int) -> void:
		pos=at.clamp(Vector2(14,14),SIZE-Vector2(14,14))
		expires_at=frame+ORB_LIFETIME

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
	var clock := 1.5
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
	var slot: int
	var beat: int
	var ammo: int
	var synced: bool
	var flash := 0.0
	func _init(start: Vector2, direction: Vector2, index: int, pulse: int, kind := 0, boost := false) -> void:
		origin = start
		slot = index
		beat = pulse
		ammo = kind
		synced = boost
		var angles := [0.0,-0.28,0.28] if ammo == 1 else [0.0]
		for angle in angles:
			var v := direction.normalized().rotated(angle)
			var length := 245.0 if ammo == 1 else 1000.0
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
var events: Array[Dictionary] = []
var mobs: Array[Actor] = []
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
var selected := 0
var frame := 0
var step := -1
var seconds: float:
	get: return float(frame)/HZ
var pos := CENTER
var old := CENTER
var aim := Vector2(612,212)
var moving := Vector2.ZERO
var held := false
var recoil := 0.0
var dash_left := 0.0
var dash_dir := Vector2.ZERO
var cooldown := 0.0
var invulnerable := 0.0
var dash_id := 0
var dash_to_cursor := false
var dash_speed := 1020.
var shake := 0.0
var hurt := 0.0
var dry := 0.0
var boss: Actor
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

func available() -> int:
	if classic and level==1 and wave==0: return 2
	return mini(3,capacity)

func route() -> Array:
	return (QUICK_ROUTES if classic else STANDARD_ROUTES)[level-1]

func set_count() -> int:
	return route().size()-1

func room_index() -> int:
	return route()[wave]

func xp_goal() -> int:
	if classic and level==TRANCE: return QUICK_TRANCE_XP+wave
	return XP_BASE[level-1]+wave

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
	return "LEVEL %02d  /  "%level+("BOSS" if room_index()==BOSS else "SET %02d"%(wave+1))

func next_name() -> String:
	if relic: return "LEVEL %02d  /  %s"%[level+1,GENRES[level]]
	return set_title(route()[wave+1])

func timed() -> bool:
	return classic or level>1 or wave>0 or frame>=BEAT_START

func period() -> int:
	return 8 if "double" in build else 16

func select(index: int) -> void:
	if state!="play" or index<0 or index>=available() or selected==index:
		return
	selected=index
	sound("switch%d"%index)

func toggle_god_mode() -> void:
	god_mode=not god_mode
	if god_mode and state in ["play","paused","draft","reward","intro","burst","complete"]:
		test_run=true

func start(opening: String, seed_value: int) -> void:
	test_run=god_mode
	rng.seed=seed_value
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
	selected=0
	max_hp=5
	hp=5
	build.clear()
	start_room()

func start_room() -> void:
	state="play"
	offers.clear()
	relic=false
	reward_left=0
	pick_delay=0
	arrangement=0
	louder_beats=0
	quieter_beats=0
	frame=0
	step=-1
	serial=0
	streak=0
	chain=0
	last_perfect=-1
	spawn_in=1.3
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
	warning=-1
	events.clear()
	trails.clear()
	orbs.clear()
	xp=0
	last_pickup=-HZ
	mobs.clear()
	bullets.clear()
	boss=null
	pos=Vector2(397,268)
	if room_index()==BOSS:
		pos.y=340
		boss=spawn(Vector2(400,119),"boss")
		boss.hp=boss_health()
		spawn_in=2.9 if classic else 4.5
	elif level==1 and wave==0 and classic:
		trails.append(Trail.new(Vector2(117,307),Vector2(1,-.37),0,2))
		trails.append(Trail.new(Vector2(295,77),Vector2(.97,1),1,10,1))
		for at in [Vector2(145,110),Vector2(574,213),Vector2(678,309),Vector2(220,346),Vector2(489,53),Vector2(733,94)]:
			spawn(at,"bug")
	elif level==1 and wave==0:
		spawn_in=2.5
		spawn(Vector2(717,166),"bug")
	else:
		if not classic: spawn_in=2.
		for i in (5+wave if classic else 2+pressure()):
			spawn_random()
	old=pos

func pressure() -> int:
	return mini(3,room_index()+level-1)

func spawn(at: Vector2, kind: String) -> Actor:
	var m:=Actor.new(at,kind,STATS[kind])
	if kind=="bug": m.speed+=pressure()*7
	if kind=="dart": m.speed+=pressure()*6
	mobs.append(m)
	return m

func spawn_random() -> void:
	serial+=1
	var side:=rng.randi_range(0,3)
	var k:=rng.randf_range(.08,.92)
	var at:=Vector2(8 if side==0 else 792,425*k) if side<2 else Vector2(800*k,8 if side==2 else 417)
	if at.distance_to(pos)<168: at=SIZE-at
	var kind:="bug"
	var tier:=pressure()
	var advanced:=classic or tier>=2
	if tier>0 and serial%6==0 and (advanced or seconds>=16.): kind="gun"
	elif tier>0 and serial%5==0 and (advanced or seconds>=6.): kind="tank"
	elif serial%4==0 and (advanced or tier==1 or seconds>=23.): kind="dart"
	spawn(at,kind)
	effect("ring",at,PINK,29)

# Audition a complete mix without advancing combat or drawing from the run RNG.
func soundcheck(track: int) -> void:
	level=track
	wave=set_count()
	start_room()
	state="soundcheck"
	boss.pos=CENTER
	boss.old=CENTER
	pos=CENTER
	old=pos
	aim=CENTER+Vector2.RIGHT
	for kind in ["bug","dart","tank","bug","dart","gun"]: spawn(CENTER,kind)
	arrangement=4

func update_mix() -> void:
	var alive:=0
	for m in mobs:
		if m.hp>0: alive+=1
	var target:=int(alive>=1)+int(alive>=2)+int(alive>=4)+int(alive>=6)
	var minimum:=0
	if boss and boss.hp>0:
		minimum=4 if level!=SYNTH and raging() else 3
	if step==0:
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
	# All tracks share the opening synth sequence. Score adds the genre accents.
	var subdivision:=step%16
	var phrase:=(step>>5)%4
	if arrangement<=1:
		if subdivision%4==0: sound("kick")
		elif arrangement==1 and subdivision%8==2: sound("beat0_%d_%d"%[phrase,subdivision])
		return
	# The three denser patterns share the same bar and harmonic progression.
	if subdivision in [1,9]: return
	if subdivision==5 and arrangement<3: return
	if subdivision in [3,7,11] and arrangement<4: return
	sound("beat%d_%d_%d"%[arrangement-2,phrase,subdivision])

func pace_room() -> void:
	spawn_in-=DT
	if spawn_in>0.00001: return
	var limit:=44
	if boss:
		spawn_in=2.5 if classic else 3.
	elif classic:
		spawn_in=maxf(.29,1.04-.18*wave-seconds*.019)
	else:
		var section:=mini(2,int(frame/(10*HZ)))
		var tier:=pressure()
		limit=CROWD_LIMIT[tier][section]
		spawn_in=SPACING[tier][section]*.25
	# A full room drops its next arrival. Never bank a backlog of enemies.
	if mobs.size()<limit: spawn_random()

func collect_xp() -> void:
	# Sweep the whole movement segment so a fast cursor dash cannot skip an orb.
	for i in range(orbs.size()-1,-1,-1):
		var orb:=orbs[i]
		if frame>=orb.expires_at:
			orbs.remove_at(i)
			continue
		var nearest:=pos if old==pos else Geometry2D.get_closest_point_to_segment(orb.pos,old,pos)
		if orb.pos.distance_squared_to(nearest)>PICKUP_RADIUS*PICKUP_RADIUS: continue
		orbs.remove_at(i)
		xp+=1
		# Treat a sweep through several orbs as one tap.
		if frame-last_pickup>=QUARTER/2: sound("xp")
		last_pickup=frame
		effect("ring",orb.pos,MINT,23)
		if xp>=xp_goal():
			finish_set()
			return

func finish_set() -> void:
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
		if catalog.mods[key].relic==relic and not key in build:
			pool.append(key)
	# With seven basic picks and six cards, Reinforced is the one effect
	# that already stacks. Only bring it back as the pool runs down.
	if not relic and pool.size()<2 and "armor" in build:
		pool.append("armor")
	if not relic and build.is_empty():
		offers.append("auto")
		pool.erase("auto")
	while offers.size()<3 and not pool.is_empty():
		offers.append(pool.pop_at(rng.randi_range(0,pool.size()-1)))

func choose(index: int) -> void:
	if state!="draft" or pick_delay>0 or index<0 or index>=offers.size(): return
	var key:=offers[index]
	build.append(key)
	if key=="armor":
		max_hp+=2
		hp=mini(hp+3,max_hp)
	if relic:
		level+=1
		wave=0
	else:
		wave+=1
	start_room()

func hit(m: Actor, amount: int, echo: bool) -> void:
	if m.hp<=0: return
	m.hp-=amount
	m.flash=.09
	effect("spark",m.pos,GOLD if m==boss else PINK,4)
	if m.hp>0: return
	effect("spark",m.pos,PINK,16)
	effect("ring",m.pos,PINK,m.radius*2.1)
	sound("kill")
	kills+=1
	if not boss: orbs.append(XPOrb.new(m.pos,frame))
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

func hit_target(m: Actor, damage: int, echo: bool) -> void:
	hit(m,damage,echo)
	if "arc" in build:
		for other in mobs:
			if other!=m and other.hp>0 and m.pos.distance_to(other.pos)<130:
				effect("beam",m.pos,VIOLET,other.pos)
				hit(other,1,echo)
				break

func ray(l: Trail, echo: bool, extra := false) -> void:
	var heavy:=echo and "heavy" in build and not extra
	var amount:=(3 if l.ammo==2 else 1)+int(l.synced)+int(heavy)
	var first: Actor
	var distance:=INF
	for m in mobs:
		if m.hp<=0: continue
		var near:=l.nearest(m.pos)
		if m.pos.distance_to(near)>m.radius+(14 if heavy else 6): continue
		if l.ammo!=2:
			hit_target(m,amount,echo)
		elif near.distance_squared_to(l.origin)<distance:
			distance=near.distance_squared_to(l.origin)
			first=m
	if first:
		effect("beam",l.origin,GOLD,l.nearest(first.pos))
		hit_target(first,amount,echo)

func strike(l: Trail, echo: bool) -> void:
	l.flash=.18
	sound("shot%d%d%d"%[l.slot,l.ammo,int(echo)])
	effect("muzzle",l.origin,COLORS[l.ammo],{"tips":l.ends,"echo":echo,"kind":l.ammo,"perfect":l.synced})
	ray(l,echo)
	if not echo: return
	if "spread" in build:
		for a in [-.45,.45]:
			var side:=Trail.new(l.origin,(l.ends[0]-l.origin).rotated(a),0,0)
			ray(side,true,true)
			effect("beam",l.origin,COLORS[l.ammo],side.ends[0])
	if "cross" in build:
		for other in trails:
			if l==other: continue
			for a in l.ends:
				for b in other.ends:
					var pt: Variant=Geometry2D.segment_intersects_segment(l.origin,a,other.origin,b)
					if pt!=null and pt!=l.origin and pt!=other.origin and pt!=a and pt!=b:
						blast(pt,47,true)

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
	var heard:=seconds-offset_ms*.001
	var beat:=roundi(heard*2)
	var synced:=timed() and manual and absf(heard-beat*.5)<=BEAT_WINDOW and last_perfect!=beat
	var l:=Trail.new(pos,aim-pos,slot,posmod(beat*4,16) if synced else floori(frame/15.0)%16,selected,synced)
	trails.append(l)
	recoil=catalog.ammo[selected].delay
	strike(l,false)
	shake=maxf(shake,1.8)
	if manual and timed(): attempts+=1
	if synced:
		perfects+=1
		last_perfect=beat
		sound("accent")
		effect("ring",pos,ACID,39)
		if "drop" in build: blast(pos,95,false)

func dash(target:=aim) -> void:
	if state!="play" or cooldown>0: return
	if dash_to_cursor: target=target.clamp(Vector2(17,17),SIZE-Vector2(17,17))
	if pos.distance_to(target)<1: return
	dash_dir=pos.direction_to(target)
	var reach:=208. if "stride" in build else 173.
	dash_left=pos.distance_to(target) if dash_to_cursor else minf(reach,pos.distance_to(target))
	# Bound travel time even for a cross-arena dash. Sample the swept path below.
	dash_speed=1020.
	if dash_to_cursor:
		dash_speed*=maxf(1.,dash_left/173.)
		if "stride" in build: dash_speed*=1.2
	cooldown=.31 if "cut" in build else .52
	invulnerable=maxf(invulnerable,.27)
	dash_id+=1
	effect("launch",pos,ACID,dash_dir)
	sound("dash")

func move() -> void:
	old=pos
	if dash_left>0:
		var d:=minf(dash_left,dash_speed*DT)
		dash_left-=d
		var samples:=ceili(d/(1020.*DT))
		for j in samples:
			pos+=dash_dir*(d/samples)
			dash_contact()
		effect("ghost",pos,ACID)
	else:
		pos+=moving.limit_length()*(256 if "stride" in build else 210)*DT
	pos=pos.clamp(Vector2(17,17),Vector2(783,408))

func dash_contact() -> void:
	for i in range(trails.size()-1,-1,-1):
		var l:=trails[i]
		if pos.distance_to(l.nearest(pos))>(30 if "magnet" in build else 15): continue
		trails.remove_at(i)
		reclaims+=1
		dry=0
		effect("recover",pos,COLORS[l.ammo],l)
		sound("collect%d"%l.slot)
		if "nova" in build: blast(pos,70,false)
	if "cut" in build:
		for m in mobs:
			if m.tag!=dash_id and m.pos.distance_to(pos)<m.radius+18:
				m.tag=dash_id
				hit(m,2,false)

func injure() -> void:
	if god_mode or invulnerable>0: return
	hp-=1
	invulnerable=1.14
	shake=6
	hurt=.32
	chain=0
	streak=0
	sound("hurt")
	effect("spark",pos,PINK,20)

func projectile(m: Actor, velocity: Vector2) -> void:
	var shot:=Actor.new(m.pos,"bullet",[5,1,0])
	shot.vel=velocity
	bullets.append(shot)

func volley(count: int, angle: float, speed: float, spacing:=0.) -> void:
	if spacing==0.: spacing=TAU/count
	for i in count:
		projectile(boss,Vector2.from_angle(angle+spacing*i)*speed)

func perform(new_step: bool) -> void:
	var beat:=seconds*2.
	var phase:=frame%BAR
	var rage:=raging()
	var aim_angle:=boss.pos.angle_to_point(pos)
	match level:
		SYNTH:
			boss.pos=Vector2(400+sin(seconds*.73)*205,145-cos(seconds*1.26)*42)
			if new_step and step%16==0 and step>0:
				volley(16 if rage else 12,seconds*.25,104 if rage else 86)
		TRANCE:
			boss.pos=Vector2(400+sin(beat*PI/8)*213,148-45*cos(beat*PI/4))
			if phase%QUARTER==QUARTER/2:
				volley(4 if rage else 3,beat*.41,112 if rage else 94)
		CHIP:
			boss.pos=Vector2(400+sin(beat*PI/6)*187,147-34*cos(beat*PI/2))
			# The chip riff and metal hits mark all three fan attacks.
			if frame>=BAR and phase in [0,100,180]:
				var wings:=2 if rage else 1
				volley(2*wings+1,aim_angle-wings*.27,126,.27)
		METAL:
			boss.pos=Vector2(400+sin(beat*PI/5)*176,133+39*pow(sin(beat*PI/2),2))
			if new_step and step>=16 and step%16 in [0,6,8,12]:
				volley(5 if rage else 4,floorf(step/2.)*.37,141 if rage else 117)
		DUBSTEP:
			boss.pos=Vector2(400+sin(beat*PI/8)*217,133+46*sin(beat*PI/2))
			if new_step and step%16==8:
				volley(14 if rage else 11,beat*.22,83)
			if new_step and step%16==14:
				volley(3,aim_angle-.28,144,.28)
		ORCHESTRA:
			boss.pos=Vector2(400+sin(beat*PI/7)*212,158-64*cos(beat*PI/4))
			if new_step and step>0:
				if step%16 in [0,8]:
					volley(8 if rage else 6,beat*.32,103)
				elif step%16 in [6,14]:
					volley(3,aim_angle-.32,138,.32)
	if not new_step: return
	if step%32==23:
		warning=pos.y
		sound("warn")
	if step%32==31 and warning>=0:
		if absf(pos.y-warning)<27: injure()
		effect("pulse",Vector2(0,warning),PINK)
		shake=4
		warning=-1

# Accents change the cadence of pursuit without changing collision sizes.
func groove() -> float:
	var beat:=float(frame%QUARTER)/QUARTER
	match level:
		TRANCE: return 1.-.54*cos(TAU*beat)
		CHIP: return 1.65 if beat>=2./3. else .7
		METAL: return 1.85 if step%16 in [0,2,3,6,8,9,10,12,14] else .25
		DUBSTEP: return 2.2 if step%16 in [8,9,10,11] else .65
		ORCHESTRA: return .7+float(frame%BAR)/BAR*.72
	return 1.

func enemies(new_step: bool) -> void:
	var stride:=groove()
	for m in mobs:
		if m.hp<=0: continue
		m.old=m.pos
		m.flash-=DT
		var d:=m.pos.distance_to(pos)
		if m==boss:
			perform(new_step)
		else:
			var speed:=m.speed
			if m.kind=="gun":
				speed=m.speed if d>230 else (-m.speed if d<140 else 0.0)
				m.clock-=DT
				if m.clock<=0:
					projectile(m,m.pos.direction_to(pos)*128)
					m.clock=2.35
			m.pos+=m.pos.direction_to(pos)*speed*stride*DT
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

func tick() -> void:
	if state=="soundcheck":
		frame+=1
		if step!=frame/STEP:
			step=frame/STEP
			music_step()
		return
	if state in ["reward","intro","complete"]:
		reward_left-=1
		if reward_left>0: return
		if state!="complete":
			wave+=1
			start_room()
		elif not boss:
			award_set()
		elif level==STANDARD_ROUTES.size():
			state="win"
		else:
			draft(true)
		return
	if state=="draft":
		pick_delay=maxi(0,pick_delay-1)
		return
	if state=="burst":
		finale-=DT
		shake=maxf(0,shake-18*DT)
		if finale<=0:
			state="complete"
			reward_left=REWARD_TICKS
			sound("end1")
		return
	if state!="play": return
	frame+=1
	recoil-=DT
	cooldown-=DT
	invulnerable-=DT
	hurt-=DT
	dry-=DT
	chain-=DT
	shake=maxf(0,shake-18*DT)
	for l in trails:
		l.flash=maxf(0,l.flash-DT)
	var next:=floori(frame/float(STEP))
	var new_step:=next!=step
	if new_step:
		step=next
		music_step()
		for l in trails:
			if (step-l.beat)%period()==0 and l.flash<.03: strike(l,true)
	move()
	if held and "auto" in build: fire(false)
	pace_room()
	enemies(new_step)
	if boss and boss.hp<=0:
		state="burst"
		finale=1
		shake=11
		warning=-1
		mobs.clear()
		bullets.clear()
		effect("spark",boss.pos,ACID,90)
		sound("hurt")
	elif hp<=0:
		state="lost"
		sound("end0")
	elif not boss:
		collect_xp()
