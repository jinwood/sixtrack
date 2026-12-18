extends "res://src/controller.gd"

const LIME:=Sim.ACID
const MINT:=Sim.MINT
const BLUE:=Sim.ICE
const RED:=Sim.PINK
const GOLD:=Sim.GOLD
const PURPLE:=Sim.VIOLET
const PAPER:=Color("f4f6ee")
const INK:=Color("080c10")
const GREY:=Color("a9b5be")
const MONO:=preload("res://art/mono.ttf")
const HEAD:=preload("res://art/type.ttf")
const MID:=HORIZONTAL_ALIGNMENT_CENTER
const LEFT:=HORIZONTAL_ALIGNMENT_LEFT
const RIGHT:=HORIZONTAL_ALIGNMENT_RIGHT

func text(msg: String, x: float, y: float, size: int, color:=PAPER, align:=LEFT, title:=false) -> void:
	var font: Font=HEAD if title else MONO
	var width:=font.get_string_size(msg,LEFT,-1,size*2).x*.5
	if align==MID: x-=width*.5
	if align==RIGHT: x-=width
	draw_set_transform(Vector2.ZERO,0,Vector2(.5,.5))
	draw_string(font,Vector2(x*2,y*2+(font.get_ascent(size*2)-font.get_descent(size*2))*.5),msg,LEFT,-1,size*2,color)
	draw_set_transform(Vector2.ZERO)

func box(x: float,y: float,w: float,h: float,col: Color) -> void:
	draw_rect(Rect2(x,y,w,h),col)

func image(key: String, at: Vector2, radius: float, col:=Color.WHITE) -> void:
	draw_texture_rect(images[key],Rect2(at-Vector2.ONE*radius,Vector2.ONE*radius*2),false,col)

# The same soft discs and complete rings are drawn hundreds of times a frame.
# Cache those coverage masks and reserve geometry for partial or oversized arcs.
var masks: Dictionary={}

func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for i in 17: mask(i)
	super()

