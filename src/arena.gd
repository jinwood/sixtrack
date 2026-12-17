extends "res://src/controller.gd"

const LIME:=Sim.ACID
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

func ring(at: Vector2,r: float,col: Color,width:=1.3,frac:=1.0) -> void:
	if frac>0: draw_arc(at,r,-PI/2,-PI/2+TAU*frac,36,col,width,true)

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

func paint_enemy(m: Sim.Actor, off: Vector2) -> void:
	var at:=m.old.lerp(m.pos,alpha)+off
	var a:=at.angle_to_point(game.pos+off)
	var idx:=0
	if m.kind=="bug": idx=posmod(int((game.seconds+alpha*Sim.DT)*19+at.x*.06),8)
	if m.kind=="boss":
		a=(game.seconds+alpha*Sim.DT)*.52
		idx=int(m.hp<28)
	if m.kind=="gun": a+=game.seconds+alpha*Sim.DT
	draw_set_transform(at,a)
	image(m.kind+str(idx),Vector2.ZERO,m.radius*3)
	if m.flash>0: draw_circle(Vector2.ZERO,m.radius,Color(PAPER,m.flash*6))
	draw_set_transform(Vector2.ZERO)
	if m.kind=="gun": ring(at,20,GOLD,1.7,clampf(1-m.clock/2.35,0,1))
	if m.kind in ["gun","tank"]:
		for i in m.hp: box(at.x-Sim.STATS[m.kind][1]*3.5+i*7,at.y-m.radius-6,5,2,GOLD if m.kind=="gun" else RED)

func paint_player(at: Vector2, off: Vector2) -> void:
	var g:=game
	image("halo",at,40,Color(LIME,.2))
	ring(at,21,INK,2)
	ring(at,21,LIME,1.5,1-maxf(0,g.cooldown)/(.31 if "cut" in g.build else .52))
	if g.invulnerable>0 and not benchmark: ring(at,24,BLUE if g.dash_left>0 else RED,1.6)
	draw_set_transform(at,at.angle_to_point(g.aim+off))
	draw_line(Vector2(26,0),Vector2(79,0),Sim.COLORS[g.selected],1.1,true)
	if g.selected==1:
		for i in [-1,1]: draw_line(Vector2(27,i*7),Vector2(74,i*21),PURPLE,1,true)
	draw_colored_polygon(PackedVector2Array([Vector2(-7,-10),Vector2(-28,-6),Vector2(-19,1),Vector2(-27,8),Vector2(-6,11)]),LIME)
	var recoil:=clampf(g.recoil*55,0,6)
	box(4,-5,24-recoil,10,INK)
	box(8,-3,18-recoil,6,PAPER)
	box(20-recoil,-3,3,6,LIME)
	draw_circle(Vector2.ZERO,14,INK)
	draw_circle(Vector2.LEFT,12,PAPER)
	draw_circle(Vector2.LEFT,9,Color("283039"))
	box(-6,-6,12,12,INK)
	box(2,-5,3,10,LIME)
	box(-9,-5,2,10,GREY)
	draw_set_transform(Vector2.ZERO)

func paint_trail(l: Sim.Trail) -> void:
	var col: Color=Sim.COLORS[l.ammo]
	var f:=l.flash/.18
	var rate:=game.period()
	var phase:=fposmod(game.seconds*8-l.beat,rate)/rate
	for tip in l.ends:
		var w:=1.25+f*(8 if "heavy" in game.build else 3)
		draw_line(l.origin,tip,Color(col,.08+f*.2),6+f*16)
		if l.ammo==2: draw_dashed_line(l.origin,tip,col,w,10)
		else: draw_line(l.origin,tip,Color(col,.67+f*.33),w,true)
		if f>.1: draw_line(l.origin,tip,PAPER,f*2,true)
		if "gravity" in game.build and phase>.55: draw_line(l.origin,tip,Color(PURPLE,.09),(1-phase)*155)
		image("halo",tip,15+f*16,Color(col,.6))
		draw_circle(tip,2.5+f*2,PAPER)
	draw_circle(l.origin,8,INK)
	ring(l.origin,7,col)
	ring(l.origin,11,col,1.6,phase)
	if l.synced:
		draw_colored_polygon(PackedVector2Array([l.origin+Vector2.UP*5,l.origin+Vector2.RIGHT*5,l.origin+Vector2.DOWN*5,l.origin+Vector2.LEFT*5]),LIME)
	else: draw_circle(l.origin,3,col)

