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

func paint_enemy(m: Sim.Actor, off: Vector2, position_on_deck:=m.old.lerp(m.pos,alpha)) -> void:
	if m.kind=="boss": return
	var at:=position_on_deck+off
	var t:=game.seconds+alpha*Sim.DT
	var a:=at.angle_to_point(game.pos+off)
	var idx:=0
	if m.kind=="bug": idx=posmod(int(t*19+m.pos.x*.06),8)
	if m.kind=="gun": a+=t
	var tint:=GOLD if m.kind=="gun" else RED
	var away:=game.pos.direction_to(at-off)
	var shadow:=at+Vector2.DOWN*4+away*4
	image("halo",shadow,m.radius*2.,Color(Color.BLACK,.88))
	dot(shadow,m.radius*.91,Color("03061091"))
	draw_set_transform(at,a)
	image(m.kind+str(idx),Vector2.ZERO,m.radius*3)
	match m.kind:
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
	if game.level!=Sim.SYNTH:
		var pulse:=0. if rig.simple else exp(-fmod(t,.5)*11.)
		var radius:=m.radius*(1.15+.085*pulse)
		var size:=Vector2.ONE*radius
		match m.kind:
			"bug": size*=1.19
			"dart": size*=Vector2(1.64,.72)
			"gun","tank": size*=.79
		if game.level==Sim.METAL:
			draw_set_transform(at,a+t*3.1 if not rig.simple else a)
		image("halo",Vector2.ZERO,radius*1.82,Color(game.accent(),.37+.26*pulse))
		draw_texture_rect(SHELLS[game.level-1],Rect2(-size,size*2.),false)
	if m.flash>0: dot(Vector2.ZERO,m.radius,Color(PAPER,m.flash*6*rig.FLASH_GAIN))
	draw_set_transform(Vector2.ZERO)
	if m.kind=="gun": ring(at,20,GOLD,1.7,clampf(1-m.clock/2.35,0,1))
	if m.kind in ["gun","tank"]:
		for i in m.hp: box(at.x-Sim.STATS[m.kind][1]*3.5+i*7,at.y-m.radius-6,5,2,tint)

