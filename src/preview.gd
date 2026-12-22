extends "res://src/arena.gd"

# The two bundles of traces leave a quiet band through the centre for text.
func interlude() -> void:
	var time:=0. if rig.simple else now
	draw_rect(SCREEN,palette.night)
	var paused:=game.state=="paused"
	for side in [-1.,1.]:
		var col: Color=palette.rim if side<0 else palette.enemy
		image("halo",Vector2(420+side*(SCREEN.size.x*.5-25),265),165 if paused else 270,Color(col,.18 if paused else .42))
		for i in (3 if paused else 6):
			var path:=PackedVector2Array()
			for j in 81:
				var y:=j/80.
				var u:=y*TAU+time*.36+i*.22
				var width:=33.+24.*cos(u)+22.*sin(u*2.+i*.29)+i*3.
				path.append(Vector2(420.+side*(SCREEN.size.x*.5-width),SCREEN.position.y+SCREEN.size.y*y))
			draw_polyline(path,Color(col.lerp(palette.beam,i*.14),.14+i*.034),1.,true)
	if paused: return
	for i in 72:
		var x:=SCREEN.position.x+fposmod(i*157.71,SCREEN.size.x-10.)+5.
		var y:=SCREEN.position.y+fposmod(i*71.592-time*(1.+i%5),SCREEN.size.y)
		box(x,y,1.,1.,Color(palette.beam,.26))
	if game.state in ["complete","intro","lost","win"]:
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
	var unlocked:=g.pick_delay==0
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
		if unlocked: buttons.append({"key":"pick%d"%i,"rect":r})
		var active:=unlocked and r.has_point(pointer)
		sleeve(r,col,active,g.relic)
		var rank:=g.tier(key)+1
		if g.relic:
			for j in 3: draw_line(Vector2(x+14+7*j,y+23),Vector2(x+19+7*j,y+12),GOLD,3,true)
		else:
			text("TIER %d / %d"%[rank,Sim.MAX_TIER],x+15,y+18,11,col)
			for j in Sim.MAX_TIER:
				box(x+89+j*10,y+15,7,6,col if j<rank else Color(col,.2))
		text("[%d]"%(i+1),x+208,y+18,11,col,RIGHT)
		reward_disc(Vector2(x+111,y+105),key,col,active)
		text(entry.title.to_upper(),x+111,y+208,27,col,MID,true)
		text(item_description(entry,g.weapon,rank),x+111,y+242,12,PAPER if active else GREY,MID)
		box(x+13,y+274,196,1,Color(col,.53))
		if not unlocked:
			draw_rect(r,Color(INK,.24))
			box(x+13,y+273,196.*(1.-float(g.pick_delay)/Sim.PICK_DELAY),2,col)
	text("NEXT  /  "+g.next_name(),420,471,11,Sim.ACCENTS[g.level] if g.relic else g.accent(),MID)

func module_slots(y: float, weapon:=game.weapon) -> void:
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
		text(item_description(entry,weapon),x+39,y+7,10,PAPER)

func weapon_icon(key: String, at: Vector2, col: Color) -> void:
	image("halo",at,45.,Color(col,.6))
	ring(at,29.,Color(col,.55),1.)
	match key:
		"saber":
			for arc in [18.,24.]:
				draw_arc(at+Vector2(-9,6),arc,-1.52,.2,20,col,2.5,true)
			draw_line(at+Vector2(-16,13),at+Vector2(6,-4),PAPER,3.,true)
		"lance":
			draw_line(at+Vector2(-16,16),at+Vector2(3,-3),col,3.,true)
			facet([at-Vector2(6,5),at+Vector2(17,-17),at+Vector2(5,6),at],col,2.)
		_:
			for i in [-1,0,1]:
				var origin:=at+Vector2(-16,7*i)
				draw_line(origin,origin+Vector2(34-abs(i)*9,0),col,2.,true)
				dot(origin,2.,PAPER)

func module_selection() -> void:
	var g:=game
	var unlocked:=g.pick_delay==0
	var full:=g.modules.size()==Sim.Pulse.LIMIT
	var weapon:=g.weapon.to_upper()
	heading("TRACK %02d COMPLETE    /    EQUIPPED   %s"%[g.level,weapon],"WEAPON CHOICE",23)
	var preview:=g.weapon
	var has_swap:=false
	var count:=g.choice_count()
	for i in count:
		var key:=g.offers[i]
		var swap:=key in Sim.Pulse.WEAPONS
		var r:=Rect2(426-117*count+234*i,165,222,205)
		if unlocked: buttons.append({"key":"pick%d"%i,"rect":r})
		var active:=unlocked and r.has_point(pointer)
		var x:=r.get_center().x
		var y:=r.position.y
		var col:=weapon_color(key) if swap else Color(g.catalog.modules[key].color)
		sleeve(r,col,active)
		text(("REPLACE " if swap else "ADD TO ")+weapon,r.position.x+14,y+19,10,col)
		text("[%d]"%(i+1),r.end.x-14,y+19,11,col,RIGHT)
		var center:=Vector2(x,y+70)
		if swap:
			has_swap=true
			if active: preview=key
			weapon_icon(key,center,col)
			text(key.to_upper(),x,y+125,25,col,MID,true)
			text(weapon_summary(key),x,y+153,11,PAPER,MID)
			var pattern:=Sim.Pulse.new(g.modules,false,key)
			var stats:="%s DMG   /   %d REACH"%[str(pattern.damage).trim_suffix(".0"),pattern.reach] if pattern.groove==0 else "ORBITING DISCS"
			text(stats,x,y+178,10,GREY,MID)
		else:
			var entry: Dictionary=g.catalog.modules[key]
			image("halo",center,52.,Color(col,.46))
			module_icon(key,center,22.,col)
			text(entry.title.to_upper(),x,y+125,25,col,MID,true)
			text(item_description(entry,g.weapon),x,y+153,11,PAPER,MID)
			text("CHIP SLOT %d / %d"%[g.modules.size()+1,Sim.Pulse.LIMIT],x,y+178,10,GREY,MID)
		if not unlocked:
			draw_rect(r,Color(INK,.24))
			box(r.position.x+12,r.end.y-2,(r.size.x-24)*(1.-float(g.pick_delay)/Sim.PICK_DELAY),2,col)
	module_slots(121,preview)
	var hint:="CHIPS APPLY TO ALL CHAMBERS"
	if has_swap: hint="SWAPPING KEEPS YOUR CHIPS"
	if full: hint="ALL CHIP SLOTS FULL    /    SWAPPING KEEPS YOUR CHIPS"
	text(hint,420,398,11,MINT,MID)
	var through:=mini(g.level+2,Sim.ORCHESTRA)
	var lock:="THROUGH TRACK %02d"%through if through<Sim.ORCHESTRA else "THROUGH THE FINALE"
	text("YOUR WEAPON STAYS EQUIPPED "+lock,420,424,10,GREY,MID)
	if unlocked: button("pass_module",Rect2(344,456,152,28),"[0]   PASS")
	text("NEXT  /  "+g.next_name(),420,503,11,Sim.ACCENTS[g.level],MID)
