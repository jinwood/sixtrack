extends "res://src/controller.gd"

const PITCHES:=["A2","E3","G3","A3","C4","E4"]
const SOUND_BARS:={"Swell":[1,2,4,6,8],"Ratchet":[7,1,7,1,7],"Slide":[2,2,5,8,8],"Chord":[8,8,1,8,8]}
const SOUND_HINTS:={"Swell":"Hits harder each repeat","Ratchet":"Repeats hit three times","Slide":"Grazes enemies beside it","Chord":"Stronger with more loops"}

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
	if key=="halo": col.a*=.3 if rig.simple else .46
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
	var p:=rect.position
	var e:=rect.end
	var c:=rect.get_center()
	if primary:
		var shape:=PackedVector2Array([p,e-Vector2(0,rect.size.y),e-Vector2(0,10),e-Vector2(10,0),Vector2(p.x,e.y)])
		draw_colored_polygon(shape,PAPER if active else color)
		text(msg,p.x+13,c.y,18,palette.night,LEFT,true)
		text("ENTER  >",e.x-14,c.y,10,palette.night,RIGHT)
	elif key=="colour":
		text(msg,c.x,c.y,11,PAPER if active else color,MID)
	elif game.state=="home" and rect.size.x>100.:
		if active: draw_rect(rect,Color(palette.beam,.11))
		box(p.x,c.y-4,2,8,palette.beam if active else DIM)
		text(msg,p.x+14,c.y,11,palette.beam if active else color)
		text(">",e.x-12,c.y,12,palette.beam if active else GREY,RIGHT)
	else:
		draw_rect(rect,Color(palette.beam,.12) if active else palette.night)
		draw_rect(rect,palette.beam if active else DIM,false,1.)
		text(msg,c.x,c.y,10,palette.beam if active else color,MID)

# Faceted shells keep the centre dark so the silhouette survives crossing a trace.
func facet(path: PackedVector2Array, tint: Color, width:=1.7) -> void:
	draw_colored_polygon(path,palette.night.lerp(tint,.13))
	path.append(path[0])
	draw_polyline(path,tint,width,true)

func paint_arrival(m: Sim.Actor, off: Vector2, progress: float) -> void:
	var at:=m.old.lerp(m.pos,alpha)+off
	var tint:=shell_tint(m.kind)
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
			image("halo",at,r*1.7,Color(tint,.25+.25*lock))
		# Assemble the actual shell inside the countdown, without its weapon HUD.
		paint_enemy(m,off,m.pos,.4+.6*lock)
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
	if m.kind=="boss" or m.hp<=0: return
	var at:=position_on_deck+off
	var t:=game.song_seconds+alpha*Sim.DT
	var angle:=Shell.heading(m,position_on_deck,game.pos,t)
	var tint:=shell_tint(m.kind)
	if not rig.simple:
		image("halo",at,m.radius*3.*size_scale,Color(tint,.51))
		var tail:=-m.vel*.12
		if tail.length()>4.:
			draw_line(at,at+tail.limit_length(34.),Color(tint,.44),2.,true)
	draw_set_transform(at,angle,Vector2.ONE*size_scale)
	dot(Vector2.ZERO,m.radius*.78,palette.night)
	for face in Shell.faces(m,t,rig.simple,game.level):
		facet(face,tint,2. if m.kind=="tank" else 1.7)
	match m.kind:
		"bug": draw_line(Vector2(-5,0),Vector2(5,0),palette.night,3.,true)
		"flanker": draw_polyline([Vector2(-16,-9),Vector2(-11,0),Vector2(-16,9)],PAPER,1.5,true)
		"gun","tank": ring(Vector2.ZERO,5.,tint,1.6)
		"shield": draw_polyline([Vector2(2,-9),Vector2(10,0),Vector2(2,9)],PAPER,1.8,true)
		"shifter":
			var progress:=float(game.bar_tick())/game.bar_length
			for side in [-1,1]:
				var w:=7.*(progress if side>0 else 1.-progress)
				if w>.1: draw_colored_polygon([Vector2(-w,side*9),Vector2(w,side*9),Vector2(0,side*(9-w))],GOLD)
		"amp":
			for i in 6: dot(Vector2.from_angle(i*PI/3.+t)*16.,2.,tint)
			ring(Vector2.ZERO,11.,tint,1.7)
	# Keep each enemy's threat silhouette while changing the inner voice.
	match game.level:
		Sim.TRANCE:
			facet([Vector2(5,0),Vector2(-3,-4),Vector2(-3,4)],tint,1.2)
		Sim.DARK_BREAKBEAT:
			for i in 3: box(-5+i*4,-2-i,2,4+i*2,tint)
		Sim.DUB_TECHNO:
			for i in [-1,1]: draw_line(Vector2(-4,i*4),Vector2(4,-i*4),tint,1.6,true)
		Sim.DUBSTEP:
			ring(Vector2.ZERO,5.+(.0 if rig.simple else 2.*exp(-fmod(t,.5)*11.)),tint,1.3)
		Sim.ORCHESTRA:
			facet([Vector2(6,0),Vector2(0,4),Vector2(-6,0),Vector2(0,-4)],tint,1.3)
		_: dot(Vector2.ZERO,3.3,tint)
	dot(Vector2.ZERO,1.6,PAPER)
	if m.kind=="tank" and not game.mode.odd_time and game.state!="soundcheck":
		# The two halves pull apart ahead of beats two and four.
		var beat:=game.nearest_beat()
		var open:=game.tank_open(beat) and game.on_beat(beat)
		var time:=game.song_seconds-game.offset_ms*.001
		var phase:=fposmod(time,1.)
		var spread:=1. if open else 0.
		if not rig.simple and phase<.5: spread=smoothstep(.25,.5-Sim.BEAT_WINDOW,phase)
		if open:
			dot(Vector2.ZERO,6.,GOLD)
			dot(Vector2.ZERO,3.,PAPER)
		for side in [-1.,1.]:
			var x: float=side*(3.+6.*spread)
			draw_line(Vector2(x,-5),Vector2(x,5),INK,4.,true)
			draw_line(Vector2(x,-5),Vector2(x,5),GOLD if open else tint,2.,true)
	if m.flash>0.: dot(Vector2.ZERO,m.radius,Color(PAPER,m.flash*(2. if rig.simple else 6.)))
	draw_set_transform(Vector2.ZERO)
	if size_scale<1.: return
	var pips:=ceili(m.hp)-1
	for i in pips:
		var a:=angle+PI*.72+i*TAU/pips
		var fill:=minf(1.,m.hp-1.-i)
		draw_arc(at,m.radius+1.,a,a+minf(1.2,TAU/pips-.2)*fill,12,Color("ffe5bf"),1.5,true)
	if "slow" in game.build:
		for i in 2: box(at.x-3+i*4,at.y+m.radius+1,2,4,PURPLE)
	if m.kind=="shifter":
		ring(at,21,GOLD,1.8,float(game.bar_tick())/game.bar_length)
		box(at.x-14,at.y-37,28,14,INK)
		text("5/8",at.x,at.y-30,11,GOLD,MID)
	if m.kind=="gun" and game.state!="soundcheck":
		var left:=m.fire_at-game.song_frame
		ring(at,20,tint,1.7,clampf(1.-float(left)/Sim.GUN_PERIOD,0.,1.))
		if left>0 and left<=Sim.QUARTER:
			var aim:=at.direction_to(game.pos+off)
			draw_line(at+aim*16.,at+aim*26.,PAPER,2.,true)

