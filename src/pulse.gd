extends RefCounted
## Resolve a round once. Its directions, range and payload survive every repeat.
const LIMIT := 3
const DISC_SPEED := 1400.
const MAX_PATHS := 6
var angles: Array[float]=[]
var reach:=1000.
var piercing:=false
var discs:=false
var pellets:=false
var waves:=1
var damage:=1
var delay:=.112
var kick:=135.
var sample_index:=0
var tint:=Color("58efff")

static func directions(modules: Array, focused: bool) -> Array[float]:
	var degrees: Array=[0]
	if "buckshot" in modules:
		degrees=[-20,-12,-4,4,12,20] if "fork" in modules else [0,-10,10,-20,20]
	elif "fork" in modules:
		degrees=[-9,9]
	var result: Array[float]=[]
	for angle in degrees: result.append(deg_to_rad(angle)*(.5 if focused else 1.))
	return result

func _init(modules: Array=[], focused:=false) -> void:
	angles=directions(modules,focused)
	piercing="rail" in modules
	discs="vinyl" in modules
	pellets="buckshot" in modules
	if pellets:
		reach=245.
		delay=.225
		kick=215.
		sample_index=1
		tint=Color("b296ff")
	if "press" in modules:
		reach=180.
		damage=3
		kick=285.
		delay=.25
		sample_index=2
		tint=Color("ffb347")
	if "rattle" in modules:
		waves=3
		delay=maxf(delay,.25)
	if discs: tint=Color("60ffb1")

# A wave can have several discs in flight. Contacts remember the lane bits
# already paid out, including when a second pellet arrives on a later tick.
class Wave:
	var distance:=0.
	var stopped:=0
	var contacts: Dictionary={}
	var opening: bool
	func _init(first: bool) -> void:
		opening=first

class Strike:
	var age:=0
	var echo: bool
	var damage: int
	var touched: Dictionary={}
	var crossings: Dictionary={}
	var moving: Array[Wave]=[]
	func _init(repeat: bool, amount: int) -> void:
		echo=repeat
		damage=amount
