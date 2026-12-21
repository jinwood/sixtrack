extends RefCounted
## Everything a boss does. One instance per room. The song calls the cues, the
## room clock measures their duration, and the renderer reads the same geometry
## used for hits. Each boss has a section with its movement, attacks and shots.
## The Maestro borrows from the other five.
const Sim=preload("res://src/simulation.gd")
const SOLO_BARS:=2
const SPLIT_BARS:=5
const GUARD_THRESHOLD:=6.
const GUARDED_SCALE:=.25
var rng:=RandomNumberGenerator.new()
var swing_sign:=1.
var drift_from:=0.
var drift_to:=0.
var orbit_start:=0.
var orbit_direction:=1.
var full_damage_left:=GUARD_THRESHOLD
var reflections: Array[Vector2]=[]
var separation:=0.
var split_at:=-1
var lanes: Array[Rect2]=[]
var lane_hit:=-1
var charge_start:=Vector2.ZERO
var charge_end:=Vector2.ZERO
var overshoot:=0.
var teeth: Array[Vector2]=[]
var launch:=-1
var fire_until:=-1
var wave_center:=Vector2.ZERO
var wave_at:=-1
var wave_radius:=0.
var pulling:=false
var reverse_next_wave:=false
var double_wave:=false
const FIRE_RADIUS:=14.
const RING_WIDTH:=12.
const RING_GAP:=94.

func begin(seed_value: int) -> void:
	rng.seed=seed_value
	swing_sign=-1. if rng.randf()<.5 else 1.

func perform(g: Sim) -> void:
	# Start at the entrance even when the campaign song is already in progress.
	var motion:=(float(g.frame)/g.QUARTER+.05*sin(TAU*g.song_frame/g.QUARTER))*PI*swing_sign
	var x:=path_center(g)
	match g.level:
		g.SYNTH: conductor_move(g,x,motion)
		g.TRANCE: prism_move(g,x)
		g.DARK_BREAKBEAT: blue_note_move(g,x,motion)
		g.DUB_TECHNO: shredder_move(g,x,motion)
		g.DUBSTEP: aftershock_move(g,x,motion)
		g.ORCHESTRA: maestro_move(g,x,motion)
	if g.song_frame%g.QUARTER==0 and g.frame>=g.QUARTER:
		var beat:=g.song_frame/g.QUARTER
		match g.level:
			g.DARK_BREAKBEAT: blue_note_cue(g,beat)
			g.DUB_TECHNO: shredder_cue(g,beat)
			g.DUBSTEP: aftershock_cue(g,beat)
			g.ORCHESTRA: maestro_cue(g,beat)
	hazards(g)
	if g.level==g.SYNTH or (g.level==g.ORCHESTRA and g.frame>=g.QUARTER): mark_sweep(g)
	hit_sweep(g)
	volley(g)

# Shots land on the accents in Sim.VOLLEY_TICKS, matching each boss track.
func volley(g: Sim) -> void:
	var phase:=g.song_frame%g.BAR
	if phase not in g.VOLLEY_TICKS[g.level-1] or not g.volley_ready(g.song_frame): return
	g.enemy_sound(g.boss)
	var aim_angle:=g.boss.pos.angle_to_point(g.pos)
	if not teeth.is_empty() and g.frame==launch+g.SHRED_TICK:
		shred(g)
		return
	match g.level:
		g.SYNTH: conductor_fire(g)
		g.TRANCE: prism_fire(g)
		g.DARK_BREAKBEAT: blue_note_fire(g,aim_angle)
		g.DUB_TECHNO: shredder_fire(g,phase)
		g.DUBSTEP: aftershock_fire(g,phase,aim_angle)
		g.ORCHESTRA: maestro_fire(g,phase,aim_angle)

func radial_volley(g: Sim, count: int, speed: float) -> void:
	# Rotate the entire ring together so the gaps always stay dodgeable.
	var spacing:=TAU/count
	var angle:=rng.randf_range(0.,spacing)
	for i in count:
		g.projectile(g.boss,Vector2.from_angle(angle+spacing*i)*speed)