func paint_wake(at: Vector2, off: Vector2) -> void:
	# Follow the actual turn independently of the weapon's aim.
	var prev:=at
	var normal:=game.velocity.normalized().orthogonal()*8.
	for i in wake.size():
		var point:=wake[i]+off
		if prev.distance_squared_to(point)<.1: continue
		var side:=point.direction_to(prev).orthogonal()*8.
		var strength:=1.-float(i)/wake.size()
		var tint:=Color(GOLD if game.frame<game.snap_until else (MINT if game.frame<game.reverse_until else BLUE),.78*strength)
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
		if pattern.blade=="" and pattern.angles.size()>1:
			var axis:=Vector2.from_angle(side*pattern.angles.back())
			draw_line(axis*10.,axis*(nose+2),INK,6.,true)
			draw_line(axis*11.,axis*(nose+1),PURPLE,3.,true)
			dot(axis*nose,1.6,PAPER)
	box(6,-width-1.5,nose-5,width*2+3,INK)
	box(7,-width,nose-8,width*2,palette.night.lerp(palette.beam,.34))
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
			box(15+i*3,-width-1,2,width*2+2,palette.night.lerp(GOLD,.32).lerp(hot,.45+charge*.55))
		if charge>0.: image("halo",Vector2(18,0),15,Color(GOLD,charge*.6))
	if pattern.blade=="saber":
		draw_arc(Vector2.ZERO,nose,-.91,.91,20,INK,8.,true)
		draw_arc(Vector2.ZERO,nose,-.91,.91,20,col,5.,true)
		draw_arc(Vector2.ZERO,nose+1.,-.76,.76,20,PAPER,1.5,true)
	elif pattern.blade=="lance":
		facet([Vector2(nose-7,-7),Vector2(nose+18,0),Vector2(nose-7,7),Vector2(nose-3,0)],col,1.5)
		draw_line(Vector2(nose,0),Vector2(nose+12,0),PAPER,2.,true)
	skiff()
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

func skiff() -> void:
	# Split tuning fork around the shared weapon and its upgrade attachments.
	for s in [-1,1]:
		facet([Vector2(18,s*4),Vector2(-14,s*14),Vector2(-10,s*4),Vector2(3,0)],PAPER,2.)
		draw_line(Vector2(-9,s*10),Vector2(8,s*5),LIME,2.,true)
	facet([Vector2(-12,-5),Vector2(0,-7),Vector2(10,0),Vector2(0,7),Vector2(-12,5),Vector2(-7,0)],palette.night)
	draw_polyline([Vector2(-4,-5),Vector2(4,0),Vector2(-4,5)],LIME,3.,true)

func upgrade_ink(key: String) -> Color:
	# Keep the blue and violet upgrade families distinct in every palette.
	var col:=Color(game.catalog.mods[key].color)
	return Color("69caff") if col==BLUE else col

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
	var pattern:=Sim.Pulse.new(g.modules,g.focused,g.weapon)
	var col:=pattern.tint
	var angle:=at.angle_to_point(g.aim+off)
	var speed:=g.velocity.length()/g.run_speed()
	image("halo",at,38,Color.BLACK)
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
		if g.dash_to_cursor: target_point=target_point.clamp(Sim.EDGE,g.world_size-Sim.EDGE)
		var endpoint:=g.pos+(target_point-g.pos).limit_length(g.dash_range())
		ring(off+endpoint.clamp(Sim.EDGE,g.world_size-Sim.EDGE),5.,Color(LIME,.7),1.1)
	draw_set_transform(at,angle)
	var sight:=142. if g.focused else 79.
	if pattern.blade=="saber":
		draw_arc(Vector2.ZERO,pattern.reach,-pattern.angles.back(),pattern.angles.back(),32,Color(col,.65),1.3,true)
	elif pattern.blade=="lance":
		draw_line(Vector2(45,0),Vector2(pattern.reach,0),Color(col,.72),1.,true)
		draw_line(Vector2(pattern.reach,-4),Vector2(pattern.reach,4),col,1.,true)
	else:
		for offset in ([0.] if pattern.groove>0. else pattern.angles):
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
	var next:=game.next_slot()
	for l in game.trails: used|=1<<l.slot
	for i in game.capacity:
		var dir:=Vector2.UP.rotated((i-(game.capacity-1)*.5)*.285)
		var seat:=at+dir*26.
		if i==next: ring(seat,4.4,PAPER,1.)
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

func paint_orbit(l: Sim.Trail) -> void:
	var o:=l.orbit
	var col:=l.pattern.tint
	var strength:=l.flash/.18
	var deployed:=o.elapsed>=o.arrival
	var phase:=fposmod((game.song_frame+alpha)/Sim.STEP-l.beat,game.period())/game.period()
	var size:=l.radius
	if deployed and o.points.size()>1:
		# Keep adjacent records distinct. Show their full overlapping reach
		# behind them, even on a focused Buckshot groove with Overdrive.
		size=minf(size,o.radius*sin(PI/o.points.size())*.9)
		if size<l.radius:
			ring(o.center,o.radius,Color(col,.09),2.*minf(l.radius,o.radius))
			ring(o.center,o.radius+l.radius,Color(col,.22),1.)
			ring(o.center,o.radius-l.radius,Color(col,.22),1.)
	# This thin line is the reclaim surface. Only the moving records cut.
	ring(o.center,o.radius,Color(INK,.7),3.)
	ring(o.center,o.radius,Color(col,.56+strength*.35),1.2)
	if not rig.simple:
		ring(o.center,o.radius-4.,Color(col,.22),.75)
		if "gravity" in game.build and phase>.55: ring(o.center,o.radius,Color(PURPLE,.14),10.)
	dot(o.center,3.,INK)
	dot(o.center,1.6,col)
	ring(o.center,7.,Color(GOLD if l.synced else (MINT if l.offbeat else col),.85),1.35,phase)
	for i in (o.points.size() if deployed else 1):
		var at:=o.previous[i].lerp(o.points[i],alpha)
		var signum:=o.signs[i]
		if not deployed:
			var tail:=(at-l.origin).limit_length(44.)
			draw_line(at-tail,at,Color(col,.56),2.,true)
		elif not rig.simple and o.points.size()<=6:
			var angle:=o.center.angle_to_point(at)
			for j in 4:
				var a:=angle-signum*.21*j
				draw_arc(o.center,o.radius,minf(a,a-signum*.21),maxf(a,a-signum*.21),6,Color(col,.55-.12*j),3.,true)
		var spin:=0. if rig.simple else (o.elapsed+alpha)*.12*signum
		spin_disc(at,size,col if game.frame>=o.ready[i] else col.darkened(.4),spin)