func paint_player(at: Vector2, off: Vector2) -> void:
	var g:=game
	var col: Color=Sim.COLORS[g.selected]
	var angle:=at.angle_to_point(g.aim+off)
	image("halo",at+Vector2.DOWN*5.,34,Color.BLACK)
	image("halo",at,40,Color(LIME,.19))
	ring(at,21,INK,2.6)
	ring(at,21,LIME,1.5,1-maxf(0,g.cooldown)/(.31 if "cut" in g.build else .52))
	if g.invulnerable>0 and not benchmark: ring(at,24,BLUE if g.dash_left>0 else RED,1.6)
	draw_set_transform(at,angle)
	draw_line(Vector2(26,0),Vector2(79,0),col,1.1,true)
	if g.selected==1:
		for i in [-1,1]: draw_line(Vector2(27,i*7),Vector2(74,i*21),PURPLE,1,true)
	var thrust: float=11.+sin(now*50.)*2.+g.moving.length()*5.+(19. if g.dash_left>0 else 0.)
	image("halo",Vector2(-18,0),thrust+4.,Color(LIME,.65))
	for side in [-1,1]:
		var y: float=side*3.
		draw_colored_polygon(PackedVector2Array([Vector2(-15,y-2),Vector2(-15-thrust,y),Vector2(-15,y+2)]),LIME)
		draw_line(Vector2(-16,y),Vector2(-16-thrust*.6,y),PAPER,1.,true)
	var recoil:=clampf(g.recoil*55,0,6)
	box(4,-5,24-recoil,10,INK)
	box(10,-3,16-recoil,6,GREY)
	box(10,-3,16-recoil,1.5,PAPER)
	box(18-recoil,-4,6,8,INK)
	box(20-recoil,-4,2.5,8,col)
	image("skiff",Vector2.ZERO,28.)
	image("halo",Vector2(4,0),9.,Color(LIME,.25))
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
	var col: Color=Sim.COLORS[l.ammo]
	var f:=l.flash/.18*rig.FLASH_GAIN*(.47 if rig.simple else 1.)
	var phase:=fposmod((game.seconds+alpha*Sim.DT)*8-l.beat,game.period())/game.period()
	var width:=1.16+f*(7 if "heavy" in game.build else 3)
	for tip in l.ends:
		var axis:=l.origin.direction_to(tip)
		draw_line(l.origin,tip,Color(col,.07+f*.16),5+f*19)
		if l.ammo==2: draw_dashed_line(l.origin,tip,col,width,10)
		else: draw_line(l.origin,tip,Color(col,.72+f*.28),width,true)
		if f>.03:
			draw_line(l.origin,tip,Color(col,f*.48),width*2.1,true)
			draw_line(l.origin,tip,Color(PAPER,minf(rig.FLASH_GAIN,f*2)),1+f*2,true)
			if not rig.simple:
				var arc:=PackedVector2Array([l.origin])
				var segments:=ceili(l.origin.distance_to(tip)/13.)
				for i in range(1,segments):
					var d:=sin(19.1*i+now*46.)*sin(i*4.7+now*53.)
					arc.append(l.origin.lerp(tip,float(i)/segments)+axis.orthogonal()*d*10.*f)
				arc.append(tip)
				draw_polyline(arc,Color(PAPER,f*.74),1.,true)
		if "gravity" in game.build and phase>.55: draw_line(l.origin,tip,Color(PURPLE,.09),(1-phase)*155)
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
			"ring": ring(at,maxf(.1,float(f.data)*(1-a*a)),color,1.8)
			"beam":
				var end: Vector2=f.data+off
				if f.color==PURPLE and not rig.simple:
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
	var left:=clampf((orb.expires_at-game.frame-alpha)/Sim.ORB_LIFETIME,0.,1.)
	var pulse:=0. if rig.simple else exp(-fmod(game.seconds,.5)*10.)
	var rim:=MINT if left>.25 else GOLD
	image("halo",at,22.+3.*pulse,Color(MINT,.58+.21*pulse))
	dot(at,11.,Color("061211e0"))
	ring(at,10.,Color(MINT,.24),1.)
	ring(at,10.,rim,1.7,left)
	xp_note(at)

func xp_bar(x: float, y: float, width: float, height: float, flash:=false) -> void:
	var goal:=game.xp_goal()
	var spacing:=width/goal
	# Preserve each pickup's width on long bars and mark every fifth orb.
	for i in goal:
		var gap:=2. if goal<=20 or (i+1)%5==0 else 0.
		var tint:=MINT if i<game.xp else Color("23393a")
		if flash and i==game.xp-1: tint=PAPER
		box(x+i*spacing,y,spacing-gap,height,tint)

func xp_meter() -> void:
	var g:=game
	var goal:=g.xp_goal()
	xp_note(Vector2(331,17))
	text("XP  %d / %d"%[g.xp,goal],344,17,11,MINT)
	var label:="BOSS"
	match g.set_reward():
		"reward": label="+1 SHOT"
		"draft": label="UPGRADE"
	if g.level==1 and g.wave==0 and g.xp==0: label="COLLECT ORBS"
	text(label,516,17,10,GREY,RIGHT)
	var flash:=not rig.simple and g.frame-g.last_pickup<Sim.STEP
	xp_bar(324,30,194,6,flash)