func fan(g: Sim, wings: int, aim_angle: float, speed: float, spread: float) -> void:
	var spacing:=spread*rng.randf_range(.8,1.2)
	for i in range(-wings,wings+1):
		g.projectile(g.boss,Vector2.from_angle(aim_angle+spacing*i)*speed)

# Shift the centre of the boss's path smoothly over each bar. Pick a
# destination once, so rendering and the number of ticks per beat don't matter.
func path_center(g: Sim) -> float:
	var tick: int=(g.frame-1)%g.BAR
	if tick==0:
		drift_from=drift_to
		drift_to=rng.randf_range(-96.,96.)
	return g.CENTER.x+lerpf(drift_from,drift_to,smoothstep(0.,g.BAR,tick+1))

# Run the marked attacks. Any boss can have several in flight.
func hazards(g: Sim) -> void:
	if lane_hit>=0:
		if g.frame==lane_hit:
			for lane in lanes:
				if lane.has_point(g.pos): g.injure()
		if g.frame>=lane_hit+g.STEP:
			lanes.clear()
			lane_hit=-1

	if launch>=0:
		if tracking(g):
			aim_charge(g)
		elif g.frame==launch-g.QUARTER:
			aim_charge(g)
			lock_teeth(g)
			if g.level==g.ORCHESTRA: g.sound("warn")
		var t:=clampf(float(g.frame-launch)/(g.QUARTER/2),0.,1.)
		g.boss.pos=charge_start.lerp(charge_end,t)
		if g.frame>=launch:
			var nearest:=Geometry2D.get_closest_point_to_segment(g.pos,charge_start,g.boss.pos)
			if nearest.distance_to(g.pos)<FIRE_RADIUS: g.injure()
		if g.frame>=fire_until: launch=-1

	if split_at>=0: maestro_split(g)

	if wave_at>=0:
		var age: int=g.frame-wave_at
		if age<=0:
			wave_center=g.boss.pos
			wave_radius=0.
		else:
			wave_radius=age*g.DT*268.
			var direction:=wave_center.direction_to(g.pos)
			if g.dash_left<=0 and age<=2*g.QUARTER:
				g.pos=(g.pos+direction*(-62. if pulling else 62.)*g.DT).clamp(g.EDGE,g.SIZE-g.EDGE)
			var distance:=wave_center.distance_to(g.pos)
			if absf(distance-wave_radius)<RING_WIDTH: g.injure()
			if double_wave and wave_radius>=RING_GAP and absf(distance-wave_radius+RING_GAP)<RING_WIDTH:
				g.injure()
			if age>=6*g.QUARTER: wave_at=-1

## The Conductor

func conductor_move(g: Sim, x: float, motion: float) -> void:
	g.boss.pos=Vector2(x+sin(motion/8)*205,145-cos(motion/5)*42)

func conductor_fire(g: Sim) -> void:
	radial_volley(g,16 if g.raging() else 12,104 if g.raging() else 86)

# The Conductor's loop carries Warm for the entire warning. The Maestro
# still uses the separate warning over Riot.
func mark_sweep(g: Sim) -> void:
	if g.song_frame%(2*g.BAR)!=2*g.BAR-g.WARNING_TICKS: return
	g.warning=g.pos.y
	if g.level==g.ORCHESTRA: g.sound("warn")

func hit_sweep(g: Sim) -> void:
	if g.song_frame%(2*g.BAR)!=0 or g.warning<0: return
	if absf(g.pos.y-g.warning)<27: g.injure()
	g.effect("pulse",Vector2(0,g.warning),g.PINK)
	g.shake=4
	g.warning=-1

func conductor_damage(amount: float) -> float:
	# Split the hit that raises the guard. A heavy hit and multiple lighter
	# hits with the same total damage should have the same result.
	var full:=minf(full_damage_left,amount)
	full_damage_left-=full
	return full+(amount-full)*GUARDED_SCALE

## Prism