func paint_blade(l: Sim.Trail, returning: float) -> void:
	var col:=l.pattern.tint
	var power:=l.flash/.18
	var flash:=power*(.45 if rig.simple else 1.)
	var start:=l.origin
	var edge: Vector2
	if l.pattern.blade=="saber":
		# Join the actual clipped spokes so the arc also fits at a wall.
		var rim:=PackedVector2Array([l.ends[0]])
		for i in range(1,l.ends.size()):
			var a:=l.ends[i-1]-start
			var b:=l.ends[i]-start
			if is_equal_approx(a.length(),l.pattern.reach) and is_equal_approx(b.length(),l.pattern.reach):
				for j in range(1,5): rim.append(start+a.slerp(b,j*.2))
			rim.append(l.ends[i])
		var fan:=rim.duplicate()
		fan.append(start)
		draw_colored_polygon(fan,Color(col,.055+.20*flash))
		for tip in [rim[0],rim[-1]]:
			draw_line(start,tip,Color(col,.58),1.2,true)
		draw_polyline(rim,Color(col,.72),1.6+flash*4.,true)
		var u:=(.5 if rig.simple else 1.-power*power)*(rim.size()-1)
		var segment:=mini(int(u),rim.size()-2)
		edge=rim[segment].lerp(rim[segment+1],u-segment)
		if flash>0.:
			draw_line(start,edge,Color(col,.46*flash),l.radius*2.,true)
			draw_line(start,edge,Color(PAPER,flash),2.6,true)
		if returning>=0.:
			for i in rim.size(): rim[i]=rim[i].lerp(start,returning)
			draw_polyline(rim,Color(PAPER,.7),1.2,true)
	else:
		var end:=l.ends[0]
		var arm:=l.axis.orthogonal()*(4.+flash*l.radius)
		var base:=start.lerp(end,.74)
		var spear:=PackedVector2Array([start,base+arm,end,base-arm,start])
		draw_colored_polygon(spear,Color(col,.12+.32*flash))
		draw_polyline(spear,Color(col,.8),1.3,true)
		edge=l.impacts[0] if flash>0. else end
		if flash>0.:
			draw_line(start,edge,Color(PAPER,flash),2.8,true)
		if returning>=0.:
			var at:=end.lerp(start,returning)
			draw_line(at-arm,at+arm,PAPER,1.5,true)
	if flash>0.:
		image("halo",edge,25.,Color(col,flash))
		dot(edge,2.6,Color(PAPER,flash))

func pluck_cue(l: Sim.Trail) -> void:
	# Mark the nearest playable point, even on a fan, blade or record groove.
	if not l.cleared or l.plucked: return
	var beat:=game.nearest_beat()
	if game.song_seconds>game.beat_time(beat)+Sim.BEAT_WINDOW: beat=game.next_kick(beat)
	if not game.pluck_available(l,beat): return
	var at:=l.nearest(game.pos)
	var distance:=at.distance_to(game.pos)
	if distance>145.: return
	var playable:=game.on_beat(beat)
	var fade:=1.-smoothstep(95.,145.,distance)
	var axis:=at.direction_to(game.pos)
	var side:=axis.orthogonal()*5.
	var lead:=clampf((game.beat_time(beat)-game.song_seconds-Sim.BEAT_WINDOW)*3.,0.,1.)
	var gap:=14. if not l.orbit and at.distance_to(l.origin)<13. else 5.
	if not rig.simple: gap+=8.*lead
	for signum in [-1.,1.]:
		var tip: Vector2=at+axis*gap*signum
		var back: Vector2=tip+axis*5.*signum
		var shape:=PackedVector2Array([back-side,tip,back+side])
		draw_polyline(shape,Color(INK,fade),4.,true)
		draw_polyline(shape,Color(PAPER if playable else MINT,fade),2.,true)
	if playable: dot(at,3.,MINT)

# Show which module a loop carries. Swell fills its ring as it grows.
func module_mark(l: Sim.Trail) -> void:
	if not game.sound_modules.has(l.slot): return
	var key:=game.sound_modules[l.slot]
	var tint: Color=Sim.SOUND_MODULES[key]
	var at:=l.orbit.center if l.orbit else l.origin
	ring(at,15.,Color(tint,.3),2.)
	ring(at,15.,tint,2.,minf(1.,float(l.repeats)/Sim.SWELL_CAP) if key=="Swell" else 1.)
	if l.flash>0.: image("halo",at,30.,Color(tint,l.flash/.18*rig.FLASH_GAIN))

func paint_trail(l: Sim.Trail) -> void:
	module_mark(l)
	if l.orbit:
		paint_orbit(l)
		return
	var phase:=fposmod((game.song_seconds+alpha*Sim.DT)*8-l.beat,game.period())/game.period()
	# The ring counts the full cycle. Send the marker home in its final half.
	var returning:=phase*2.-1.
	if l.pattern.blade!="": paint_blade(l,returning)
	else: paint_beams(l,phase,returning)
	var col:=l.pattern.tint
	image("halo",l.origin,20,Color(col,.4))
	dot(l.origin,9,INK)
	ring(l.origin,7,col)
	ring(l.origin,11,col,1.6,phase)
	if l.synced:
		draw_colored_polygon(PackedVector2Array([l.origin+Vector2.UP*5,l.origin+Vector2.RIGHT*5,l.origin+Vector2.DOWN*5,l.origin+Vector2.LEFT*5]),LIME)
	elif l.offbeat:
		for side in [-1,1]: box(l.origin.x+side*3-1,l.origin.y-3,2,6,MINT)
	else: dot(l.origin,3,col)

func paint_beams(l: Sim.Trail, phase: float, returning: float) -> void:
	var col: Color=l.pattern.tint
	var f:=l.flash/.18*rig.FLASH_GAIN*(.47 if rig.simple else 1.)/sqrt(l.ends.size())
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
		if returning>=0.:
			var pulse:=l.ends[branch].lerp(l.origin,returning)
			image("halo",pulse,11,Color(col,.68))
			draw_line(pulse-axis*3,pulse+axis*3,PAPER,1.5,true)
		# A flat cap. Round white lights are reserved for enemy fire.
		if f>0.: image("halo",tip,14+f*18,Color(col,.77))
		var half:=axis.orthogonal()*(4.5+f*4.)
		draw_line(tip-half,tip+half,rig.light_colour(col).lerp(PAPER,.35+.65*minf(1.,f)),2.,true)
	if rig.simple or l.ends.size()>2 or returning<0.: return
	# A short packet moves back towards the emitter in time with its reload arc.
	# Keep the straight centre line visible, even as a string is struck.
	var power:=l.flash/.18
	for i in l.ends.size():
		var tip:=l.ends[i]
		var length:=tip.distance_to(l.origin)
		if length<24.: continue
		var dir:=l.origin.direction_to(tip)
		var centre:=length*(1.-returning)
		var start:=maxf(0.,centre-62.)
		var stop:=minf(length,centre+62.)
		var packet:=PackedVector2Array()
		for j in 49:
			var x:=lerpf(start,stop,j/48.)
			var v:=x-centre
			var envelope:=(1.-smoothstep(0.,62.,absf(v)))*smoothstep(0.,10.,minf(x,length-x))
			var y:=sin(v*.33)*envelope*(4.+9.*power)
			packet.append(l.origin+dir*x+dir.orthogonal()*y)
		draw_polyline(packet,Color(l.pattern.tint,.83),1.1,true)