func arena() -> void:
	var g:=game
	var off:=OFFSET+(Vector2.ZERO if rig.simple else last_shake)
	deck(off)
	if g.warning>=0:
		var y:=off.y+g.warning
		var charge:=clampf((fposmod(g.seconds+alpha*Sim.DT,4.)-2.875),0.,1.)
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
	for l in g.trails:
		# Draw in arena coordinates, translating both ends by the shake offset.
		draw_set_transform(off)
		paint_trail(l)
		draw_set_transform(Vector2.ZERO)
	for orb in g.orbs: paint_orb(orb,off)
	for m in g.mobs: paint_enemy(m,off)
	for shot in g.bullets:
		var q:=shot.old.lerp(shot.pos,alpha)+off
		var tail:=q-shot.vel.normalized()*15.
		draw_line(tail,q,Color(RED,.58),3.,true)
		image("halo",q,17,GOLD)
		dot(q,5,RED)
		dot(q,3,Color("fff6c1"))
	particles(off)
	box(0,50,20,425,INK)
	box(820,50,20,425,INK)
	var player:=g.old.lerp(g.pos,alpha)+off
	paint_player(player,off)
	if g.hurt>0: draw_rect(Rect2(OFFSET+Vector2(4,4),Sim.SIZE-Vector2(8,8)),Color(RED,g.hurt*1.8*rig.FLASH_GAIN),false,8)
	if g.state=="burst" and g.boss:
		collapse(g.boss.pos+off,1.-g.finale)
	box(0,0,840,50,INK)
	box(0,475,840,50,INK)
	hud()
	if g.state=="play" and hovered()=="":
		var q:=g.aim+OFFSET
		var ready:=g.timed() and absf(g.seconds-roundf(g.seconds*2)*.5)<=Sim.BEAT_WINDOW
		ring(q,8,INK,4.)
		ring(q,8,LIME if ready else PAPER,2 if ready else 1)
		dot(q,1.8,Sim.COLORS[g.selected])
		if g.timed(): ring(q,8+14*(1-fmod(g.seconds*2,1)),Color(LIME if ready else PAPER,.6),1)
		for v in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			draw_line(q+v*6,q+v*12,INK,3.)
			draw_line(q+v*6,q+v*12,PAPER,1.2)

func hud() -> void:
	var g:=game
	text("SIXTRACK",20,19,20,PAPER,LEFT,true)
	var pip_width:=minf(12.,110./g.max_hp)
	for i in g.max_hp: box(21+i*pip_width,33,pip_width-2,5,LIME if i<g.hp else Color("313a3f"))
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
			var phase:=fposmod((g.seconds+alpha*Sim.DT)*8-l.beat,g.period())/g.period()
			ring(seat,4.7,Color(Sim.COLORS[l.ammo],.34),1.4)
			ring(seat,4.7,Sim.COLORS[l.ammo],1.6,phase)
			if l.synced: dot(seat,1.9,LIME)
			if l.flash>0: image("halo",seat,11.,Color(Sim.COLORS[l.ammo],l.flash*4.))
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
	if g.available()==1:
		text("PULSE",199,502,16,BLUE,LEFT,true)
		if not g.timed(): text("WASD / MOVE",287,502,10,GREY)
	else:
		var width:=210.0/g.available()
		for i in g.available():
			var col: Color=Sim.COLORS[i]
			var r:=Rect2(184+i*width,485,width-3,32)
			buttons.append({"rect":r,"key":"ammo%d"%i})
			draw_rect(r,col if i==g.selected else Color("171d23"))
			text("%d %s"%[i+1,g.catalog.ammo[i].name.to_upper()],r.get_center().x,501,12,INK if i==g.selected else col,MID,true)
	if not g.timed():
		text("CLICK  /  SHOOT",535,502,11)
		text("SPACE  /  DASH",818,502,11,LIME,RIGHT)
		return
	for i in 16:
		var x:=416+i*13+floori(i/4.0)*4
		box(x,498,10,7,Color("717f87") if i%4==0 else Color("303a41"))
		for l in g.trails:
			if (l.beat-i)%g.period()==0: box(x,494,10,14,Sim.COLORS[l.ammo])
		if i%4==0: box(x,489,10,2,Color(LIME,1 if i==roundi(g.seconds*2)*4%16 else .26))
		if i==g.step%16: box(x,513,10,2,LIME)
	text("120 BPM",649,496,10,PAPER)
	text("AUTO" if "auto" in g.build else "SEMI",649,509,10,LIME if "auto" in g.build else GREY)
	if g.build.is_empty() and g.available()>1: text("Q / CYCLE AMMO",818,502,10,PAPER,RIGHT)
	var compact:=g.build.size()>4
	var columns:=maxi(4,ceili(g.build.size()*.5))
	for i in g.build.size():
		var key:=g.build[i]
		var icon_pos:=Vector2(720+(i%columns)*(112./columns),490+22*floori(float(i)/columns)) if compact else Vector2(723+i*28,501)
		image("mod_"+key,icon_pos,9 if columns==6 else (10 if compact else 11),Color(g.catalog.mods[key].color))
