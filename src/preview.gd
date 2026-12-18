extends "res://src/arena.gd"

func heading(top: String, big: String, y: float) -> void:
	text(top,420,y,11,LIME,MID)
	text(big,420,y+44,54,PAPER,MID,true)

# A record label is the player's only glimpse of a reward before taking it.
func reward_disc(at: Vector2, key: String, tint: Color, active: bool) -> void:
	var shine:=1. if active else .55
	image("halo",at,104,Color(tint,.22*shine))
	dot(at,69,INK)
	ring(at,69,Color(tint,.48*shine),1.)
	for radius in range(39,68,3):
		ring(at,radius,Color(tint,.14 if radius%4 else .25),.8)
		for angle in [-1.1,PI-1.1]:
			draw_arc(at,radius,angle,angle+.52,16,Color(PAPER,.12*shine),1.4,true)
	ring(at,35,Color(tint,.85),1.5)
	dot(at,33,INK.lerp(tint,.16))
	mod_icon(key,at,24.,tint)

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
		var col:=Color(entry.color)
		var x:=426-117*count+234*i
		var y:=143
		var r:=Rect2(x,y,222,290)
		if ready: buttons.append({"key":"pick%d"%i,"rect":r})
		var active:=ready and r.has_point(pointer)
		var edge:=Color("a89061") if g.relic else Color("4b5b67")
		if active: edge=col
		draw_rect(r,Color("121a22").lerp(col,.094 if active else .017))
		draw_rect(r,edge,false,1.25)
		box(x+11,y-1,40,2.5,col)
		if g.relic:
			for j in 3: draw_line(Vector2(x+14+7*j,y+23),Vector2(x+19+7*j,y+12),GOLD,3,true)
		text("[%d]"%(i+1),x+208,y+18,11,col,RIGHT)
		reward_disc(Vector2(x+111,y+105),key,col,active)
		text(entry.title.to_upper(),x+111,y+208,27,col,MID,true)
		text(entry.description,x+111,y+242,12,PAPER if active else GREY,MID)
		box(x+13,y+274,196,1,Color(edge,.53))
		if not ready:
			draw_rect(r,Color(INK,.24))
			box(x+13,y+273,196.*(1.-float(g.pick_delay)/Sim.PICK_DELAY),2,col)
	text("NEXT  /  "+g.next_name(),420,471,11,Sim.ACCENTS[g.level] if g.relic else g.accent(),MID)

func module_slots(modules: Array, y: float) -> void:
	text("PULSE",237,y,15,BLUE,RIGHT,true)
	for i in Sim.Pulse.LIMIT:
		var x:=251+i*117
		var r:=Rect2(x,y-11,111,22)
		if i<modules.size():
			var key: String=modules[i]
			var part: Dictionary=game.catalog.modules[key]
			var col:=Color(part.color)
			draw_rect(r,INK.lerp(col,.15))
			module_icon(key,Vector2(x+14,y),7.,col)
			text(part.title.to_upper(),x+29,y,10,col)
		else:
			draw_rect(r,Color("364552"),false,1.)
			text("—",x+55,y,12,GREY,MID)

func module_selection() -> void:
	var ready:=game.pick_delay==0
	heading("WEAPON MODULE    /    %02d OF 03"%(Sim.MODULE_STOPS.find(game.level)+1),"MODIFY PULSE",33)
	module_slots(game.modules,128)
	for i in game.offers.size():
		var key:=game.offers[i]
		var entry: Dictionary=game.catalog.modules[key]
		var col:=Color(entry.color)
		var x:=186+234*i
		var r:=Rect2(x-111,163,222,248)
		if ready: buttons.append({"key":"pick%d"%i,"rect":r})
		var active:=ready and r.has_point(pointer)
		var edge:=col if active else Color("496172")
		draw_rect(r,Color("101922").lerp(col,.12 if active else .02))
		draw_rect(r,edge,false,1.5)
		box(x-110,164,220,26,Color(col,.09))
		text("MODULE",x-98,177,10,col)
		text("[%d]"%(i+1),x+98,177,11,col,RIGHT)
		# Socket pins and short copper traces distinguish modules from records.
		var center:=Vector2(x,262)
		for side in [-1,1]:
			for row in range(-2,3):
				var pin:=center+Vector2(43*side,12*row)
				var end:=pin+Vector2(39*side,10*row)
				draw_line(pin,end,Color(col,.32),1.,true)
				dot(end,2.,col)
				draw_line(pin,pin+Vector2(9*side,0),col,4.)
		draw_rect(Rect2(center-Vector2(44,44),Vector2(88,88)),INK)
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