# Every spent branch recoils towards the ship. The return stroke lives behind
# all active fire, even when several shots are reclaimed on the same tick.
func recall(l: Sim.Trail, off: Vector2, remaining: float, tint: Color) -> void:
	var player:=game.old.lerp(game.pos,alpha)+off
	var age:=1.-remaining
	var progress:=1.-remaining*remaining
	if l.orbit:
		var o:=l.orbit
		ring((o.center+off).lerp(player,progress),o.radius*(1.-progress),Color(tint,.68*remaining),1.5)
		for point in o.points:
			var start:=point+off
			var at:=start.lerp(player,progress)
			draw_line(start.lerp(at,.82),at,Color(tint,remaining),2.,true)
			dot(at,maxf(1.,l.radius*(1.-progress)),Color(tint,remaining))
		return
	var gain:=1./sqrt(l.ends.size())
	var bend:=sin(PI*age)*(18.+l.slot*3.)
	for i in range(-1,l.ends.size()):
		var anchor: Vector2=(l.origin if i<0 else l.ends[i])+off
		if anchor.distance_squared_to(player)<16.: continue
		var normal:=anchor.direction_to(player).orthogonal()*(1. if (i+l.slot)%2==0 else -1.)
		var trace:=PackedVector2Array()
		for j in 20:
			var u:=j/19.
			var p:=lerpf(progress,1.,u)
			var pull:=sin(u*PI)*(bend+sin(4.*PI*u-age*TAU)*6.*remaining)
			trace.append(anchor.lerp(player,p)+normal*pull)
		draw_polyline(trace,Color(tint,.22*gain*remaining),5.,true)
		draw_polyline(trace,Color(tint,.94*gain*remaining),1.5,true)
		draw_line(trace[0],trace[2],Color(PAPER,remaining),2.,true)
		image("halo",trace[0],18.,Color(tint,gain*remaining))
		dot(trace[0],2.1,Color(PAPER,remaining))
	var start:=l.slot*TAU/6.+progress*PI
	draw_arc(player,15.+remaining*20.,start,start+.88,12,Color(palette.ship,remaining),2.,true)

func dash_ribbon(origin: Vector2, axis: Vector2, strength: float, off: Vector2, tint: Color) -> void:
	# Close the ribbon behind the tail of the ship, even on a short wall dash.
	var head:=game.old.lerp(game.pos,alpha)+off
	var distance:=maxf(0.,(head-origin).dot(axis)-10.)
	var normal:=axis.orthogonal()
	var start:=origin+axis*distance*pow(1.-strength,2.)
	if distance>2.:
		for side in [-1.,1.]:
			var path:=PackedVector2Array()
			for i in 17:
				var u:=i/16.
				var span:=7.+5.*sin(u*TAU+strength*PI)
				path.append(start.lerp(origin+axis*distance,u)+normal*side*span*strength)
			draw_polyline(path,Color(tint,.15*strength),6.,true)
			draw_polyline(path,Color(tint,.91*strength),1.8,true)
		draw_line(start,origin+axis*distance,Color(PAPER,.72*strength),1.,true)
	draw_set_transform(origin,axis.angle(),Vector2(.42,1.))
	ring(Vector2.ZERO,9.+26.*(1.-strength),Color(tint,strength),2.2)
	draw_set_transform(Vector2.ZERO)

func deck(off: Vector2) -> void:
	if rig.simple: return
	for f in fx:
		var age: float=now-f.start
		var a:=clampf(1.-age/float(f.ttl),0.,1.)
		if a<=0.: continue
		var at: Vector2=f.pos+off
		match f.kind:
			"recall": recall(f.data,off,a,f.color)
			"ghost":
				var side:=game.dash_dir.orthogonal()*9.*a
				draw_polyline([at-side,at+game.dash_dir*7.,at+side],Color(palette.ship,.48*a),1.3,true)
			"jet": dash_ribbon(at,f.data,a,off,f.color)

	# Newest breaks take priority. The deck pass is behind shots, notes and actors.
	var budget:=MAX_SHARDS
	for i in range(fx.size()-1,-1,-1):
		var f:=fx[i]
		if f.kind!="fracture": continue
		var elapsed: float=now-f.start
		var age: float=elapsed/f.ttl
		var at: Vector2=f.pos+off
		var tint: Color=f.color
		for piece: Shell.Shard in f.data.pieces:
			if age>=piece.lifetime: continue
			draw_shard(piece,at,tint,elapsed,age/piece.lifetime)
			budget-=1
			if budget<=0: return

func draw_shard(piece: Shell.Shard, origin: Vector2, tint: Color, elapsed: float, age: float) -> void:
	# Integrate exponential drag analytically, keeping pause and frame pacing exact.
	var travel:=piece.travel(elapsed)
	var decay:=1.-piece.DRAG*travel
	var at:=origin+piece.centre+piece.velocity*travel
	var fade:=1.-smoothstep(.38,1.,age)
	var tilt:=cos(elapsed*piece.tumble)
	var hot:=tint.lerp(PAPER,.08+.55*pow(1.-absf(tilt),3.))
	var tail:=at-piece.velocity*minf(travel,.065*decay)
	draw_line(tail,at,Color(tint,.52*fade*decay),1.4,true)
	image("halo",at,12.,Color(tint,.4*fade))
	var size:=1.-.42*age*age
	draw_set_transform(at,piece.spin*(travel+elapsed*.32),Vector2(1.,.48+.52*absf(tilt))*size)
	draw_colored_polygon(piece.vertices,Color(palette.night.lerp(tint,.19),.9*fade))
	draw_polyline(piece.outline,Color(hot,fade),1.65,true)
	draw_line(piece.vertices[0],piece.vertices[1],Color(PAPER,.78*fade),.95,true)
	draw_set_transform(Vector2.ZERO)