func particles() -> void:
	for f in fx:
		var age: float=now-f.start
		var a:=clampf(1.0-age/float(f.ttl),0,1)
		var at: Vector2=f.pos+OFFSET
		var color:=Color(f.color,a)
		match f.kind:
			"chip":
				var v: Vector2=f.velocity
				var q:=at+v*age*(1.0-.6*age)
				draw_line(q,q+v*.045*a,color,maxf(.4,1.9*a))
			"ghost": draw_circle(at,11*a,Color(LIME,a*.38))
			"ring": ring(at,float(f.data)*(1-a*a),color,1.8)
			"beam": draw_line(at,f.data+OFFSET,color,5*a)
			"pulse": box(20,at.y-21,800,42*a,color)
			"text": text(f.data,clampf(at.x,66,774),at.y-20*(1-a),10,color,MID)

func arena() -> void:
	var g:=game
	box(0,0,840,525,Color("090d11"))
	var off:=OFFSET+Vector2(view_rng.randf()-.5,view_rng.randf()-.5)*g.shake
	draw_texture_rect(images.plate,Rect2(off,Sim.SIZE),false)
	if g.lesson=="": text("0%d"%(g.wave+1),420,263,53,Color("32414a"),MID,true)
	for m in marks: draw_circle(m+off,10,Color("280b18a0"))
	if g.warning>=0:
		var y:=off.y+g.warning
		box(20,y-24,800,48,Color(RED,.22))
		box(20,y-24,800,1.5,RED)
		box(20,y+24,800,1.5,RED)
		text("!   PULSE   !",420,y,15,PAPER,MID,true)
	for l in g.trails:
		# Draw in arena coordinates, translating both ends by the shake offset.
		draw_set_transform(off)
		paint_trail(l)
		draw_set_transform(Vector2.ZERO)
	if g.cue_time>0:
		var y:=422 if g.pos.y<110 else 97
		box(236,y-25,368,50,Color("070c10de"))
		box(236,y-25,2,50,g.cue_color)
		text(g.cue,420,y-8,18,g.cue_color,MID,true)
		text(g.hint,420,y+11,11,PAPER,MID)
	for m in g.mobs: paint_enemy(m,off)
	for shot in g.bullets:
		var q:=shot.old.lerp(shot.pos,alpha)+off
		image("halo",q,14,GOLD)
		draw_circle(q,5,RED)
		draw_circle(q,3,Color("fff6c1"))
	particles()
	box(0,50,20,425,INK)
	box(820,50,20,425,INK)
	var player:=g.old.lerp(g.pos,alpha)+off
	if g.lesson in ["fire","loop"] and g.mobs.size()>0:
		var center:=g.mobs[0].pos+off
		for i in 4:
			draw_arc(center,24+3*sin(now*5),i*PI*.5-.4,i*PI*.5+.4,12,LIME if g.lesson=="fire" else BLUE,1.7,true)
	if g.lesson=="reload" and g.trails.size()>0:
		var l:=g.trails[0]
		var n:=l.nearest(g.pos)
		if n.distance_to(g.pos)<29: n=n.move_toward(l.ends[0] if l.ends[0].distance_to(n)>80 else l.origin,110)
		ring(n+off,16+fmod(now*27,12),LIME)
		draw_dashed_line(player,n+off,LIME,1.2,7)
	paint_player(player,off)
	if g.lesson=="" and g.trails.size()>=g.capacity:
		text("DASH TO RELOAD",clampf(player.x,82,758),player.y+(34 if player.y<100 else -34),10,GOLD if g.dry>0 else BLUE,MID)
	if g.hurt>0: draw_rect(Rect2(OFFSET,Sim.SIZE),Color(RED,g.hurt*1.8),false,8)
	if g.state=="burst" and g.boss:
		var f:=g.finale
		image("halo",g.boss.pos+off,160+(1-f)*200,Color(GOLD,f))
		for j in 3: ring(g.boss.pos+off,maxf(1,520*(1-f)-51*j),Color(LIME,f),2+j*2)
	box(0,0,840,50,INK)
	box(0,475,840,50,INK)
	if g.lesson!="": lesson_hud()
	else: hud()
	if g.state=="play" and hovered()=="":
		var q:=g.aim+OFFSET
		var ready:=g.timed() and absf(g.seconds-roundf(g.seconds*2)*.5)<=Sim.BEAT_WINDOW
		ring(q,8,INK,2.6)
		ring(q,8,LIME if ready else PAPER,2 if ready else 1)
		draw_circle(q,1.8,Sim.COLORS[g.selected])
		if g.timed(): ring(q,8+14*(1-fmod(g.seconds*2,1)),Color(LIME if ready else PAPER,.6),1)
		for v in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			draw_line(q+v*6,q+v*12,PAPER,1.2)

