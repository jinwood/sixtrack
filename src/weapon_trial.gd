extends "res://src/simulation.gd"
## One reproducible firing range trial. Keep combat and the beat clock in
## Simulation. Only replace the room, target behaviour and pilot inputs.
const CONDUCTOR:=3
const STAGES:=["Early","Mid","Late","Boss"]
const TRACKS:=[SYNTH,DARK_BREAKBEAT,ORCHESTRA,SYNTH]
const ROUNDS:=[SYNTH,DARK_BREAKBEAT,ORCHESTRA,MAX_ROUNDS]
const RADII:=[66.,105.,144.]
const RINGS:=[[4,4,0],[6,6,4],[8,8,8]]
const TYPES:=["bug","dart","bug","tank","bug","gun","dart","tank"]
const TIMEOUT:=90*HZ

var total:=0
var health_pool:=0
var shots:=0
var reloads:=0
var reload_at:=-1
var hits_taken:=0
var empty_ticks:=0
var rapid:=false
enum Rules { LIVE, CHAMBERS, LEGACY }
var rules:=Rules.LIVE
var patterns: Array[Pulse]=[]

# Keep the two older comparisons confined to the lab.
func chamber_modules(slot: int) -> Array:
	if rules==Rules.CHAMBERS:
		return [modules[slot]] if slot>=0 and slot<modules.size() else []
	return super.chamber_modules(slot)

func base_loop_steps() -> int:
	return 2*QUARTER/STEP if rules==Rules.LEGACY else super.base_loop_steps()

func offbeat_tick() -> int:
	return -1 if rules==Rules.LEGACY else super.offbeat_tick()

func enemy_health(kind: String) -> int:
	return super.enemy_health(kind)+int(rules==Rules.LEGACY and kind=="bug" and level>=DARK_BREAKBEAT)

func _init(stage: int, chips: Array, focus:=false, fast:=false, ruleset:=Rules.LIVE) -> void:
	rapid=fast
	rules=ruleset
	capacity=[2,5,6,MAX_ROUNDS][stage] if rules==Rules.LEGACY else ROUNDS[stage]
	modules.assign(chips)
	for i in capacity: patterns.append(Pulse.new(chamber_modules(i),focus))
	if stage==CONDUCTOR:
		start_rush(TRACKS[stage],chips,ROUNDS[stage],12)
		focused=focus
		total=1
		health_pool=boss_health()
		aim=boss.pos
		return
	state="play"
	test_run=true
	open_stage=false
	level=TRACKS[stage]
	wave=1 # Beat scoring enabled, including on Synth.
	pos=CENTER
	old=pos
	focused=focus
	for ring in RADII.size():
		var count: int=RINGS[stage][ring]
		for i in count:
			# Alternate aligned lanes and gaps so penetration and spread
			# both have opportunities, even in the smallest formation.
			var stagger:=.38 if ring==1 and i%2==1 else 0.
			var angle:=TAU*(i+stagger)/count-PI/2.
			if ring==2: angle+=.24
			var at: Vector2=CENTER+Vector2.from_angle(angle)*RADII[ring]
			var m:=spawn(at,TYPES[(i+3*ring)%TYPES.size()])
			health_pool+=int(m.hp)
	total=mobs.size()
	aim=mobs[0].pos

func pace_room() -> void:
	pass

func drop_sound(_at: Vector2) -> void:
	pass

func collect_xp() -> void:
	orbs.clear()

func enemies() -> void:
	if boss:
		super.enemies()
		return
	for i in range(mobs.size()-1,-1,-1):
		if mobs[i].hp<=0: mobs.remove_at(i)
		else: mobs[i].flash-=DT

func move() -> void:
	if boss:
		super.move()
		return
	velocity=Vector2.ZERO

func done() -> bool:
	return kills==total or frame>=TIMEOUT

func chase() -> void:
	# Push into close range even under fire. A full rack must be reclaimed
	# through a real dash, including its travel time, cooldown and beat charge.
	moving=pos.direction_to(boss.pos)
	if trails.size()<capacity or cooldown>0.: return
	var nearest:=INF
	var target:=boss.pos
	for trail in trails:
		var point:=trail.nearest(pos)
		var distance:=point.distance_to(pos)
		if distance>1. and distance<nearest:
			nearest=distance
			target=point
	dash(target)

func trigger() -> void:
	if boss:
		chase()
		if dash_left>0. or trails.size()>=capacity: return
	if reload_at>=0:
		if frame<reload_at: return
		# Let even the last round repeat once before clearing the rack.
		trails.clear()
		reload_at=-1
		reloads+=1
	if recoil>0. or (not rapid and frame%(QUARTER/2)!=0): return
	var pattern:=patterns[next_slot()]
	if boss and pos.distance_to(boss.pos)>pattern.reach+boss.radius+shot_radius(pattern): return
	var nearest:=INF
	var target: Actor
	for m in mobs:
		var distance:=pos.distance_squared_to(m.pos)
		if m.hp>0 and distance<nearest:
			nearest=distance
			target=m
	if not target: return
	var axis:=pos.direction_to(target.pos)
	if pattern.groove>0.:
		# Place the near edge of the growing groove over the target.
		aim=target.pos+axis*pattern.groove*.5
	else:
		# Align a real branch with the target, including Fork's centre gap.
		var lane:=pattern.angles[0]
		for angle in pattern.angles:
			if absf(angle)<absf(lane): lane=angle
		aim=pos+(target.pos-pos).rotated(-lane)
	if pos.distance_to(aim)<1.: return
	fire()
	shots+=1
	if not boss and trails.size()==capacity: reload_at=frame+period()*STEP

func advance() -> void:
	if done(): return
	if frame==0: trigger()
	if not done():
		if trails.size()==capacity: empty_ticks+=1
		tick()
		# Count hits with the normal hurt cooldown. Let even a lethal run
		# finish so its damage output and the cost of chasing are both visible.
		if boss and hp<max_hp:
			hits_taken+=max_hp-hp
			hp=max_hp
		if not done(): trigger()
	events.clear()

func measure() -> int:
	while not done(): advance()
	return frame if kills==total else -1

static func loadouts(keys: Array) -> Array[Array]:
	var result: Array[Array]=[[]]
	for key in keys:
		for i in result.size():
			if result[i].size()<Pulse.LIMIT: result.append(result[i]+[key])
	return result