func particles(off: Vector2) -> void:
	for f in fx:
		var age: float=now-f.start
		var a:=clampf(1.-age/float(f.ttl),0.,1.)
		var at: Vector2=f.pos+off
		var color:=Color(f.color,a)
		match f.kind:
			"flare": star(at,float(f.data)*sqrt(a),color,a)
			"impact":
				ring(at,f.data*(1.+.45*(1.-a)),color,2.4)
				ring(at,f.data*.7,Color(PAPER,a),1.2)
			"heal":
				ring(at,17.+16.*(1.-a),color,2.)
				box(at.x-2,at.y-34-14*age,4,14,color)
				box(at.x-7,at.y-29-14*age,14,4,color)
			"ring": ring(at,maxf(.1,float(f.data)*(1-a*a)),color,1.8)
			"slide":
				# Show the slice each lane swung through on its way into line.
				for tip: Vector2 in f.data.tips:
					var line: Vector2=tip+off-at
					var arc:=PackedVector2Array([at])
					for i in 7: arc.append(at+line.normalized().rotated(f.data.turn*i/6.)*minf(f.data.reach,line.length()))
					if line.length()>1.:
						draw_colored_polygon(arc,Color(f.color,.16*a))
						draw_line(at,arc[7],Color(f.color,.6*a),1.4,true)
				if f.data.tips.is_empty(): ring(at,f.data.reach*(1.-.5*a),color,2.)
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
				box(OFFSET.x,at.y-21,Sim.SIZE.x,42,Color(RED,.32*a))
				box(OFFSET.x,at.y-4*a,Sim.SIZE.x,8*a,Color(PAPER,a*rig.FLASH_GAIN))

func collapse(at: Vector2, t: float) -> void:
	# Keep the central flare short so the split rotor stays visible.
	var fade:=1.-t
	var tint:=boss_tint()
	star(at,35.+86.*exp(-t*10.),tint,fade)
	if rig.simple: return
	for j in 3:
		var radius:=t*540.-j*38.
		if radius>0.:
			ring(at,radius,Color(PAPER if j==1 else tint,fade*.6),2.6-j*.5)

func xp_note(at: Vector2, tint:=MINT, radius:=7.) -> void:
	dot(at,radius,tint)
	dot(at+Vector2(-1.6,2.3),2.25,INK)
	draw_line(at+Vector2(0,2.4),at+Vector2(0,-4.3),INK,1.65,true)
	draw_line(at+Vector2(-.65,-4.1),at+Vector2(3.8,-2.7),INK,2.,true)

func xp_tint(remaining: float) -> Color:
	if remaining>3*Sim.QUARTER: return MINT
	if rig.simple: return GOLD
	# Three blinks before expiry. Keep a dim note visible between them.
	return Color(MINT,.6+.4*cos(TAU*remaining/Sim.QUARTER))

func paint_orb(orb: Sim.XPOrb, off: Vector2) -> void:
	var at:=orb.pos+off
	dot(at,7.5,INK)
	xp_note(at,xp_tint(orb.expires_at-game.frame-alpha),6.)

func sound_icon(at: Vector2, key: String, scale_factor: float) -> void:
	var heights: Array=SOUND_BARS[key]
	for i in heights.size():
		var height: float=heights[i]*scale_factor
		box(at.x+(3*i-7)*scale_factor,at.y-height*.5,2.*scale_factor,height,Sim.SOUND_MODULES[key])

func sound_card(slot: int) -> void:
	var key:=game.sound_modules[slot]
	var tint: Color=Sim.SOUND_MODULES[key]
	box(20,431,190,38,Color(palette.night,.94))
	text("%d %s"%[slot+1,PITCHES[slot]],30,442,11,PAPER)
	sound_icon(Vector2(79,442),key,1.)
	text(key.to_upper(),96,442,11,tint)
	text(SOUND_HINTS[key],30,459,10,PAPER)

func paint_sound(drop: Sim.SoundDrop, off: Vector2) -> void:
	var at:=drop.pos+off
	var tint: Color=Sim.SOUND_MODULES[drop.module]
	var left:=(drop.expires_at-game.frame-alpha)/Sim.SOUND_LIFETIME
	var pulse:=0. if rig.simple else exp(-(game.song_frame-game.kick_start())*Sim.DT*10.)
	image("halo",at,32.+6.*pulse,Color(tint,.9))
	draw_set_transform(at,PI/4)
	var chip:=Rect2(-10,-10,20,20)
	draw_rect(chip,INK)
	draw_rect(chip,tint,false,1.5)
	draw_set_transform(Vector2.ZERO)
	sound_icon(at,drop.module,1.1)
	ring(at,16.,Color(tint,.8),1.5,left)
	box(at.x-23,at.y-32,46,13,Color(INK,.94))
	text(drop.module.to_upper(),at.x,at.y-25,10,tint,MID)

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
		"draft": label="UPGRADE"
		"next": label="NEXT SET"
	if g.mode.odd_time: label="FINISH"
	text(label,516,17,10,GREY,RIGHT)
	var flash:=not rig.simple and g.frame-g.last_pickup<Sim.STEP
	xp_bar(324,30,194,6,flash)

# The floor an attack will cross. Chevrons march the way it will travel and
# fill in from the attacker, so the direction and timing read without colour.
func attack_lane(start: Vector2, end: Vector2, half: float, tint: Color, charge: float) -> void:
	var length:=start.distance_to(end)
	if length<1.: return
	var along:=start.direction_to(end)
	var side:=along.orthogonal()*half
	draw_colored_polygon([start-side,end-side,end+side,start+side],Color(tint,.13))
	for s in [-side,side]: draw_line(start+s,end+s,Color(tint,.55),1.2,true)
	var pitch:=26.
	var x:=0. if rig.simple else fposmod(now*60.,pitch)
	while x<length:
		var tip:=start+along*x
		var tail:=tip-along*minf(9.,x)
		draw_polyline([tail-side*.62,tip,tail+side*.62],Color(tint,.9 if x<=charge*length else .3),2.2,true)
		x+=pitch

func enemy_cues(off: Vector2) -> void:
	var g:=game
	if g.shielding():
		var m:=g.shield
		var front:=m.old.lerp(m.pos,alpha)+off+m.facing*Sim.SHIELD_DEPTH
		var arm:=m.facing.orthogonal()*Sim.SHIELD_SPAN
		var steel:=shell_tint("shield")
		draw_line(front-arm,front+arm,INK,11.,true)
		draw_line(front-arm,front+arm,Color(steel,.3),9.)
		draw_line(front-arm,front+arm,steel,4.,true)
		for side in [-arm,arm]:
			draw_line(front+side,front+side-m.facing*11.,PAPER,2.,true)
	for m in g.mobs:
		var p:=m.old.lerp(m.pos,alpha)+off
		if g.boosted(m):
			var source:=g.amplifier.old.lerp(g.amplifier.pos,alpha)+off
			draw_dashed_line(source,p,Color(shell_tint("amp"),.8),1.6,5.)
			ring(p,m.radius+9.,shell_tint("amp"),1.5)
		if m.kind=="flanker" and m.fire_at>g.song_frame:
			var end:=m.target+off
			attack_lane(p,end,m.radius+9.,RED,1.-float(m.fire_at-g.song_frame)/(2*Sim.QUARTER))
			ring(end,9,RED,1.7)
			ring(p,21,PAPER,2.,1.-float(m.fire_at-g.song_frame)/(2*Sim.QUARTER))

