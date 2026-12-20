extends RefCounted
## The intact shell and the pieces at the instant of impact share local geometry.
const Sim=preload("res://src/simulation.gd")

static func heading(m: Sim.Actor, at: Vector2, player: Vector2, time: float) -> float:
	match m.kind:
		"shifter": return 0.
		"flanker","shield": return m.facing.angle()
		"gun": return at.angle_to_point(player)+time*.7
		"boss": return time*.25
	return at.angle_to_point(player)

static func faces(m: Sim.Actor, time: float, simple: bool, genre:=Sim.SYNTH) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array]=[]
	match m.kind:
		"bug":
			var flap:=0. if simple else sin(time*11.+m.pos.x*.04)*1.8
			for s in [-1,1]:
				var wing: PackedVector2Array
				match genre:
					Sim.TRANCE: wing=PackedVector2Array([Vector2(14,0),Vector2(-10,(11+flap)*s),Vector2(-6,0)])
					Sim.DARK_BREAKBEAT: wing=PackedVector2Array([Vector2(11,0),Vector2(11,6*s),Vector2(4,6*s),Vector2(4,10*s),Vector2(-10,10*s),Vector2(-10,4*s),Vector2(-5,0)])
					Sim.DUB_TECHNO: wing=PackedVector2Array([Vector2(11,0),Vector2(2,10*s),Vector2(-3,7*s),Vector2(-13,11*s),Vector2(-5,0)])
					Sim.DUBSTEP: wing=PackedVector2Array([Vector2(11,0),Vector2(7,9*s),Vector2(-5,11*s),Vector2(-11,5*s),Vector2(-8,0)])
					Sim.ORCHESTRA: wing=PackedVector2Array([Vector2(13,0),Vector2(4,5*s),Vector2(-3,(13+flap)*s),Vector2(-11,4*s),Vector2(-6,0)])
					_: wing=PackedVector2Array([Vector2(12,0),Vector2(-2,(10+flap)*s),Vector2(-12,6*s),Vector2(-5,0)])
				result.append(wing)
		"dart","flanker":
			var wing:=13 if m.kind=="flanker" else 7
			result.append(PackedVector2Array([Vector2(14,0),Vector2(-11,-wing),Vector2(-6,0),Vector2(-11,wing)]))
		"gun":
			var plate:=PackedVector2Array([Vector2(5,0),Vector2(11,0),Vector2(11,11),Vector2(0,11)])
			for i in 4: result.append(Transform2D(i*PI*.5,Vector2.ZERO)*plate)
		"tank":
			var plate:=PackedVector2Array([Vector2(-9,-13),Vector2(9,-13),Vector2(16,-2),Vector2(7,-2),Vector2(4,-6),Vector2(-11,-6)])
			for i in 2: result.append(Transform2D(i*PI,Vector2.ZERO)*plate)
		"shield":
			result.append(PackedVector2Array([Vector2(16,0),Vector2(4,-15),Vector2(-12,-9),Vector2(-12,9),Vector2(4,15)]))
		"shifter":
			var glass:=PackedVector2Array([Vector2(-12,-13),Vector2(12,-13),Vector2(12,-10),Vector2(0,0),Vector2(-12,-10)])
			for i in 2: result.append(Transform2D(i*PI,Vector2.ZERO)*glass)
		"amp":
			var spoke:=PackedVector2Array([Vector2(5,-2),Vector2(16,0),Vector2(5,2)])
			for i in 6: result.append(Transform2D(i*PI/3.+time,Vector2.ZERO)*spoke)
		"boss":
			# The shader rotor splits into radial teeth and an inner broken hub.
			var tooth:=PackedVector2Array([Vector2(24,-6),Vector2(43,0),Vector2(24,6)])
			var count: int=[16,6,21,10,4,8][genre-1]
			for i in count: result.append(Transform2D(i*TAU/count,Vector2.ZERO)*tooth)
			var hub:=PackedVector2Array([Vector2(5,0),Vector2(18,-10),Vector2(18,10)])
			for i in 6: result.append(Transform2D(i*PI/3.,Vector2.ZERO)*hub)
	return result

class Shard:
	const DRAG:=3.2
	var centre: Vector2
	var vertices: PackedVector2Array
	var outline: PackedVector2Array
	var velocity: Vector2
	var spin: float
	var tumble: float
	var lifetime: float

	func travel(elapsed: float) -> float:
		return (1.-exp(-DRAG*elapsed))/DRAG

	func _init(a: Vector2, b: Vector2, c: Vector2, drift: Vector2, speed: float, rng: RandomNumberGenerator) -> void:
		centre=(a+b+c)/3.
		vertices=PackedVector2Array([a-centre,b-centre,c-centre])
		outline=vertices.duplicate()
		outline.append(vertices[0])
		velocity=drift+centre.normalized().rotated(rng.randf_range(-.27,.27))*speed*rng.randf_range(.62,1.32)
		spin=rng.randf_range(5.,15.)*(-1. if rng.randf()<.5 else 1.)
		tumble=rng.randf_range(3.,11.)
		lifetime=rng.randf_range(.78,1.)

static func break_apart(m: Sim.Actor, time: float, angle: float, impulse: Vector2, rng: RandomNumberGenerator, genre:=Sim.SYNTH) -> Array[Shard]:
	var pieces: Array[Shard]=[]
	var pose:=Transform2D(angle,Vector2.ZERO)
	var speed:=270.+m.radius*10.
	var drift:=m.vel*.54+impulse*(80. if m.kind=="boss" else 112.)
	for face in faces(m,time,false,genre):
		var ids:=Geometry2D.triangulate_polygon(face)
		for i in range(0,ids.size(),3):
			var a:=pose*face[ids[i]]
			var b:=pose*face[ids[i+1]]
			var c:=pose*face[ids[i+2]]
			# Split broad facets along their longest edge so the halves tile exactly.
			if absf((b-a).cross(c-a))>92. and m.kind!="boss":
				if a.distance_squared_to(c)>a.distance_squared_to(b):
					var swap:=b
					b=c
					c=swap
				if b.distance_squared_to(c)>a.distance_squared_to(b):
					var swap:=a
					a=c
					c=swap
				var cut:=a.lerp(b,rng.randf_range(.36,.64))
				pieces.append(Shard.new(a,cut,c,drift,speed,rng))
				a=cut
			pieces.append(Shard.new(a,b,c,drift,speed,rng))
	return pieces