func prism_move(g: Sim, center_x: float) -> void:
	# Even after a mid-bar campaign entry, show two full bars before splitting.
	var elapsed: int=g.frame-SOLO_BARS*g.BAR-posmod(-g.song_offset,g.BAR)
	var phase: int=elapsed%((SOLO_BARS+SPLIT_BARS)*g.BAR)
	var duration: int=SPLIT_BARS*g.BAR
	var solo:=Vector2(center_x+swing_sign*126*sin(g.seconds*PI/2.),151-32*cos(g.seconds*PI))
	if elapsed<0 or phase>=duration:
		separation=0.
		reflections.clear()
		g.boss.pos=solo
		return

	# Choose the orbit while all three cores coincide. Keep the real core
	# on that path until they merge, including across half health.
	if phase==0:
		orbit_start=rng.randf_range(0.,TAU)
		orbit_direction=-1. if rng.randf()<.5 else 1.
	separation=smoothstep(0.,2*g.QUARTER,mini(phase,duration-phase))
	reflections.resize(2)
	for i in 3:
		var angle:=orbit_start+TAU*(orbit_direction*phase/duration+i/3.)
		var orbit:=Vector2(g.CENTER.x+245*cos(angle),168+76*sin(angle))
		var at:=solo.lerp(orbit,separation)
		if i==0: g.boss.pos=at
		else: reflections[i-1]=at

func prism_fire(g: Sim) -> void:
	radial_volley(g,4 if g.raging() else 3,112 if g.raging() else 94)

## Blue Note

func blue_note_move(g: Sim, x: float, motion: float) -> void:
	g.boss.pos=Vector2(x+sin(motion/6)*187,147-34*cos(motion/2))

func blue_note_cue(g: Sim, beat: int) -> void:
	if beat%4==2: mark_lanes(g,g.raging() and beat%8==6)

func blue_note_fire(g: Sim, aim_angle: float) -> void:
	fan(g,2 if g.raging() else 1,aim_angle,126,.27)

func mark_lanes(g: Sim, horizontal: bool) -> void:
	lane_hit=g.frame+g.WARNING_TICKS
	var count:=5 if horizontal else 8
	var pitch: float=(g.SIZE.y if horizontal else g.SIZE.x)/count
	var selected:=floori((g.pos.y if horizontal else g.pos.x)/pitch)
	# Target the player and leave at least one clear lane on either side.
	var stride:=rng.randi_range(2,3)
	for i: int in [selected-stride,selected,selected+stride]:
		if i<0 or i>=count: continue
		var left:=pitch*(i+.12)
		var span:=pitch*.76
		lanes.append(Rect2(0,left,g.SIZE.x,span) if horizontal else Rect2(left,0,span,g.SIZE.y))
	# Blue Note's backing carries Glow. Only the Maestro needs separate lane cues.
	if g.level==g.ORCHESTRA: g.sound("warn")

## Shredder

func shredder_move(g: Sim, x: float, motion: float) -> void:
	g.boss.pos=g.boss.pos.move_toward(Vector2(x+sin(motion/5)*176,133+39*pow(sin(motion/2),2)),185.*g.DT)

func shredder_cue(g: Sim, beat: int) -> void:
	if beat%8==2 or (g.raging() and beat%8==6): mark_charge(g)

func shredder_fire(g: Sim, phase: int) -> void:
	if phase==2*g.QUARTER:
		# Catch a continuous strafe, but leave room to reverse or brake.
		var lead:=g.boss.pos.angle_to_point(g.pos+(g.velocity*rng.randf_range(.35,.8)).limit_length(145.))
		fan(g,2 if g.raging() else 1,lead,236,.34)
	else:
		radial_volley(g,7 if g.raging() else 6,175 if g.raging() else 152)

func mark_charge(g: Sim) -> void:
	launch=g.frame+2*g.QUARTER
	fire_until=launch+2*g.QUARTER
	overshoot=rng.randf_range(60.,140.)
	# Serrate covers Shredder's whole charge. The Maestro keeps the separate warning.
	if g.level==g.ORCHESTRA: g.sound("warn")

func tracking(g: Sim) -> bool:
	return launch-g.frame>g.QUARTER