func boss_cues(off: Vector2) -> void:
	var g:=game
	var e:=g.encounter
	if g.core_guarded():
		var center:=off+g.boss.old.lerp(g.boss.pos,alpha)
		var remaining:=1.-float(g.bar_tick())/Sim.BAR
		draw_arc(center,g.boss.radius+7.,-PI*.5,-PI*.5+TAU*remaining,64,GOLD,2.,true)
	if e.launch>=0:
		var start:=e.charge_start+off
		var along:=e.charge_start.direction_to(e.charge_end)
		if g.frame<e.launch:
			var end:=e.charge_end+off
			var reach:=g.boss.radius+9.
			var side:=along.orthogonal()*reach
			var tracking:=e.tracking(g)
			var tint:=GOLD if tracking else RED
			attack_lane(start,end,reach,tint,1.-float(e.launch-g.frame)/Sim.WARNING_TICKS)
			for s in [-side,side]:
				if tracking: draw_dashed_line(start+s,end+s,tint,1.6,9.)
				else: draw_line(start+s,end+s,tint,2.6,true)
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
			var heat:=clampf(float(g.frame-e.launch)/Sim.SHRED_TICK,0.,1.)
			var color:=GOLD.lerp(PAPER,heat)
			for direction in [along.orthogonal(),-along.orthogonal()]:
				var tip: Vector2=at+direction*(15.+10.*heat)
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

func stage_map() -> void:
	var origin:=Vector2(530,8)
	var ratio:=64./game.world_size.x
	var frame:=Rect2(origin,game.world_size*ratio)
	draw_rect(frame,Color(palette.grid,.16))
	draw_rect(frame,DIM,false,1.)
	for trail in game.trails:
		if trail.orbit:
			ring(origin+trail.orbit.center*ratio,trail.orbit.radius*ratio,trail.pattern.tint,1.)
			continue
		for tip in trail.ends:
			draw_line(origin+trail.origin*ratio,origin+tip*ratio,Color(trail.pattern.tint,.6),1.,true)
	for m in game.mobs:
		if m.kind=="shifter": dot(origin+m.pos*ratio,2.3,GOLD)
		else: dot(origin+m.pos*ratio,1.35,shell_tint(m.kind))
	for orb in game.orbs:
		dot(origin+orb.pos*ratio,1.55,MINT)
	for drop in game.sound_drops:
		dot(origin+drop.pos*ratio,2.4,Sim.SOUND_MODULES[drop.module])
	draw_rect(Rect2(origin+view_corner*ratio,Sim.SIZE*ratio),PAPER,false,1.)
	dot(origin+game.old.lerp(game.pos,alpha)*ratio,2.2,palette.ship)

func crosses_view(view: Rect2, a: Vector2, b: Vector2) -> bool:
	if view.has_point(a) or view.has_point(b): return true
	if not view.intersects(Rect2(a,b-a).abs(),true): return false
	var size:=view.size
	var left:=view.position
	var right:=view.end
	for corner in [left+Vector2(size.x,0),left+Vector2(0,size.y)]:
		if Geometry2D.segment_intersects_segment(a,b,left,corner)!=null: return true
		if Geometry2D.segment_intersects_segment(a,b,right,corner)!=null: return true
	return false

func offscreen_cues() -> void:
	var view:=Rect2(view_corner,Sim.SIZE)
	if game.shifter and game.shifter.hp>0 and not view.has_point(game.shifter.pos):
		edge_arrow(game.shifter.pos,GOLD)
	for trail in game.trails:
		if trail.orbit:
			var o:=trail.orbit
			var closest:=o.center.clamp(view.position,view.end)
			if closest.distance_to(o.center)>o.radius: edge_arrow(o.nearest(game.pos),trail.pattern.tint)
			continue
		var visible_path:=view.has_point(trail.origin)
		for tip in trail.ends:
			if crosses_view(view,trail.origin,tip):
				visible_path=true
				break
		if not visible_path: edge_arrow(trail.nearest(game.pos),trail.pattern.tint)
	for shot in game.bullets:
		if not view.has_point(shot.pos) and view.has_point(shot.pos+shot.vel*.6):
			edge_arrow(shot.pos,RED)

func edge_arrow(target: Vector2, tint: Color) -> void:
	var delta:=target-view_corner-Sim.CENTER
	var extent:=Sim.CENTER-Vector2(11,11)
	var at:=OFFSET+Sim.CENTER+delta/maxf(absf(delta.x)/extent.x,absf(delta.y)/extent.y)
	var dir:=delta.normalized()
	var side:=dir.orthogonal()*4.
	var path:=PackedVector2Array([at+side-dir*3.,at+dir*3.,at-side-dir*3.])
	draw_polyline(path,INK,4.,true)
	draw_polyline(path,tint,2.,true)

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
	var off:=world_origin()
	deck(off)
	if g.warning>=0:
		var y:=off.y+g.warning
		var charge:=1.-float(2*Sim.BAR-g.song_frame%(2*Sim.BAR))/Sim.WARNING_TICKS
		box(OFFSET.x,y-27,Sim.SIZE.x,54,Color(RED,.16+.19*charge))
		for direction in [-1.,1.]:
			var rail: float=y+27.*direction
			box(OFFSET.x,rail,Sim.SIZE.x,1.45,RED)
			var bound: float=y+direction*26.*(1.-charge)
			box(OFFSET.x,bound,Sim.SIZE.x,1.,Color(PAPER,.65*charge))
			for i in 40:
				var x:=OFFSET.x+2.+i*Sim.SIZE.x/40.
				if i%10==0 or (i>4 and i<35 and i%2==0): continue
				draw_line(Vector2(x,rail),Vector2(x+5,rail-direction*5),Color(RED,.89),1.9,true)
		for i in 2:
			var x:=OFFSET.x+(3. if i==0 else Sim.SIZE.x-4.)
			star(Vector2(x,y),18+charge*29,RED,.68+charge*.31)
	if g.boss and g.boss.hp>0: boss_cues(off)
	if g.state=="play" and g.weapon=="pulse" and "vinyl" in g.modules and g.trails.size()<g.capacity and g.dash_left<=0:
		var pattern:=Sim.Pulse.new(g.modules,g.focused)
		var center:=pattern.orbit_center(g.pos,g.aim-g.pos,g.world_size)+off
		for i in 12:
			var a:=i*TAU/12.
			draw_arc(center,pattern.groove,a,a+.28,7,Color(pattern.tint,.52),1.,true)
		dot(center,2.,pattern.tint)
	for l in g.trails:
		# Draw in arena coordinates, translating both ends by the shake offset.
		draw_set_transform(off)
		paint_trail(l)
		pluck_cue(l)
		draw_set_transform(Vector2.ZERO)
	for orb in g.orbs: paint_orb(orb,off)
	for drop in g.sound_drops: paint_sound(drop,off)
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
		# White hot in a red shell. Nothing else in the arena is drawn like this.
		var axis:=shot.vel.normalized()
		var side:=axis.orthogonal()*4.6
		image("halo",q,16,Color(RED,.8))
		dot(q,8.4,INK)
		draw_colored_polygon([q+side,q-axis*17.,q-side],Color(RED,.7))
		dot(q,6.7,RED)
		dot(q,3.9,PAPER)
	if g.world_size!=Sim.SIZE: offscreen_cues()
	# Mask the scrolling world and sparks at the same edges as the camera.
	var margin:=OFFSET.x-SCREEN.position.x
	box(SCREEN.position.x,OFFSET.y,margin,Sim.SIZE.y,INK)
	box(OFFSET.x+Sim.SIZE.x,OFFSET.y,margin,Sim.SIZE.y,INK)
	paint_player(player,off)
	if g.charged():
		for side in 2:
			var angle:=side*PI+(.24 if rig.simple else g.song_seconds*5.)
			draw_arc(player,30.,angle,angle+1.06,14,GOLD,1.6,true)
	if hurt_age<.85: damage_label(player,hurt_age)
	if g.state=="burst" and g.boss:
		collapse(g.boss.pos+off,1.-g.finale)
	hud(hurt_age)
	if g.state=="play" and hovered()=="":
		var q:=g.aim+OFFSET-view_corner
		var beat:=g.nearest_beat()
		var timed:=g.on_beat(beat) and g.shot_accent_ready() and beat!=g.last_perfect
		var between:=g.offbeat_tick()>=0
		var cue:=GOLD if timed and g.on_downbeat() else (LIME if timed else (MINT if between else PAPER))
		var radius:=6. if g.focused else 8.
		var charged:=g.charged()
		ring(q,radius,INK,4.)
		ring(q,radius,cue,2 if timed or between else 1)
		dot(q,1.8,BLUE)
		ring(q,radius+14*(1.-g.kick_phase(alpha)),Color(cue,.6),1)
		for v: Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			var start:=q+v*(radius-2.)
			var end:=q+v*(radius+(8. if charged else 4.))
			draw_line(start,end,INK,3.)
			draw_line(start,end,GOLD if charged else PAPER,2.2 if charged else 1.2)

