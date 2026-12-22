extends RefCounted
## Resolve a round once. Its directions, range and payload survive every repeat.
const LIMIT := 3
const DISC_SPEED := 4200.
const MAX_PATHS := 6
const RAIL_RADIUS_BONUS := 3.
const RATTLE_FOLLOWUP := .75
const WEAPONS := ["pulse","saber","lance"]
const SABER_REACH := 100.
const LANCE_REACH := 145.
const CLOSE_RANGE := 60.
const SABER_TINT := Color("ff8bd1")
const LANCE_TINT := Color("ffe278")
var blade:="" # Empty for a Pulse shot.
var angles: Array[float]=[]
var reach:=1000.
var piercing:=false
var width_bonus:=0.
var loop_bonus:=0.
var point_blank:=false
var groove:=0.
var counter:=false
var disc_radius:=14.
var pellets:=false
var waves:=1
var damage:=1.
var delay:=.112
var kick:=135.
var sample_index:=0
var tint:=Color("58efff")
var voices: Array[String]=[]

static func directions(modules: Array, focused: bool) -> Array[float]:
	var degrees: Array=[0]
	if "buckshot" in modules:
		# Fork splits the fan into two three-pellet groups, leaving a centre gap.
		degrees=[-30,-19,-8,8,19,30] if "fork" in modules else [0,-14,14]
	elif "fork" in modules:
		degrees=[-9,9]
	var result: Array[float]=[]
	for angle in degrees: result.append(deg_to_rad(angle)*(.5 if focused else 1.))
	return result

func _init(modules: Array=[], focused:=false, weapon:="pulse") -> void:
	if weapon!="pulse":
		blade=weapon
		var thrust:=weapon=="lance"
		for angle in ([0] if thrust else [-50,-30,-10,10,30,50]):
			angles.append(deg_to_rad(angle))
		reach=LANCE_REACH if thrust else SABER_REACH
		damage=3. if thrust else 2.
		piercing=not thrust or "rail" in modules
		delay=.375 if thrust else .25
		kick=0.
		tint=LANCE_TINT if thrust else SABER_TINT
		if "fork" in modules: reach+=24.
		# Six overlapping spokes form one cut, even at the outer rim.
		width_bonus=6. if thrust else (8. if "fork" in modules else 4.)
		if "rail" in modules: width_bonus+=6.
		if "press" in modules:
			damage+=1.
		if "rattle" in modules: waves=3
		if "vinyl" in modules: loop_bonus=1.
		point_blank="buckshot" in modules
		return
	angles=directions(modules,focused)
	piercing="rail" in modules
	if piercing: width_bonus=RAIL_RADIUS_BONUS
	if "vinyl" in modules:
		groove=30. if focused else 40.
		counter="fork" in modules
	pellets="buckshot" in modules
	if pellets:
		reach=150.
		delay=.15
		kick=215.
		sample_index=1
		tint=Color("b296ff")
	if "press" in modules:
		reach=minf(reach,180.)
		damage=2.5
		kick=285.
		delay=.25
		sample_index=2
		tint=Color("ffb347")
	if "rattle" in modules:
		waves=3
		delay=maxf(delay,.25)
	if groove>0.:
		tint=Color("60ffb1")
		if "press" in modules: disc_radius=18.
		if pellets: disc_radius=10.
	elif sample_index==0:
		if piercing: tint=Color("8fb8ff")
		elif waves>1: tint=Color("dcff43")
	# Keep the same sound regardless of the order in which chips were fitted.
	for key in ["fork","rail","vinyl"]:
		if key in modules: voices.append(key)
	if pellets and sample_index==2: voices.append("buckshot")

func orbit_center(start: Vector2, direction: Vector2, bounds: Vector2) -> Vector2:
	var edge:=Vector2.ONE*(groove+5.)
	return (start+direction.limit_length(reach)).clamp(edge,bounds-edge)

func create_orbit(start: Vector2, direction: Vector2, bounds: Vector2, hz: int) -> Orbit:
	var center:=orbit_center(start,direction,bounds)
	var ticks:=maxi(1,ceili(start.distance_to(center)*hz/DISC_SPEED))
	return Orbit.new(start,center,groove,ticks,angles.size()*waves,counter)

# Per target, track which records have cut it and when it can be cut again.
class Contact:
	var records:=0
	var ready:=0

# One persistent set of records per chamber. The music refreshes their damage
# independently of their motion, even if a shot was early or late.
class Orbit:
	var center: Vector2
	var radius: float
	var points:=PackedVector2Array()
	var previous:=PackedVector2Array()
	var ready:=PackedInt32Array()
	var offsets:=PackedFloat32Array()
	var signs:=PackedInt32Array()
	var elapsed:=0
	var arrival: int
	var contacts: Dictionary[RefCounted,Contact]={}
	func _init(start: Vector2, target: Vector2, span: float, ticks: int, count: int, counter: bool) -> void:
		center=target
		radius=span
		arrival=ticks
		for i in count:
			points.append(start)
			ready.append(0)
			offsets.append(center.angle_to_point(start)+TAU*i/count)
			signs.append(-1 if counter and i%2 else 1)
		previous=points.duplicate()

	func nearest(point: Vector2) -> Vector2:
		var axis:=center.direction_to(point) if point!=center else Vector2.RIGHT
		return center+axis*radius

	# A repeat refreshes every record but can't double-hit across the beat.
	func refresh() -> void:
		for target in contacts.keys():
			if contacts[target].ready<=elapsed: contacts.erase(target)
			else: contacts[target].records=0

	func damage_for(target: RefCounted, index: int, damage: float, spacing: int) -> float:
		if not contacts.has(target): contacts[target]=Contact.new()
		var contact:=contacts[target]
		var bit:=1<<index
		if elapsed<contact.ready or contact.records & bit: return 0
		var first:=contact.records==0
		contact.records|=bit
		contact.ready=elapsed+spacing
		return damage if first else 1.

	func advance(start: Vector2, period: int) -> void:
		elapsed+=1
		var age:=elapsed-arrival
		var phase:=TAU*(age%period)/period
		var span:=radius*smoothstep(0.,12.,age)
		for i in points.size():
			previous[i]=points[i]
			if age<0:
				points[i]=start.lerp(center,float(elapsed)/arrival)
			else:
				points[i]=center+Vector2.from_angle(offsets[i]+signs[i]*phase)*span

class Strike:
	var age:=0
	var roll:=0 # Ticks since a Ratchet repeat began.
	var echo: bool
	var damage: float
	var radius: float
	var breaks_armour:=false
	var pluck:=false
	var touched: Dictionary={}
	var crossings: Dictionary={}
	func _init(repeat: bool, amount: float) -> void:
		echo=repeat
		damage=amount