func mask(code: int) -> Texture2D:
	if masks.has(code): return masks[code]
	var img:=Image.create(64,64,false,Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d:=Vector2(x-31.5,y-31.5).length()
			var alpha_edge:=clampf(31.-d,0.,1.)
			if code>0: alpha_edge*=clampf(d-30.+code,0.,1.)
			img.set_pixel(x,y,Color(1.,1.,1.,alpha_edge))
	img.generate_mipmaps()
	var tex:=ImageTexture.create_from_image(img)
	masks[code]=tex
	return tex

func dot(at: Vector2, radius: float, col: Color) -> void:
	var size:=Vector2.ONE*radius*1.05
	draw_texture_rect(mask(0),Rect2(at-size,size*2.),false,col)

func ring(at: Vector2,r: float,col: Color,width:=1.3,frac:=1.0) -> void:
	if frac<=0. or r<=0.: return
	if frac>=1. and r<=27.:
		var size:=Vector2.ONE*(r+width*.5)*1.05
		var thickness:=clampi(roundi(width*30.5/(r+width*.5)),1,16)
		draw_texture_rect(mask(thickness),Rect2(at-size,size*2.),false,col)
	else:
		var segments:=clampi(ceili(9.*sqrt(r)*frac),4,124)
		draw_arc(at,r,-PI/2,-PI/2+TAU*frac,segments,col,width,true)

func button(key: String, rect: Rect2, msg: String, primary:=false, color:=PAPER) -> void:
	buttons.append({"key":key,"rect":rect})
	var active:=rect.has_point(pointer)
	var center:=rect.get_center()
	if primary:
		var p:=rect.position
		var e:=rect.end
		draw_colored_polygon(PackedVector2Array([p,Vector2(e.x,p.y),e-Vector2(0,11),e-Vector2(11,0),Vector2(p.x,e.y)]),PAPER if active else color)
		text(msg,p.x+13,center.y,18,INK,LEFT,true)
		text("ENTER  >",e.x-13,center.y,9,INK,RIGHT)
	else:
		draw_rect(rect,Color("161c21") if active else Color("0d1217"))
		draw_rect(rect,color if active else Color("3c464d"),false,1)
		text(msg,center.x,center.y,10,LIME if active else color,MID)

const SHELLS := [null,preload("res://art/prism.svg"),preload("res://art/brass.svg"),
	preload("res://art/blade.svg"),preload("res://art/woofer.svg"),preload("res://art/organ.svg")]

func paint_arrival(m: Sim.Actor, off: Vector2, progress: float) -> void:
	var at:=m.old.lerp(m.pos,alpha)+off
	var tint:=RED
	match m.kind:
		"gun": tint=GOLD
		"shield": tint=BLUE
		"amp": tint=PURPLE
		"boss": tint=game.accent()
	var lock:=smoothstep(0.,1.,progress)
	var r:=m.radius+5.
	if m.kind!="boss":
		dot(at,r,Color(INK,.72))
		ring(at,r,Color(tint,.44),1.)
		if game.frame>=m.arrives_at:
			# A closed but occupied marker is still harmless and untargetable.
			for side in [-1,1]:
				box(at.x+side*3-1.5,at.y-5,3,10,tint)
			return
		ring(at,r,tint,2.,progress)
		if not rig.simple:
			image("halo",at,r*2.,Color(tint,.35+.3*lock))
		# Assemble the actual shell inside the countdown, without its weapon HUD.
		paint_enemy(m,off,m.pos,.18+.82*lock)
	if rig.simple:
		if m.kind=="boss": ring(at,r,tint,1.5,progress)
		return
	var reach:=r+14.*(1.-lock)
	for i in 4:
		var angle:=i*TAU/4+lock*PI*.5
		draw_arc(at,reach,angle-.31,angle+.31,10,Color(tint,1.-lock),2.2,true)
		var axis:=Vector2.from_angle(angle)
		draw_line(at+axis*(reach-3.),at+axis*(reach+3.),Color(PAPER,1.-lock),1.8,true)

func paint_enemy(m: Sim.Actor, off: Vector2, position_on_deck:=m.old.lerp(m.pos,alpha),size_scale:=1.) -> void:
	if m.kind=="boss": return
	var at:=position_on_deck+off
	var t:=game.song_seconds+alpha*Sim.DT
	var a:=at.angle_to_point(game.pos+off)
	var idx:=0
	if m.kind=="bug": idx=posmod(int(t*19+m.pos.x*.06),8)
	if m.kind=="gun": a+=t
	if m.kind in ["flanker","shield"]: a=m.facing.angle()
	var tint:=GOLD if m.kind=="gun" else RED
	var away:=game.pos.direction_to(at-off)
	var shadow:=at+Vector2.DOWN*4+away*4
	if size_scale==1.:
		image("halo",shadow,m.radius*2.,Color(Color.BLACK,.88))
		dot(shadow,m.radius*.91,Color("03061091"))
	# Use the actual thrust vector, including when a gunner backs away.
	var push:=0. if rig.simple else clampf(m.vel.length()/m.speed-1.,0.,1.)
	if push>0.:
		var tail:=-m.vel.normalized()
		var nozzle:=at+tail*m.radius*.8
		draw_line(nozzle,nozzle+tail*(4.+9.*push),Color(tint,.64*push),2.,true)
		image("halo",nozzle,10.,Color(tint,.52*push))
	draw_set_transform(at,a,Vector2.ONE*size_scale)
	if m.kind in Sim.HEALTH: image(m.kind+str(idx),Vector2.ZERO,m.radius*3)
	match m.kind:
		"flanker":
			for side in [-1.,1.]:
				var wing:=PackedVector2Array([Vector2(15,0),Vector2(-16,side*13),Vector2(-9,side*3),Vector2(-12,0)])
				draw_colored_polygon(wing,Color("881935"))
				draw_polyline(wing,RED,2.6,true)
				draw_line(Vector2(-10,side*8),Vector2(6,side*2),PAPER,1.3,true)
			dot(Vector2.ZERO,4,INK)
			dot(Vector2.ZERO,2.5,GOLD)
		"shield":
			draw_colored_polygon(PackedVector2Array([Vector2(15,0),Vector2(5,15),Vector2(-13,11),Vector2(-13,-11),Vector2(5,-15)]),Color("193753"))
			for s in [-1,1]:
				draw_line(Vector2(-12,12*s),Vector2(6,15*s),BLUE,3.,true)
				draw_line(Vector2(6,15*s),Vector2(15,0),BLUE,3.,true)
				draw_line(Vector2(4,9*s),Vector2(9,0),PAPER,1.5,true)
			dot(Vector2(-3,0),7,INK)
			dot(Vector2(-3,0),4,RED)
		"amp":
			dot(Vector2.ZERO,14,INK)
			ring(Vector2.ZERO,13,PURPLE,2.)
			for i in 6:
				var arm:=Vector2.from_angle(i*TAU/6)
				draw_line(arm*10,arm*18,PURPLE,4.,true)
				dot(arm*18,2.,PAPER)
			dot(Vector2.ZERO,7,RED)
			dot(Vector2.ZERO,3,PAPER)
		"bug":
			image("shell",Vector2.ZERO,14)
			image("halo",Vector2(4,0),8,Color("ff813688"))
		"dart":
			draw_line(Vector2(-18,0),Vector2(-5,0),Color(RED,.5),1.4,true)
			draw_line(Vector2(-7,-3),Vector2(1,-1),PAPER,1.,true)
		"gun","tank":
			var side:=10. if m.kind=="gun" else 13.
			draw_rect(Rect2(-side,-side,2*side,2*side),Color(tint,.78),false,1.)
			for sign_y in [-1,1]:
				for j in 3: box(-side+j*3,sign_y*side-1,2,2,PAPER)
				box(side-4,sign_y*side-1,4,2,tint)
			dot(Vector2.ZERO,7.5,INK)
			ring(Vector2.ZERO,7,tint,1.5)
			image("halo",Vector2.ZERO,15.,Color(tint,.8))
			dot(Vector2.ZERO,3.1,PAPER)
	if game.level!=Sim.SYNTH and m.kind in Sim.HEALTH:
		if game.state=="soundcheck" and not rig.simple: push=exp(-fmod(t,.5)*11.)
		var radius:=m.radius*(1.15+.085*push)
		var size:=Vector2.ONE*radius
		match m.kind:
			"bug": size*=1.19
			"dart": size*=Vector2(1.64,.72)
			"gun","tank": size*=.79
		if game.level==Sim.METAL:
			draw_set_transform(at,a+t*3.1 if not rig.simple else a,Vector2.ONE*size_scale)
		image("halo",Vector2.ZERO,radius*1.82,Color(game.accent(),.37+.26*push))
		draw_texture_rect(SHELLS[game.level-1],Rect2(-size,size*2.),false)
	if push>0.: image("halo",Vector2.ZERO,m.radius,Color(PAPER,.52*push))
	if m.flash>0: dot(Vector2.ZERO,m.radius,Color(PAPER,m.flash*6*rig.FLASH_GAIN))
	draw_set_transform(Vector2.ZERO)
	if size_scale<1.: return
	if m.kind=="gun" and game.state!="soundcheck":
		var left:=m.fire_at-game.song_frame
		ring(at,20,GOLD,1.7,clampf(1.-float(left)/Sim.GUN_PERIOD,0.,1.))
		if left>0 and left<=Sim.QUARTER:
			var aim:=at.direction_to(game.pos+off)
			draw_line(at+aim*16.,at+aim*26.,PAPER,2.,true)
	if "slow" in game.build:
		for i in 2: box(at.x-3+i*4,at.y+m.radius+1,2,4,PURPLE)
	if m.hp>1:
		# Individual plates break off as health drops, leaving the core exposed.
		for i in m.hp-1:
			var start:=a+PI*.65+i*TAU/(m.hp-1)
			var span:=minf(1.3,TAU/(m.hp-1)-.22)
			draw_arc(at,m.radius+1.,start,start+span,8,INK,3.6,true)
			draw_arc(at,m.radius+1.,start,start+span,8,Color("ffcc96"),1.8,true)

func paint_wake(at: Vector2, off: Vector2) -> void:
	# Follow the actual turn independently of the weapon's aim.
	var prev:=at
	var normal:=game.velocity.normalized().orthogonal()*8.
	for i in wake.size():
		var point:=wake[i]+off
		if prev.distance_squared_to(point)<.1: continue
		var side:=point.direction_to(prev).orthogonal()*8.
		var strength:=1.-float(i)/wake.size()
		var tint:=Color(BLUE,.78*strength)
		for signum: float in [-1.,1.]:
			draw_line(prev+normal*signum,point+side*signum,tint,.65+strength,true)
		prev=point
		normal=side

# The barrel axes are the same angles the simulation uses to construct a trail.
func loadout(mods: Array, pattern: Sim.Pulse, recoil: float, charge: float, loaded: bool, powered: bool) -> void:
	var col: Color=pattern.tint
	var nose:=31.-recoil
	var width:=6. if pattern.damage>1 else 3.5
	if "bore" in mods: width+=2.
	for side in [-1.,1.]:
		if "cut" in mods:
			var blade:=PackedVector2Array([Vector2(-12,side*10),Vector2(-16,side*18),Vector2(8,side*12)])
			draw_colored_polygon(blade,LIME)
			draw_polyline(blade,INK,1.3,true)
		if "reach" in mods or "stride" in mods:
			var jet:=Vector2(-12,side*7)
			draw_line(jet,jet+Vector2.LEFT*(11 if "reach" in mods else 7),INK,7,true)
			draw_line(jet,jet+Vector2.LEFT*(11 if "reach" in mods else 7),LIME if "stride" in mods else GREY,3,true)
		if "stable" in mods:
			draw_line(Vector2(4,side*13),Vector2(nose-4,side*width),INK,5.,true)
			draw_line(Vector2(4,side*13),Vector2(nose-4,side*width),BLUE,2.,true)
		if "spread" in mods:
			var axis:=Vector2.from_angle(side*Sim.SIDE_ANGLE)
			draw_line(axis*9.,axis*(nose+4),INK,7.,true)
			draw_line(axis*12.,axis*(nose+3),GREY,4.,true)
			draw_line(axis*nose,axis*(nose+4),BLUE,3.,true)
		if pattern.angles.size()>1:
			var axis:=Vector2.from_angle(side*pattern.angles.back())
			draw_line(axis*10.,axis*(nose+2),INK,6.,true)
			draw_line(axis*11.,axis*(nose+1),PURPLE,3.,true)
			dot(axis*nose,1.6,PAPER)
	box(6,-width-1.5,nose-5,width*2+3,INK)
	box(7,-width,nose-8,width*2,Color("526573"))
	box(8,-width,nose-9,1.5,PAPER)
	if pattern.damage==1:
		box(9,-1,nose-10,2.,col)
	elif pattern.damage>1:
		for i in 3: box(nose-6-i*4,-width,2,width*2,INK)
	if "double" in mods:
		box(nose-6,-width-2,7,2.,BLUE)
		box(nose-6,width,7,2.,BLUE)
		box(nose-2,-width,4,width*2,INK)
		for side in [-1.,1.]: dot(Vector2(nose,side*width*.6),1.6,PAPER)
	else:
		box(nose-3,-width,3,width*2,col)
	if "lead" in mods and loaded:
		box(nose,-width,2,width*2,GOLD)
		image("halo",Vector2(nose,0),12,Color(GOLD,.7))
	if "heavy" in mods:
		for i in 3:
			var hot:=GOLD.lerp(PAPER,charge)
			box(15+i*3,-width-1,2,width*2+2,Color("845221").lerp(hot,.45+charge*.55))
		if charge>0.: image("halo",Vector2(18,0),15,Color(GOLD,charge*.6))
	image("skiff",Vector2.ZERO,28.)
	for s in [-1.,1.]:
		if "armor" in mods:
			draw_line(Vector2(-8,s*11),Vector2(8,s*14),INK,5.,true)
			draw_line(Vector2(-8,s*11),Vector2(8,s*14),PAPER,2.5,true)
		if "arc" in mods: dot(Vector2(13,s*9),2.4,PURPLE)
		if "magnet" in mods: ring(Vector2(-11,s*9),3.2,PURPLE,1.3)
	if "gravity" in mods: ring(Vector2.ZERO,10,PURPLE,1.5)
	if "drop" in mods: draw_arc(Vector2.ZERO,12,PI*.74,PI*1.26,12,GOLD,2.,true)
	if "nova" in mods: ring(Vector2(-15,0),4.,GOLD,1.6)
	if "cross" in mods:
		for side in [-1.,1.]: draw_line(Vector2(3,side*5),Vector2(10,-side*5),RED,1.6,true)
	if "auto" in mods:
		for i in 3: box(-6+i*4+recoil*.45,-3,2.5,6,BLUE)
	if "battery" in mods:
		box(-12,-5,5,10,INK)
		for i in 3: box(-11,-4+i*3,3,2,GOLD if powered else Color("926534"))
	if "tap" in mods:
		box(5,-1,6,2,MINT)
		box(7,-3,2,6,MINT)

func mod_icon(key: String, at: Vector2, radius: float, col: Color) -> void:
	if images.has("mod_"+key):
		image("mod_"+key,at,radius,col)
		return
	draw_set_transform(at,0.,Vector2.ONE*radius/13.)
	match key:
		"reach","stable":
			for i in [-1,1]:
				var x: float=i*5
				var side:=1. if key=="reach" else -float(i)
				draw_polyline(PackedVector2Array([Vector2(x-side*3,-8),Vector2(x+side*3,0),Vector2(x-side*3,8)]),col,3,true)
		"reset","pickup","sustain":
			ring(Vector2.ZERO,10,col,2.5,.8 if key=="reset" else 1.)
			if key=="pickup": xp_note(Vector2.ZERO)
			else:
				draw_polyline(PackedVector2Array([Vector2(0,-6),Vector2.ZERO,Vector2(5,3)]),col,2.3,true)
				if key=="reset": draw_line(Vector2(-10,-3),Vector2(-6,-1),col,3,true)
		"tap":
			box(-3,-10,6,20,col)
			box(-10,-3,20,6,col)
		"slow":
			for i in 3: box(-9+i*7,-9+i*2,4,18-i*4,col)
		"battery":
			draw_rect(Rect2(-7,-9,14,19),col,false,2.)
			box(-3,-12,6,3,col)
			for i in 3: box(-4,-6+i*5,8,3,col)
		"bore":
			for s in [-1.,1.]: draw_line(Vector2(-10,s*3),Vector2(10,s*9),col,3.,true)
			box(-10,-1,20,2,col)
		"lead":
			draw_colored_polygon(PackedVector2Array([Vector2(4,-12),Vector2(-10,2),Vector2(-2,2),Vector2(-4,12),Vector2(10,-2),Vector2(2,-2)]),col)
	draw_set_transform(Vector2.ZERO)

func paint_player(at: Vector2, off: Vector2) -> void:
	var g:=game
	var pattern:=Sim.Pulse.new(g.modules,g.focused)
	var col:=pattern.tint
	var angle:=at.angle_to_point(g.aim+off)
	var speed:=g.velocity.length()/g.run_speed()
	image("halo",at+Vector2.DOWN*5.,34,Color.BLACK)
	image("halo",at,40,Color(LIME,.19))
	if not rig.simple: paint_wake(at,off)
	if g.invulnerable>0 and not benchmark: ring(at,24,RED if g.hurt>0 else BLUE,1.6)
	if "pickup" in g.build:
		for orb in g.orbs:
			if at.distance_to(orb.pos+off)<g.pickup_radius()+38:
				ring(at,g.pickup_radius(),Color(MINT,.45),1.)
				break
	if "reach" in g.build and g.cooldown<=0.:
		var target_point:=dash_target()
		if g.dash_to_cursor: target_point=target_point.clamp(Sim.EDGE,Sim.SIZE-Sim.EDGE)
		var endpoint:=g.pos+(target_point-g.pos).limit_length(g.dash_range())
		ring(off+endpoint.clamp(Sim.EDGE,Sim.SIZE-Sim.EDGE),5.,Color(LIME,.7),1.1)
	draw_set_transform(at,angle)
	var sight:=142. if g.focused else 79.
	for offset in pattern.angles:
		var axis:=Vector2.from_angle(offset)
		draw_line(axis*27.,axis*sight,Color(col,.8),1.,true)
	var thrust:=11.+sin(now*50.)*2.+speed*5.+(19. if g.dash_left>0 else 0.)
	image("halo",Vector2(-18,0),thrust+4.,Color(LIME,.65))
	for side in [-1,1]:
		var y: float=side*3.
		draw_colored_polygon(PackedVector2Array([Vector2(-15,y-2),Vector2(-15-thrust,y),Vector2(-15,y+2)]),LIME)
		draw_line(Vector2(-16,y),Vector2(-16-thrust*.6,y),PAPER,1.,true)
	var recoil:=clampf(g.recoil*55,0,6)
	var charge:=0.
	if "heavy" in g.build:
		for trail in g.trails:
			var ticks:=fposmod(trail.beat*Sim.STEP-g.song_frame-alpha,g.period()*Sim.STEP)
			charge=maxf(charge,1.-ticks/Sim.QUARTER)
	loadout(g.build,pattern,recoil,charge,g.trails.is_empty(),g.charged())
	draw_set_transform(Vector2.ZERO)

	paint_chambers(at)

func paint_chambers(at: Vector2) -> void:
	# A lit pip holds a round. A hollow pip means that round is looping.
	var used:=0
	for l in game.trails: used|=1<<l.slot
	for i in game.capacity:
		var dir:=Vector2.UP.rotated((i-(game.capacity-1)*.5)*.285)
		var seat:=at+dir*26.
		dot(seat,3.35,INK)
		if used & (1<<i):
			var tint:=GOLD if game.dry>.64 else BLUE
			ring(seat,2.15,tint,1.)
		else:
			dot(seat,2.36,LIME)
			dot(seat,.98,PAPER)

func star(at: Vector2, radius: float, col: Color, energy: float) -> void:
	if radius<.65 or energy<.006: return
	var gain:=energy*rig.FLASH_GAIN*(.33 if rig.simple else 1.)
	image("halo",at,radius*1.8,Color(col,gain))
	var x:=Vector2.RIGHT*radius*1.3
	var y:=Vector2.DOWN*radius*.07
	draw_colored_polygon(PackedVector2Array([at-x,at-y,at+x,at+y]),Color(PAPER,gain))
	draw_colored_polygon(PackedVector2Array([at-x*.04,at-y*7,at+x*.04,at+y*7]),Color(col,gain))
	dot(at,maxf(.5,radius*.17),Color(PAPER,gain))

func paint_trail(l: Sim.Trail) -> void:
	var col: Color=l.pattern.tint
	var f:=0. if l.pattern.discs else l.flash/.18*rig.FLASH_GAIN*(.47 if rig.simple else 1.)/sqrt(l.ends.size())
	var phase:=fposmod((game.song_seconds+alpha*Sim.DT)*8-l.beat,game.period())/game.period()
	var width:=1.16+f*l.radius*.5
	for branch in l.ends.size():
		var tip:=l.ends[branch]
		if f>0. and not l.impacts.is_empty() and l.impacts[branch]!=tip:
			draw_line(l.impacts[branch],tip,Color(col,.4),1.,true)
			tip=l.impacts[branch]
		var axis:=l.origin.direction_to(tip)
		draw_line(l.origin,tip,Color(col,.07),5)
		if f>0.: draw_line(l.origin,tip,Color(col,f*.23),l.radius*2.)
		if l.pattern.damage>1: draw_dashed_line(l.origin,tip,col,width,10)
		else: draw_line(l.origin,tip,Color(col,.72+f*.28),width,true)
		if f>.03:
			if l.pattern.piercing or l.radius>Sim.BASE_RADIUS:
				draw_line(l.origin,tip,Color(BLUE,f*.7),width*2.1,true)
			if l.pattern.pellets: draw_line(l.origin,tip,Color(PURPLE,f*.5),width*1.6,true)
			draw_line(l.origin,tip,Color(PAPER,minf(rig.FLASH_GAIN,f*2)),1+f*2,true)
			if not rig.simple:
				var arc:=PackedVector2Array([l.origin])
				var segments:=ceili(l.origin.distance_to(tip)/13.)
				for i in range(1,segments):
					var d:=sin(19.1*i+now*46.)*sin(i*4.7+now*53.)
					arc.append(l.origin.lerp(tip,float(i)/segments)+axis.orthogonal()*d*l.radius*f)
				arc.append(tip)
				draw_polyline(arc,Color(PAPER,f*.74),1.,true)
		if "gravity" in game.build and phase>.55: draw_line(l.origin,tip,Color(PURPLE,.09),(1-phase)*155)
		if l.pattern.discs:
			if l.active:
				for wave in l.active.moving:
					if wave.stopped & (1<<branch): continue
					var travel:=maxf(0.,wave.distance-(1.-alpha)*Sim.Pulse.DISC_SPEED*Sim.DT)
					spin_disc(l.origin+axis*travel,l.radius,col,travel*.03)
			continue
		var pulse:=tip.lerp(l.origin,phase)
		image("halo",pulse,11,Color(col,.68))
		draw_line(pulse-axis*3,pulse+axis*3,PAPER,1.5,true)
		image("halo",tip,17+f*16,Color(col,.77))
		dot(tip,2.5+f*2,PAPER)
	image("halo",l.origin,25,Color(col,.52))
	dot(l.origin,9,INK)
	ring(l.origin,7,col)
	ring(l.origin,11,col,1.6,phase)
	if l.synced:
		draw_colored_polygon(PackedVector2Array([l.origin+Vector2.UP*5,l.origin+Vector2.RIGHT*5,l.origin+Vector2.DOWN*5,l.origin+Vector2.LEFT*5]),LIME)
	else: dot(l.origin,3,col)

# A spent round is already back in the magazine. Keep the fading return
# below active trails and bend it away from its old collision line.
func recall(l: Sim.Trail, off: Vector2, remaining: float, tint: Color) -> void:
	var player:=game.old.lerp(game.pos,alpha)
	var progress:=1.-remaining
	var bend:=sin(progress*PI)*(14.+3.*l.slot)
	for end in [l.origin,l.ends[0]]:
		var anchor: Vector2=end
		if anchor.distance_squared_to(player)<24.: continue
		var direction:=anchor.direction_to(player)
		var previous:=anchor
		for i in 6:
			var p:=clampf(progress*1.4-.4+i*.08,0.,1.)
			var q:=anchor.lerp(player,p)+direction.orthogonal()*bend*sin(p*PI)
			if i>0 and previous.distance_squared_to(q)>.2:
				draw_line(previous+off,q+off,Color(tint,.17*i*remaining),.8+i*.45,true)
			previous=q
		image("halo",previous+off,14.,Color(tint,remaining))
		dot(previous+off,2.3,Color(PAPER,remaining))

func deck(off: Vector2) -> void:
	if rig.simple: return
	for i in 90:
		var h:=fposmod(i*.731+now*.16,1.)
		var pos:=Vector2(fposmod(i*347.14+sin(i+now*.85)*9.,800.),fposmod(i*37.59-now*(6.+i%16),425.))
		var tint:=GOLD if i%4==0 else game.accent()
		box(pos.x+off.x,pos.y+off.y,1.15,1.15,Color(tint,.55*sin(h*PI)))
	for f in fx:
		var age: float=now-f.start
		var a:=clampf(1.-age/float(f.ttl),0.,1.)
		var at: Vector2=f.pos+off
		match f.kind:
			"recall": recall(f.data,off,a,f.color)
			"smoke":
				var drift: float=f.data
				draw_set_transform(at+Vector2(drift*age*21.,-age*26.),drift*(3.+age))
				image("plume",Vector2.ZERO,25+age*43.,Color(Color(f.color).lerp(GREY,.73),a*.52))
				draw_set_transform(Vector2.ZERO)
			"ghost":
				image("halo",at,23,Color(LIME,.32*a))
				dot(at,10*a,Color(LIME,a*.27))
				var n:=game.dash_dir.orthogonal()*9*a
				for q in [at+n,at-n]: draw_line(q,q+game.dash_dir*13,Color(PAPER,a*.8),1.3,true)
			"jet":
				draw_set_transform(at,Vector2(f.data).angle(),Vector2(.4,1.))
				ring(Vector2.ZERO,8+24*(1-a),Color(LIME,a),3.*a)
				draw_set_transform(Vector2.ZERO)

func particles(off: Vector2) -> void:
	for f in fx:
		var age: float=now-f.start
		var a:=clampf(1.-age/float(f.ttl),0.,1.)
		var at: Vector2=f.pos+off
		var color:=Color(f.color,a)
		match f.kind:
			"flare": star(at,float(f.data)*sqrt(a),color,a)
			"chunk","brass":
				if rig.simple: continue
				var brass: bool=f.kind=="brass"
				var v: Vector2=f.data
				var ground:=at+v*(1.-exp(-age*3.))*.33
				var height:=absf(sin((1.-a)*5.2))*a*29.
				image("halo",ground,7.,Color(INK,a))
				draw_set_transform(ground-Vector2.DOWN*height,age*v.x*.18)
				box(-3,-1.6,6,3.2,Color(GOLD if brass else INK,minf(1.,a*4)))
				box(-3,-1.6,5,1.,Color(PAPER if brass else RED,minf(1.,a*3)))
				draw_set_transform(Vector2.ZERO)
			"impact":
				ring(at,f.data*(1.+.45*(1.-a)),color,2.4)
				ring(at,f.data*.7,Color(PAPER,a),1.2)
			"heal":
				ring(at,17.+16.*(1.-a),color,2.)
				box(at.x-2,at.y-34-14*age,4,14,color)
				box(at.x-7,at.y-29-14*age,14,4,color)
			"ring": ring(at,maxf(.1,float(f.data)*(1-a*a)),color,1.8)
			"beam","chain":
				var end: Vector2=f.data+off
				if f.kind=="chain" and not rig.simple:
					var bolt:=PackedVector2Array([at])
					var tangent:=at.direction_to(end).orthogonal()
					for i in range(1,9):
						bolt.append(at.lerp(end,i/9.)+tangent*5.*a*sin(i*34.+now*96.))
					bolt.append(end)
					draw_polyline(bolt,Color(PURPLE,.41*a),6.*a,true)
					draw_polyline(bolt,Color(PAPER,.86*a),1.4,true)
				else:
					draw_line(at,end,color,5*a,true)
					draw_line(at,end,Color(PAPER,a),1.6,true)
			"pulse":
				box(20,at.y-21,800,42,Color(RED,.32*a))
				box(20,at.y-4*a,800,8*a,Color(PAPER,a*rig.FLASH_GAIN))

func collapse(at: Vector2, t: float) -> void:
	var power:=.32 if rig.simple else 1.
	var fade:=(1.-t)*power*rig.FLASH_GAIN
	var release: float=1.-pow(1.-t,3.)
	image("halo",at,136+release*82.,Color(GOLD,fade))
	star(at,42.+81.*exp(-t*6.),GOLD,fade)
	for j in 3:
		var radius: float=520.*t-51*j
		if radius>0.:
			ring(at,radius,Color(GOLD if j==0 else LIME,fade),2.+j*2.)
	if rig.simple: return
	for i in 16:
		var dir:=Vector2.from_angle(TAU*i/16.+t*.41)
		var distance: float=release*(110.+74.*sin(i*38.4))+17.
		var q:=at+dir*distance
		var angle:=dir.angle()+t*(6.+sin(float(i)*2.)*12.)
		draw_line(at+dir*distance*.4,q,Color(GOLD,fade*.42),1.4,true)
		draw_set_transform(q,angle)
		box(-6,-3,12,6,Color(INK,fade))
		box(-4,-2,9,1.5,Color(GOLD,fade))
		box(-6,2,12,1.,Color(RED,fade))
		draw_set_transform(Vector2.ZERO)

func xp_note(at: Vector2) -> void:
	dot(at,7.,MINT)
	dot(at+Vector2(-1.6,2.3),2.25,INK)
	draw_line(at+Vector2(0,2.4),at+Vector2(0,-4.3),INK,1.65,true)
	draw_line(at+Vector2(-.65,-4.1),at+Vector2(3.8,-2.7),INK,2.,true)

func paint_orb(orb: Sim.XPOrb, off: Vector2) -> void:
	var at:=orb.pos+off
	var left:=clampf((orb.expires_at-game.frame-alpha)/orb.lifetime,0.,1.)
	var pulse:=0. if rig.simple else exp(-fmod(game.song_seconds,.5)*10.)
	var rim:=GOLD if orb.expires_at-game.frame<=3*Sim.QUARTER else MINT
	image("halo",at,22.+3.*pulse,Color(MINT,.58+.21*pulse))
	dot(at,11.,Color("061211e0"))
	ring(at,10.,Color(MINT,.24),1.)
	ring(at,10.,rim,1.7,left)
	xp_note(at)

func xp_bar(x: float, y: float, width: float, height: float, flash:=false) -> void:
	var goal:=game.xp_goal()
	var group:=1 if goal<=20 else (5 if goal<=60 else 10)
	# Fill each segment continuously, including a short final group.
	for i in range(0,goal,group):
		var count:=mini(group,goal-i)
		var left:=x+width*i/goal
		var span:=width*count/goal-minf(2.,width*count/goal*.25)
		var filled:=clampi(game.xp-i,0,count)
		box(left,y,span,height,Color("23393a"))
		if filled>0: box(left,y,span*filled/count,height,MINT)
		if flash and i+filled==game.xp and filled>0:
			box(left+span*(filled-1)/count,y,span/count,height,PAPER)

func xp_meter() -> void:
	var g:=game
	var goal:=g.xp_goal()
	xp_note(Vector2(331,17))
	text("XP  %d / %d"%[g.xp,goal],344,17,11,MINT)
	var label:="BOSS"
	match g.set_reward():
		"reward": label="CHAMBER"
		"draft": label="UPGRADE"
	text(label,516,17,10,GREY,RIGHT)
	var flash:=not rig.simple and g.frame-g.last_pickup<Sim.STEP
	xp_bar(324,30,194,6,flash)

func enemy_cues(off: Vector2) -> void:
	var g:=game
	if g.shielding():
		var m:=g.shield
		var front:=m.old.lerp(m.pos,alpha)+off+m.facing*Sim.SHIELD_DEPTH
		var arm:=m.facing.orthogonal()*Sim.SHIELD_SPAN
		draw_line(front-arm,front+arm,Color(BLUE,.27),9.)
		draw_line(front-arm,front+arm,BLUE,3.,true)
		for side in [-arm,arm]:
			draw_line(front+side,front+side-m.facing*11.,PAPER,2.,true)
	for m in g.mobs:
		var p:=m.old.lerp(m.pos,alpha)+off
		if g.boosted(m):
			var source:=g.amplifier.old.lerp(g.amplifier.pos,alpha)+off
			draw_dashed_line(source,p,PURPLE,1.6,5.)
			ring(p,m.radius+4,PURPLE,1.5)
		if m.kind=="flanker" and m.fire_at>g.song_frame:
			var end:=m.target+off
			draw_line(p,end,Color(RED,.14),2.*(m.radius+9.))
			draw_dashed_line(p,end,RED,2.,7.)
			ring(end,9,RED,1.7)
			ring(p,21,PAPER,2.,1.-float(m.fire_at-g.song_frame)/(2*Sim.QUARTER))

func boss_cues(off: Vector2) -> void:
	var g:=game
	var e:=g.encounter
	if e.launch>=0:
		var start:=e.charge_start+off
		var along:=e.charge_start.direction_to(e.charge_end)
		if g.frame<e.launch:
			var end:=e.charge_end+off
			var reach:=g.boss.radius+9.
			var side:=along.orthogonal()*reach
			var tracking:=e.tracking(g)
			var tint:=GOLD if tracking else RED
			draw_line(start,end,Color(tint,.08 if tracking else .14),2.*reach)
			for s in [-side,side]:
				if tracking: draw_dashed_line(start+s,end+s,tint,1.6,9.)
				else: draw_line(start+s,end+s,tint,2.,true)
			draw_line(start,end,tint,1.5,true)
			ring(end,19,tint,2.)
			ring(end,23,PAPER,2.,1.-float(e.launch-g.frame)/Sim.WARNING_TICKS)
		else:
			var end:=off+g.boss.pos
			draw_line(start,end,Color(RED,.48),2.*e.FIRE_RADIUS,true)
			draw_line(start,end,GOLD,5.,true)
			draw_line(start,end,PAPER,1.5,true)
		# Each pair of teeth marks the actual origin and direction of two shots.
		for tooth in e.teeth:
			var at:=tooth+off
			var ready:=clampf(float(g.frame-e.launch)/Sim.SHRED_TICK,0.,1.)
			var color:=GOLD.lerp(PAPER,ready)
			for direction in [along.orthogonal(),-along.orthogonal()]:
				var tip: Vector2=at+direction*(15.+10.*ready)
				for sign_x in [-1,1]:
					var tail: Vector2=tip-direction*7.+along*6.*sign_x
					draw_line(tail,tip,INK,4.,true)
					draw_line(tail,tip,color,2.,true)
			dot(at,5.,RED)
			dot(at,3.,color)
	if e.wave_at>=0:
		var at:=off+e.wave_center
		if g.frame<e.wave_at:
			ring(at,72,RED,2.,1.-float(e.wave_at-g.frame)/Sim.WARNING_TICKS)
			text("PULL" if e.pulling else "PUSH",at.x,at.y+83,12,PAPER,MID)
			for i in 8:
				var dir:=Vector2.from_angle(i*PI/4)
				var arrow:=at+dir*95.
				for s in [-1,1]:
					draw_line(arrow,arrow+dir*(9 if e.pulling else -9)+dir.orthogonal()*6*s,RED,2.,true)
		else:
			for i in (2 if e.double_wave else 1):
				var radius:=e.wave_radius-i*e.RING_GAP
				if radius<=0.: continue
				ring(at,radius,Color(RED,.26),e.RING_WIDTH*2.)
				if g.level==Sim.ORCHESTRA: ring(at,radius,Color(INK,.82),7.)
				ring(at,radius,RED,4.)
				ring(at,radius,PAPER,1.)

func damage_flash(player: Vector2, age: float) -> void:
	var impact:=1.-smoothstep(.06,.54,age)
	if impact<=0.: return
	var field:=Rect2(OFFSET,Sim.SIZE)
	var width:=3. if rig.simple else 6.
	draw_rect(field.grow(-width*.5),Color(RED,impact),false,width)
	if rig.simple: return
	# Fade each edge inwards, behind bullets and offscreen warnings.
	var corners:=[field.position,Vector2(field.end.x,field.position.y),field.end,Vector2(field.position.x,field.end.y)]
	var hot:=Color(RED,.55*impact)
	var clear:=Color(RED,0.)
	for i in 4:
		var a: Vector2=corners[i-1]
		var b: Vector2=corners[i]
		draw_polygon([a,b,b.lerp(field.get_center(),.31),a.lerp(field.get_center(),.31)],[hot,hot,clear,clear])
	for i in 4:
		var ray:=Vector2.from_angle(PI*.25+i*PI*.5)
		var start:=player+ray*(31.+24.*(1.-impact))
		draw_line(start,start+ray*18.,Color(RED,impact),5.,true)
		draw_line(start,start+ray*12.,Color(PAPER,impact),2.,true)

func damage_label(player: Vector2, age: float) -> void:
	var fade:=1.-smoothstep(.46,.85,age)
	if fade<=0.: return
	# Keep the loss readable even at a wall, clear of the chamber lights.
	var field:=Rect2(OFFSET,Sim.SIZE)
	var dy:=48. if rig.simple else 46.+14.*smoothstep(0.,.58,age)
	var x:=clampf(player.x,field.position.x+35.,field.end.x-35.)
	var y:=player.y+(dy if player.y<field.position.y+80. else -dy)
	box(x-28,y-12,56,24,Color(INK,fade))
	box(x-26,y-10,52,20,Color(RED,fade))
	text("-1 HP",x,y,16,Color(INK,fade),MID,true)

func arena() -> void:
	var g:=game
	var off:=OFFSET+(Vector2.ZERO if rig.simple else last_shake)
	deck(off)
	if g.warning>=0:
		var y:=off.y+g.warning
		var charge:=1.-float(2*Sim.BAR-g.song_frame%(2*Sim.BAR))/Sim.WARNING_TICKS
		box(20,y-27,800,54,Color(RED,.16+.19*charge))
		for direction in [-1.,1.]:
			var rail: float=y+27.*direction
			box(20,rail,800,1.45,RED)
			var bound: float=y+direction*26.*(1.-charge)
			box(20,bound,800,1.,Color(PAPER,.65*charge))
			for i in 40:
				var x:=22.+i*20.
				if i%10==0 or (i>4 and i<35 and i%2==0): continue
				draw_line(Vector2(x,rail),Vector2(x+5,rail-direction*5),Color(RED,.89),1.9,true)
		for i in 2:
			var x:=23 if i==0 else 816
			star(Vector2(x,y),18+charge*29,RED,.68+charge*.31)
	if g.boss and g.boss.hp>0: boss_cues(off)
	for l in g.trails:
		# Draw in arena coordinates, translating both ends by the shake offset.
		draw_set_transform(off)
		paint_trail(l)
		draw_set_transform(Vector2.ZERO)
	for orb in g.orbs: paint_orb(orb,off)
	enemy_cues(off)
	for m in g.incoming:
		var progress:=1.-(m.arrives_at-g.frame-alpha)/Sim.ARRIVAL_TICKS
		paint_arrival(m,off,progress)
	if g.boss and g.boss.hp>0 and g.frame<Sim.ARRIVAL_TICKS:
		paint_arrival(g.boss,off,(g.frame+alpha)/Sim.ARRIVAL_TICKS)
	for m in g.mobs: paint_enemy(m,off)
	particles(off)
	var player:=g.old.lerp(g.pos,alpha)+off
	var hurt_age:=Sim.HURT_TIME-g.hurt if g.state!="burst" else Sim.HURT_TIME
	if hurt_age<Sim.HURT_TIME: damage_flash(player,hurt_age)
	for shot in g.bullets:
		var q:=shot.old.lerp(shot.pos,alpha)+off
		var tail:=q-shot.vel.normalized()*15.
		draw_line(tail,q,Color(RED,.58),3.,true)
		image("halo",q,17,GOLD)
		dot(q,5,RED)
		dot(q,3,Color("fff6c1"))
	box(0,50,20,425,INK)
	box(820,50,20,425,INK)
	paint_player(player,off)
	if hurt_age<Sim.HURT_TIME: damage_label(player,hurt_age)
	if g.state=="burst" and g.boss:
		collapse(g.boss.pos+off,1.-g.finale)
	box(0,0,840,50,INK)
	box(0,475,840,50,INK)
	hud(hurt_age)
	if g.state=="play" and hovered()=="":
		var q:=g.aim+OFFSET
		var ready:=g.on_beat(g.nearest_beat())
		var radius:=6. if g.focused else 8.
		var charged:=g.charged()
		ring(q,radius,INK,4.)
		ring(q,radius,LIME if ready else PAPER,2 if ready else 1)
		dot(q,1.8,BLUE)
		if g.timed(): ring(q,radius+14*(1-fmod(g.song_seconds*2,1)),Color(LIME if ready else PAPER,.6),1)
		for v: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			var start:=q+v*(radius-2.)
			var end:=q+v*(radius+(8. if charged else 4.))
			draw_line(start,end,INK,3.)
			draw_line(start,end,GOLD if charged else PAPER,2.2 if charged else 1.2)

func spin_disc(at: Vector2, radius: float, col: Color, spin: float) -> void:
	if not rig.simple: image("halo",at,radius*1.55,Color(col,.43))
	ring(at,radius,Color(col,.75),1.6)
	ring(at,radius*.39,PAPER,1.4)
	for i in 3:
		var angle:=i*TAU/3.+spin
		draw_arc(at,radius*.76,angle,angle+1.42,12,col,3.,true)
		dot(at+Vector2.from_angle(angle)*radius*.76,2.,PAPER)

func module_icon(key: String, at: Vector2, size: float, tint: Color) -> void:
	draw_set_transform(at,0,Vector2.ONE*size/16.)
	match key:
		"fork":
			for side in [-1,1]:
				draw_polyline(PackedVector2Array([Vector2(-15,0),Vector2(-4,0),Vector2(5,side*10),Vector2(15,side*10)]),tint,3,true)
		"press":
			for side in [-1,1]:
				box(side*14-1.5,-12,3,24,tint)
				draw_polyline(PackedVector2Array([Vector2(side*10,-7),Vector2(side*3,0),Vector2(side*10,7)]),tint,3,true)
		"rail":
			for side in [-1,1]: box(-13,side*8-1.5,20,3,tint)
			draw_line(Vector2(-16,0),Vector2(16,0),tint,3,true)
			draw_polyline(PackedVector2Array([Vector2(10,-5),Vector2(16,0),Vector2(10,5)]),tint,3,true)
		"rattle":
			for i in 3:
				draw_line(Vector2(-14+i*11,10),Vector2(-8+i*11,-10),tint,5,true)
		"vinyl":
			ring(Vector2.ZERO,14,tint,2.5)
			ring(Vector2.ZERO,9,tint,2.,.65)
			dot(Vector2.ZERO,4,tint)
		"buckshot":
			for i in 3:
				for j in i+1: dot(Vector2(i*12-12,(j-.5*i)*11),3.5,tint)
	draw_set_transform(Vector2.ZERO)

func health_meter(hurt_age: float) -> void:
	var g:=game
	var low:=g.hp<=2
	var tint: Color=RED if g.hp<=1 else (GOLD if low else LIME)
	var hit:=1.-smoothstep(.12,.68,hurt_age)
	var accent:=tint.lerp(RED,hit)
	draw_colored_polygon([Vector2(20,13),Vector2(23,10),Vector2(26,10),Vector2(29,13),
		Vector2(32,10),Vector2(35,10),Vector2(38,13),Vector2(38,17),Vector2(29,25),Vector2(20,17)],accent)
	text("LOW HP" if low else "HEALTH",43,17,15,accent if low else PAPER,LEFT,true)
	text("%d/%d"%[g.hp,g.max_hp],130,17,16,PAPER,RIGHT)
	var step:=113./g.max_hp
	for i in g.max_hp:
		var x:=20.+i*step
		box(x,29,step-3.,12,accent if i<g.hp else Color("313a3f"))
		if i==g.hp and hit>0.:
			box(x,29,(step-3.)*hit,12,RED.lerp(PAPER,hit))

func hud(hurt_age: float) -> void:
	var g:=game
	health_meter(hurt_age)
	text("%02d  /  %s  /  %s"%[g.level,g.genre(),"BOSS" if g.boss else "SET %02d"%(g.wave+1)],144,17,10,g.accent())
	text(g.room_name(),144,34,14,PAPER,LEFT,true)
	if g.boss:
		var percent:=maxf(0,float(g.boss.hp)/g.boss_health())
		text("CORE   %d%%"%ceili(percent*100),420,17,11,RED,MID)
		box(324,30,192,5,Color("3e2530"))
		box(324,30,192*percent,5,RED)
	else: xp_meter()
	text("GOD MODE" if g.god_mode else ("TEST RUN" if g.test_run else "SCORE"),606,16,9,GOLD if g.test_run else GREY)
	text("%06d"%g.score,606,33,16)
	if g.chain>0 and g.streak>1: text("x%d"%g.streak,676,32,14,GOLD)
	# Six chambers stay in slot order, with one timing arc per spent round.
	var hub:=Vector2(46,500)
	dot(hub,23,Color("161e27"))
	ring(hub,22,Color("48535d"),1.)
	dot(hub,5,INK)
	ring(hub,4,GREY,1.)
	draw_line(hub-Vector2(2,-2),hub+Vector2(2,-2),GREY,1.2)
	for i in 6:
		var seat:=hub+Vector2.UP.rotated(i*TAU/6.)*14.
		dot(seat,6.,INK)
		if i>=g.capacity:
			ring(seat,4.,Color("313941"),1.)
			continue
		var spent:=false
		for l in g.trails:
			if l.slot!=i: continue
			spent=true
			var phase:=fposmod((g.song_seconds+alpha*Sim.DT)*8-l.beat,g.period())/g.period()
			ring(seat,4.7,Color(l.pattern.tint,.34),1.4)
			ring(seat,4.7,l.pattern.tint,1.6,phase)
			if l.synced: dot(seat,1.9,LIME)
			if l.flash>0: image("halo",seat,11.,Color(l.pattern.tint,l.flash*4.))
		if not spent:
			var charge:=now-loaded_at[i]
			if charge<.34 and not rig.simple:
				image("halo",seat,16.,Color(LIME,1.-charge/.34))
				ring(seat,6.+charge*19.,Color(LIME,1.-charge/.34),1.35)
			dot(seat,4.6,LIME)
			dot(seat,2.3,Color("6a8420"))
			dot(seat,1.4,PAPER)
	text("%d LOADED"%(g.capacity-g.trails.size()),81,495,11,LIME)
	text("%d LOOPING"%g.trails.size(),81,509,11,BLUE)
	box(177,485,1,31,Color("34404a"))
	text("PULSE",191,501,19,BLUE,LEFT,true)
	for i in Sim.Pulse.LIMIT:
		var at:=Vector2(277+i*32,501)
		var key:=g.modules[i] if i<g.modules.size() else ""
		var col:=Color(g.catalog.modules[key].color) if key!="" else Color("34404a")
		draw_rect(Rect2(at-Vector2(12,12),Vector2(24,24)),col,false,1.)
		if key!="": module_icon(key,at,8.,col)
	for i in 16:
		var x:=416+i*13+floori(i/4.0)*4
		box(x,498,10,7,Color("717f87") if i%4==0 else Color("303a41"))
		for l in g.trails:
			if (l.beat-i)%g.period()==0: box(x,494,10,14,l.pattern.tint)
		if i%4==0: box(x,489,10,2,Color(LIME,1 if i==roundi(g.song_seconds*2)*4%16 else .26))
		if i==g.step%16: box(x,513,10,2,LIME)
	text("120 BPM",649,496 if g.charged() else 501,10,PAPER)
	if g.charged():
		text("CHARGED",649,509,10,GOLD)
		box(649,517,42.*minf(1.,(g.charged_until-g.song_seconds)*2./g.charge_beats()),2,GOLD)
	var compact:=g.build.size()>4
	var columns:=maxi(4,ceili(g.build.size()*.5))
	for i in g.build.size():
		var key:=g.build[i]
		var icon_pos:=Vector2(720+(i%columns)*(112./columns),490+22*floori(float(i)/columns)) if compact else Vector2(723+i*28,501)
		mod_icon(key,icon_pos,9 if columns==6 else (10 if compact else 11),Color(g.catalog.mods[key].color))