func spin_disc(at: Vector2, radius: float, col: Color, spin: float) -> void:
	if not rig.simple: image("halo",at,radius*1.7,Color(col,.62))
	dot(at,radius,Color(INK,.9))
	ring(at,radius,col,1.65)
	if radius>=14.:
		for r in [.55,.7,.84]: ring(at,radius*r,Color(col,.4),.85)
		for i in 2:
			var angle:=spin+i*PI
			draw_arc(at,radius*.79,angle,angle+.75,10,PAPER,1.55,true)
	dot(at,radius*.4,col)
	dot(at+Vector2.from_angle(spin)*radius*.26,maxf(1.,radius*.1),PAPER)
	dot(at,maxf(1.,radius*.13),INK)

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

func bars(at: Vector2, height: float) -> void:
	for i in 6:
		var v:=at+Vector2(i*4,0)
		var span:=Vector2(.21,-1.)*height*(.6+.4*sin(i*1.4+now*3.))
		draw_line(v-span,v+span,palette.beam.lerp(palette.enemy,i*.2),2.3,true)

func health_meter(hurt_age: float) -> void:
	var g:=game
	var low:=g.hp<=2
	var tint: Color=RED if g.hp<=1 else (GOLD if low else palette.ship)
	var hit:=1.-smoothstep(.12,.68,hurt_age)
	var accent:=tint.lerp(RED,hit)
	draw_colored_polygon([Vector2(20,13),Vector2(23,10),Vector2(26,10),Vector2(29,13),
		Vector2(32,10),Vector2(35,10),Vector2(38,13),Vector2(38,17),Vector2(29,25),Vector2(20,17)],accent)
	text("LOW HP" if low else "HEALTH",43,17,15,accent if low else PAPER,LEFT,true)
	text("%d/%d"%[g.hp,g.max_hp],130,17,16,PAPER,RIGHT)
	var step:=113./g.max_hp
	for i in g.max_hp:
		var x:=20.+i*step
		box(x,29,step-3.,12,accent if i<g.hp else DIM)
		if i==g.hp and hit>0.:
			box(x,29,(step-3.)*hit,12,RED.lerp(PAPER,hit))

func hud(hurt_age: float) -> void:
	var g:=game
	var height:=OFFSET.y-SCREEN.position.y
	box(SCREEN.position.x,SCREEN.position.y,SCREEN.size.x,height,palette.night)
	box(SCREEN.position.x,OFFSET.y+Sim.SIZE.y,SCREEN.size.x,height,palette.night)
	health_meter(hurt_age)
	text(g.stage_label(),149,16,10,palette.beam if g.level==Sim.SYNTH else g.accent())
	if now<palette_until:
		text("[C]  "+palette.name,149,34,12,palette.beam)
	else:
		text(g.room_name(),149,34,15,PAPER,LEFT,true)
	if g.boss:
		var health:=maxf(0.,float(g.boss.hp)/g.boss_health())
		var guarded:=g.core_guarded()
		var label:="GUARD  /  %d%% DAMAGE"%(100*Sim.Encounter.GUARDED_SCALE) if guarded else "CORE"
		text(label,324,16,11,GOLD if guarded else boss_tint())
		text("%d%%"%ceili(100*health),518,16,11,PAPER,RIGHT)
		box(324,30,194,6,DIM)
		box(324,30,194*health,6,boss_tint())
		for i in range(1,16): box(324+i*194./16.,30,1.5,6,palette.night)
	else: xp_meter()
	if g.world_size!=Sim.SIZE:
		stage_map()
		if not g.mode.odd_time and g.level==Sim.SYNTH and g.wave==0 and g.frame<Sim.BAR*2 and g.state=="play":
			box(296,448,248,21,Color(palette.night,.9))
			text("MIDDLE DRAG TO PAN  /  RELEASE TO FOLLOW",420,459,10,palette.beam,MID)
	if g.mode.odd_time and g.bar_number<2 and g.shifter and g.shifter.hp>0:
		box(260,448,320,21,Color(palette.night,.92))
		var hint:="GOLD HOURGLASS   /   5/8 NEXT BAR" if g.bar_number==0 else "DESTROY THE GOLD HOURGLASS TO RESTORE 7/8"
		text(hint,420,459,11,GOLD,MID)
	if g.track_chamber() and g.frame<Sim.BAR:
		box(300,448,240,21,Color(palette.night,.94))
		text("CHAMBER %d UNLOCKED   /   %s"%[g.capacity,PITCHES[g.capacity-1]],420,459,11,LIME,MID)
	text("GOD MODE" if g.god_mode else ("TEST RUN" if g.test_run else "SCORE"),606,16,10,GOLD if g.test_run else GREY)
	text("%06d"%g.score,606,33,17,PAPER)
	if g.chain>0 and g.streak>1: text("x%d"%g.streak,674,32,14,GOLD)

	chamber_strip()
	beat_strip()
	text("120 BPM",643,501,11,PAPER)
	if g.charged():
		box(643,511,42.*minf(1.,(g.charged_until-g.song_seconds)*2./g.charge_beats()),2,GOLD)
	var items:=g.equipped_items()
	var columns:=maxi(4,ceili(items.size()*.5))
	for i in items.size():
		var key:=items[i]
		var at:=Vector2(723+(i%columns)*(112./columns),501 if items.size()<=4 else 490+22*floori(float(i)/columns))
		var tint:=upgrade_ink(key)
		mod_icon(key,at,minf(11.,54./columns),tint)
		var rank:=g.tier(key)
		if rank>1:
			dot(at+Vector2(6,6),6,INK)
			text(str(rank),at.x+6,at.y+6,9,tint,MID)