func lesson_hud() -> void:
	var i:=["fire","loop","reload"].find(game.lesson)
	text("SIXTRACK",20,25,20,PAPER,LEFT,true)
	text("SOUNDCHECK   /   0%d"%(i+1),143,26,11,LIME)
	text(["FIRE YOUR ONLY ROUND","WATCH THE SHOT REPEAT","RECLAIM YOUR ROUND"][i],420,26,21,PAPER,MID,true)
	for j in 3: box(592+j*28,24,22,4,LIME if j<=i else Color("34414d"))
	text("01  LOADED" if i==0 else "01  LOOPING",23,501,12,LIME if i==0 else BLUE)
	text(["Aim at the target and click once.","The blue trail fires again every two seconds.","Aim across the trail and press Space to dash."][i],388,501,13,PAPER,MID)
	button("skip",Rect2(691,486,129,30),"SKIP SOUNDCHECK")

func hud() -> void:
	var g:=game
	text("SIXTRACK",20,19,20,PAPER,LEFT,true)
	for i in g.max_hp: box(21+i*12,33,10,5,LIME if i<g.hp else Color("313a3f"))
	text("0%d / 04"%(g.wave+1),144,17,10,GREY)
	text(Sim.ROOMS[g.wave],144,34,14,PAPER,LEFT,true)
	if g.boss:
		var percent:=maxf(0,g.boss.hp/56.0)
		text("CORE   %d%%"%ceili(percent*100),420,17,11,RED,MID)
		box(324,30,192,5,Color("3e2530"))
		box(324,30,192*percent,5,RED)
	else: text("00:%02d"%maxi(0,ceili(30-g.seconds)),420,26,28,LIME,MID,true)
	text("SCORE",606,16,9,GREY)
	text("%06d"%g.score,606,33,16)
	if g.chain>0 and g.streak>1: text("x%d"%g.streak,676,32,14,GOLD)
	for i in 6:
		var x:=21+12*i
		if i>=g.capacity:
			box(x,501,8,2,Color("48535d"))
			continue
		var spent:=false
		for l in g.trails:
			if l.slot==i:
				spent=true
				ring(Vector2(x+4,503),4,Sim.COLORS[l.ammo])
				if l.synced: draw_circle(Vector2(x+4,503),2,LIME)
		if not spent:
			box(x,494,8,13,LIME)
			box(x,509,8,2,LIME)
			draw_circle(Vector2(x+4,494),4,LIME)
	text("%d LOADED"%(g.capacity-g.trails.size()),108,496,10)
	text("%d LOOPING"%g.trails.size(),108,509,10,BLUE)
	if g.available()==1:
		text("PULSE",199,502,16,BLUE,LEFT,true)
		text("WASD / MOVE",287,502,10,GREY)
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
	if g.build.is_empty(): text("Q / CYCLE AMMO" if g.available()>1 else "SPACE / DASH",818,502,10,PAPER,RIGHT)
	for i in g.build.size():
		var key:=g.build[i]
		image("mod_"+key,Vector2(723+i*28,501),11,Color(g.catalog.mods[key].color))
