extends "res://src/arena.gd"

# The two bundles of traces leave a quiet band through the centre for text.
func interlude() -> void:
	var time:=0. if rig.simple else now
	draw_rect(SCREEN,Color(palette.night,.92 if game.state=="paused" else 1.))
	for side in [-1.,1.]:
		var col: Color=palette.rim if side<0 else palette.enemy
		image("halo",Vector2(420+side*(SCREEN.size.x*.5-25),265),270,Color(col,.42))
		for i in 6:
			var path:=PackedVector2Array()
			for j in 81:
				var y:=j/80.
				var u:=y*TAU+time*.36+i*.22
				var width:=33.+24.*cos(u)+22.*sin(u*2.+i*.29)+i*3.
				path.append(Vector2(420.+side*(SCREEN.size.x*.5-width),SCREEN.position.y+SCREEN.size.y*y))
			draw_polyline(path,Color(col.lerp(palette.beam,i*.14),.14+i*.034),1.,true)
	for i in 72:
		var x:=SCREEN.position.x+fposmod(i*157.71,SCREEN.size.x-10.)+5.
		var y:=SCREEN.position.y+fposmod(i*71.592-time*(1.+i%5),SCREEN.size.y)
		box(x,y,1.,1.,Color(palette.beam,.26))
	if game.state in ["complete","intro","reward","lost","win"]:
		var at:=Vector2(420,262)
		for j in 6:
			var angle:=j*PI/3.+time*.14
			draw_arc(at,206.+j%2*4.,angle,angle+.96,36,Color(palette.beam,.21),1.,true)
			draw_arc(at,218.,angle+.02,angle+.23,14,Color(palette.ship,.39),1.6,true)

func headline(msg: String, x: float, y: float, size: int, align:=MID) -> void:
	text(msg,x+1.35,y+1.35,size,Color(palette.enemy,.77),align,true)
	text(msg,x-1.,y-.8,size,Color(palette.ship,.53),align,true)
	text(msg,x,y,size,PAPER,align,true)

func heading(top: String, big: String, y: float) -> void:
	text(top,420,y,11,palette.ship,MID)
	headline(big,420,y+44,52)

func sleeve(r: Rect2, tint: Color, active: bool, relic:=false) -> void:
	var a:=r.position
	var b:=r.end
	var edge:=GOLD if relic else tint
	var path:=PackedVector2Array([a+Vector2(14,0),Vector2(b.x,a.y),b-Vector2(0,14),b-Vector2(14,0),Vector2(a.x,b.y),a+Vector2(0,14)])
	draw_colored_polygon(path,palette.night.lerp(tint,.15 if active else .049))
	path.append(path[0])
	draw_polyline(path,Color(edge,1. if active else .57),2. if active else 1.,true)
	draw_line(path[0],path[0]+Vector2(45,0),edge,2.8)
	draw_line(path[3]-Vector2(45,0),path[3],edge,2.8)
	if active:
		image("halo",r.get_center(),r.size.x*.68,Color(tint,.27))

# Record sleeves use the six voices of the title, with a different frequency
# for each upgrade. Hovering brings the innermost trace into phase.
func reward_disc(at: Vector2, key: String, tint: Color, active: bool) -> void:
	var time:=0. if rig.simple else now
	var frequency:=3+posmod(key.hash(),5)
	var shine:=1. if active else .65
	image("halo",at,102,Color(tint,.5*shine))
	dot(at,70,palette.night)
	ring(at,69,Color(tint,.7),1.)
	for i in 6:
		var phase:=i*.69-time*(1.5 if active else .62)
		var wave:=PackedVector2Array()
		for j in 97:
			var angle:=j*TAU/96.
			var radius:=49.+i*1.55+sin(frequency*angle+phase)*7.+cos(angle*3.-phase)*3.
			wave.append(at+Vector2.from_angle(angle)*radius)
		draw_polyline(wave,Color(tint.lerp(palette.beam,i*.12),shine*(.42+i*.1)),1.,true)
	for i in 6:
		var start:=i*PI/3.+time*.26
		draw_arc(at,65,start,start+.35,12,Color(PAPER,.64*shine),1.25,true)
	dot(at,33,palette.night.lerp(tint,.12))
	ring(at,33,tint,1.4)
	mod_icon(key,at,23.,tint)