func weapon_color(key: String) -> Color:
	match key:
		"saber": return Sim.Pulse.SABER_TINT
		"lance": return Sim.Pulse.LANCE_TINT
	return BLUE

func weapon_summary(key: String) -> String:
	match key:
		"saber": return "Sweep a crowd at close range"
		"lance": return "Drive a narrow thrust forward"
	return "Fire a ranged shot"

func item_description(entry: Dictionary, weapon: String, rank:=1, equipped:=false) -> String:
	var melee:=weapon!="pulse" and entry.has("melee")
	var hint: String=entry.melee if melee else entry.description
	if not entry.has("per_tier"): return hint
	if equipped: hint=entry.get("equipped",hint)
	var value:=Sim.tier_value(entry,rank,"melee_per_tier" if melee else "per_tier")
	if entry.has("radius_per_tier"):
		hint=hint.replace("{width}",str(int(Sim.tier_value(entry,rank,"radius_per_tier"))))
	return hint.replace("{value}",String.num(value,2).trim_suffix(".0"))

func chamber_strip() -> void:
	var g:=game
	var next:=g.next_slot()
	var target:=g.sound_slot()
	var preview:=-1
	for i in Sim.MAX_ROUNDS:
		var at:=Vector2(35+i*32,501)
		var r:=Rect2(at-Vector2(14,18),Vector2(28,36))
		if g.state=="play": buttons.append({"key":"chamber_%d"%i,"rect":r})
		if i>=g.capacity:
			text(str(i+1),at.x,at.y,10,DIM,MID)
			continue
		if g.sound_modules.has(i):
			box(at.x-10,478,20,4,Sim.SOUND_MODULES[g.sound_modules[i]])
			if r.has_point(pointer): preview=i
		var tint:=LIME
		var spent:=false
		for l in g.trails:
			if l.slot!=i: continue
			spent=true
			var phase:=fposmod((g.song_frame+alpha)/Sim.STEP-l.beat,g.period())/g.period()
			ring(at,10.,Color(l.pattern.tint,.32),1.3)
			ring(at,10.,l.pattern.tint,1.8,phase)
			if l.flash>0: image("halo",at,16.,Color(l.pattern.tint,l.flash*5.))
			if l.synced or l.offbeat: dot(at+Vector2(0,14),1.6,MINT if l.offbeat else LIME)
			break
		# The next shot already has an outline. Show a separate sound target too.
		var aimed:=i==target and i!=next
		if not g.sound_drops.is_empty() and (aimed or (spent and r.has_point(pointer))):
			draw_rect(r,BLUE if aimed else Color(BLUE,.5),false,1.)
		if spent:
			text(str(i+1),at.x,at.y,10,GREY,MID)
			continue
		if i==next or r.has_point(pointer):
			draw_rect(r,Color(tint,.15))
			draw_rect(r,PAPER if i==next else tint,false,1.)
		var age:=now-loaded_at[i]
		if age<.34 and not rig.simple: ring(at,7.+age*17.,Color(tint,1.-age/.34),1.35)
		text(str(i+1),at.x,at.y-9,10,PAPER,MID)
		text(PITCHES[i],at.x,at.y+7,10,tint,MID)
	if preview<0 and g.frame-g.sound_pickup_at<Sim.BAR: preview=g.sound_pickup_slot
	if preview>=0:
		sound_card(preview)
	elif not g.sound_drops.is_empty():
		box(20,448,190,21,Color(palette.night,.94))
		var hint:="  /  1–%d PICK"%g.capacity if g.capacity>1 else ""
		# Say what a pickup would overwrite before the player walks into it.
		var verb: String="SWAP "+g.sound_modules[target].to_upper() if g.sound_modules.has(target) else "SOUND FX"
		text("%s > %d %s"%[verb,target+1,PITCHES[target]]+hint,115,459,10,BLUE,MID)
	box(215,486,1,30,DIM)
	text(g.weapon.to_upper(),228,493,16,weapon_color(g.weapon),LEFT,true)
	for i in g.modules.size():
		var key:=g.modules[i]
		var x:=295+i*33
		text("+",x-16,493,11,GREY,MID)
		module_icon(key,Vector2(x,493),9.,Color(g.catalog.modules[key].color))
	if next<0:
		text("DASH TO RECLAIM",228,510,11,GOLD)
	else:
		text("%d LOADED  /  %d LOOPING"%[g.capacity-g.trails.size(),g.trails.size()],228,510,10,GREY)

func beat_strip() -> void:
	var g:=game
	var steps:=g.bar_length/Sim.STEP
	var groups:=g.bar_length/Sim.QUARTER
	var start:=g.song_frame-g.bar_tick()
	var stride:=(198.-(groups-1)*5.)/steps
	var active:=(g.kick_start()-start)/Sim.QUARTER
	if not g.mode.odd_time:
		var beats:=g.period()*Sim.STEP/Sim.QUARTER
		text(str(beats),399,494,16,palette.ship,MID,true)
		text("BEAT" if beats==1 else "BEATS",399,509,10,palette.ship,MID)
	else:
		text("7/8" if g.bar_length==Sim.SEVEN else "5/8",399,494,14,GOLD,MID)
		var label:="2+2+3" if g.bar_length==Sim.SEVEN else "2+3"
		var pending:=g.next_bar_length()!=g.bar_length
		if pending: label="> 5/8" if g.next_bar_length()==Sim.FIVE else "> 7/8"
		text(label,399,509,11,GOLD if pending else GREY,MID)
	for i in steps:
		var group:=mini(i/4,groups-1)
		var x:=429.+i*stride+group*5.
		var kick:=i==group*4
		var h:=8. if kick else 4.
		box(x,501-h*.5,stride-3,h,GREY if kick else DIM)
		for l in g.trails:
			if (l.beat-start/Sim.STEP-i)%g.period()==0:
				# Give each pitch a row so stacked notes remain distinct.
				var tint:=MINT if l.offbeat else l.pattern.tint
				box(x,508-l.slot*3.4,stride-3,2.6,PAPER if l.flash>0. else tint)
		if kick:
			var span:=steps-i if group==groups-1 else 4
			box(x,486,stride*span-3,2,Color(GOLD if i==0 else LIME,1. if group==active else .24))
		elif i%2==0: dot(Vector2(x+(stride-3)*.5,487),1.35,MINT)
		if i==g.bar_tick()/Sim.STEP: box(x,513,stride-3,3,GOLD if group==0 else LIME)