func aim_charge(g: Sim) -> void:
	charge_start=g.boss.pos
	var through: Vector2=g.pos+charge_start.direction_to(g.pos)*overshoot
	charge_end=through.clamp(Vector2(45,45),g.SIZE-Vector2(45,45))

func lock_teeth(g: Sim) -> void:
	# Leave a gap at the landing point so the boss doesn't hide a shot.
	var distance:=charge_start.distance_to(charge_end)-68.
	var spacing:=64. if g.raging() else 84.
	if g.level==g.ORCHESTRA: spacing=104. # Leave room to dodge the Conductor's sweep.
	var along:=charge_start.direction_to(charge_end)
	while distance>=0.:
		teeth.append(charge_start+along*distance)
		distance-=spacing

func shred(g: Sim) -> void:
	var across:=charge_start.direction_to(charge_end).orthogonal()
	var speed:=248. if g.raging() else 224.
	var velocity:=across*(184. if g.level==g.ORCHESTRA else speed)
	for at in teeth:
		g.projectile_at(at,velocity)
		g.projectile_at(at,-velocity)
		g.effect("spark",at,g.GOLD,4)
	teeth.clear()

## Aftershock

func aftershock_move(g: Sim, x: float, motion: float) -> void:
	g.boss.pos=Vector2(x+sin(motion/8)*217,133+46*sin(motion/2))

func aftershock_cue(g: Sim, beat: int) -> void:
	if beat%8==0: mark_wave(g)

func aftershock_fire(g: Sim, phase: int, aim_angle: float) -> void:
	if phase==2*g.QUARTER: radial_volley(g,14 if g.raging() else 11,83)
	else: fan(g,1,aim_angle,144,.28)

func mark_wave(g: Sim) -> void:
	wave_at=g.frame+2*g.QUARTER
	wave_center=g.boss.pos
	# Each pair contains a push and a pull, in either order.
	pulling=not pulling if reverse_next_wave else rng.randf()<.5
	reverse_next_wave=not reverse_next_wave
	double_wave=g.raging() and g.level==g.DUBSTEP
	if g.level==g.ORCHESTRA: g.sound("warn")

## The Maestro

func maestro_move(g: Sim, x: float, motion: float) -> void:
	g.boss.pos=g.boss.pos.move_toward(Vector2(x+sin(motion/7)*212,158-64*cos(motion/4)),185.*g.DT)

func maestro_cue(g: Sim, beat: int) -> void:
	# Stagger impacts across two bars. The sweep on beat 8 uses the
	# Conductor's existing clock, just after the trail fires on beat 7½.
	var fraction: float=float(g.boss.hp)/g.boss_health()
	match beat%8:
		1:
			split_at=g.frame
			if fraction<=.34: mark_wave(g)
		2: mark_lanes(g,beat%16==10)
		4:
			if fraction<=.67: mark_charge(g)

func maestro_split(g: Sim) -> void:
	var age: int=g.frame-split_at
	if age>=g.BAR:
		split_at=-1
		separation=0.
		reflections.clear()
		return
	# The centre stays vulnerable as the two flankers spread and return.
	separation=smoothstep(0.,g.QUARTER,mini(age,g.BAR-age))
	reflections.resize(2)
	for i in 2:
		var offset:=Vector2(-155. if i==0 else 155.,-54.)
		var target: Vector2=(g.boss.pos+offset).clamp(Vector2(57,57),g.SIZE-Vector2(57,57))
		reflections[i]=g.boss.pos.lerp(target,separation)

func maestro_fire(g: Sim, phase: int, aim_angle: float) -> void:
	if phase%(2*g.QUARTER)==0: radial_volley(g,8 if g.raging() else 6,103)
	elif not reflections.is_empty():
		# Split the usual three-shot fan across the three cores.
		g.projectile(g.boss,Vector2.from_angle(aim_angle)*138.)
		for at in reflections:
			if at.distance_to(g.pos)>64.: g.projectile_at(at,at.direction_to(g.pos)*138.)
	else: fan(g,1,aim_angle,138,.32)