func selection() -> void:
	var g:=game
	var ready:=g.pick_delay==0
	var count:=g.choice_count()
	var cleared:=g.stage_label()+(" DEFEATED" if g.relic else " COMPLETE")
	var prompt:="CHOOSE A RELIC" if g.relic else "CHOOSE AN UPGRADE"
	heading(cleared+"   /   %d OF %d HP"%[g.hp,g.max_hp],prompt,44)
	for i in count:
		var key:=g.offers[i]
		var entry: Dictionary=g.catalog.mods[key]
		var col:=upgrade_ink(key)
		var x:=426-117*count+234*i
		var y:=143
		var r:=Rect2(x,y,222,290)
		if ready: buttons.append({"key":"pick%d"%i,"rect":r})
		var active:=ready and r.has_point(pointer)
		sleeve(r,col,active,g.relic)
		if g.relic:
			for j in 3: draw_line(Vector2(x+14+7*j,y+23),Vector2(x+19+7*j,y+12),GOLD,3,true)
		text("[%d]"%(i+1),x+208,y+18,11,col,RIGHT)
		reward_disc(Vector2(x+111,y+105),key,col,active)
		text(entry.title.to_upper(),x+111,y+208,27,col,MID,true)
		text(entry.description,x+111,y+242,12,PAPER if active else GREY,MID)
		box(x+13,y+274,196,1,Color(col,.53))
		if not ready:
			draw_rect(r,Color(INK,.24))
			box(x+13,y+273,196.*(1.-float(g.pick_delay)/Sim.PICK_DELAY),2,col)
	text("NEXT  /  "+g.next_name(),420,471,11,Sim.ACCENTS[g.level] if g.relic else g.accent(),MID)

func module_slots(y: float) -> void:
	for i in Sim.Pulse.LIMIT:
		var x:=75+i*234
		var r:=Rect2(x,y-17,222,34)
		if i>=game.modules.size():
			draw_rect(r,Color(DIM,.08))
			draw_rect(r,DIM,false,1.)
			text("OPEN SLOT",x+111,y,10,GREY,MID)
			continue
		var key:=game.modules[i]
		var entry: Dictionary=game.catalog.modules[key]
		var tint:=Color(entry.color)
		draw_rect(r,Color(tint,.08))
		draw_rect(r,tint,false,1.)
		module_icon(key,Vector2(x+19,y),11.,tint)
		text(entry.title.to_upper(),x+39,y-7,11,tint)
		text(entry.description,x+39,y+7,10,PAPER)

func module_selection() -> void:
	var ready:=game.pick_delay==0
	heading("MODULES COMBINE ON EVERY SHOT AND REPEAT","MODIFY PULSE",27)
	module_slots(128)
	for i in game.offers.size():
		var key:=game.offers[i]
		var entry: Dictionary=game.catalog.modules[key]
		var col:=Color(entry.color)
		var x:=186+234*i
		var r:=Rect2(x-111,163,222,248)
		if ready: buttons.append({"key":"pick%d"%i,"rect":r})
		var active:=ready and r.has_point(pointer)
		sleeve(r,col,active)
		box(x-98,171,196,15,Color(col,.09))
		text("ADD TO PULSE",x-98,177,10,col)
		text("[%d]"%(i+1),x+98,177,11,col,RIGHT)
		# Six traces terminate in the central socket.
		var center:=Vector2(x,262)
		for side in [-1,1]:
			for row in range(-2,3):
				var pin:=center+Vector2(43*side,12*row)
				var end:=pin+Vector2(39*side,10*row)
				var path:=PackedVector2Array()
				for j in 22:
					var u:=j/21.
					var y:=sin(12.*u+row+(0. if rig.simple else now*4.))*sin(PI*u)
					path.append(pin.lerp(end,u)+Vector2(0,6.*y))
				draw_polyline(path,Color(col,.95 if active else .55),1.25,true)
				dot(end,2.,col)
				draw_line(pin,pin+Vector2(9*side,0),col,4.)
		image("halo",center,85,Color(col,.38))
		draw_rect(Rect2(center-Vector2(44,44),Vector2(88,88)),palette.night)
		draw_rect(Rect2(center-Vector2(44,44),Vector2(88,88)),col,false,1.5)
		draw_rect(Rect2(center-Vector2(36,36),Vector2(72,72)),Color(col,.12))
		module_icon(key,center,24.,col)
		text(entry.title.to_upper(),x,343,28,col,MID,true)
		text(entry.description,x,379,12,PAPER if active else GREY,MID)
		if not ready:
			draw_rect(r,Color(INK,.25))
			box(x-111,409,222.*(1.-float(game.pick_delay)/Sim.PICK_DELAY),2,col)
	if ready: button("pass_module",Rect2(344,429,152,28),"[0]   PASS")
	text("NEXT  /  "+game.next_name(),420,485,11,Sim.ACCENTS[game.level],MID)
