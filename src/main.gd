extends "res://src/preview.gd"

func _draw() -> void:
	buttons.clear()
	if game.state in ["home","guide"]: title()
	else: arena()
	if game.state not in ["home","play","burst"]:
		box(0,0,840,525,Color("04070bf2"))
		buttons.clear()
		match game.state:
			"reward": chamber_reward()
			"draft": selection()
			"paused": pause_menu()
			"guide": guide()
			"win","lost": results()
	var live:=game.state=="play"
	var x:=720 if live else 729
	var y:=12 if live else 25
	button("mute",Rect2(x,y,34,26),"OFF" if muted else "SND",false,GREY if muted else PAPER)
	button("screen",Rect2(x+39,y,31,26),"[ ]")
	if live: button("pause",Rect2(x+75,y,26,26),"II")
	if show_fps:
		text("%d FPS"%Engine.get_frames_per_second(),562 if live else 705,26 if live else 38,10,LIME,RIGHT)

func title() -> void:
	draw_texture_rect(images.veil,Rect2(0,0,840,525),false)
	for i in 68:
		box(365+fmod(i*231.1+now*7,490),525-fmod(i*94.61+now*(2+i%5),525),1,1,Color(LIME,.52))
	for i in 3: draw_line(Vector2(42+7*i,42),Vector2(46+7*i,29),LIME,4,true)
	text("SIXTRACK   /   ARCADE",70,36,10)
	box(54,131,25,2,LIME)
	text("LOOP SHOOTER   //   120 BPM",89,132,10,LIME)
	draw_texture_rect(images.logo,Rect2(49,149,419,75),false)
	text("One round. Every shot repeats.",54,249,13,GREY)
	text("Dash through your trails to reload.",54,268,13,GREY)
	button("start",Rect2(54,301,193,40),"START RUN",true,LIME)
	button("guide",Rect2(54,348,193,32),"CONTROLS      >")
	button("classic",Rect2(54,387,193,29),"QUICK START  /  SIX ROUNDS")
	text("PERSONAL BEST",43,490,10,GREY)
	text("%06d"%record,145,490,13)
	text("ST–06   /   VOL. 04     NATIVE",799,490,10,GREY,RIGHT)

func heading(top: String, big: String, y: float) -> void:
	text(top,420,y,11,LIME,MID)
	text(big,420,y+44,54,PAPER,MID,true)

func wrap_line(msg: String, x: float, y: float, width: float, size:=11, color:=GREY) -> void:
	var part:=""
	for word in msg.split(" "):
		var next:=word if part=="" else part+" "+word
		if MONO.get_string_size(next,LEFT,-1,size).x>width:
			text(part,x,y,size,color)
			y+=size*1.45
			part=word
		else: part=next
	text(part,x,y,size,color)

func chamber_reward() -> void:
	var g:=game
	var elapsed:=1.-float(g.reward_left)/Sim.REWARD_TICKS
	var charge:=1. if rig.simple else smoothstep(.05,.26,elapsed)
	var pulse:=0. if rig.simple else sin(PI*smoothstep(.12,.64,elapsed))
	text(g.stage_label()+" COMPLETE",420,150,13,LIME,MID)
	text("+1 SHOT",420,209,68,PAPER,MID,true)
	for i in 6:
		var at:=Vector2(420+(i-2.5)*49,281)
		var added:=i==g.capacity-1
		var filled:=i<g.capacity
		var tint:=LIME if filled else Color("37434b")
		if added:
			image("halo",at,37.+16.*pulse,Color(LIME,.56*charge))
			ring(at,19.+pulse*4.,Color(LIME,.8*charge),1.5)
		dot(at,15,INK)
		ring(at,15,tint,1.6)
		if filled:
			dot(at,10.*charge if added else 10.,tint)
			dot(at,4.5,INK)
			dot(at,2.5,PAPER)
	text("%d ROUNDS LOADED"%g.capacity,420,331,13,LIME,MID)
	text("NEXT  /  "+g.next_name(),420,404,11,GREY,MID)
	box(276,370,288,1.5,Color("303a41"))
	box(276,370,288*elapsed,1.5,LIME)

func upgrade_description(key: String) -> String:
	if key=="stride" and game.dash_to_cursor: return "Move 22% faster and dash 20% faster."
	return game.catalog.mods[key].description

func selection() -> void:
	var g:=game
	var ready:=g.pick_delay==0
	var cleared:="LEVEL %02d  /  BOSS DEFEATED"%g.level if g.relic else g.stage_label()+" COMPLETE"
	heading(cleared+"   /   %d OF %d HP"%[g.hp,g.max_hp],"CHOOSE A RELIC" if g.relic else "CHOOSE AN UPGRADE",61)
	for i in g.offers.size():
		var key:=g.offers[i]
		var entry: Dictionary=g.catalog.mods[key]
		var col:=Color(entry.color)
		var x:=425-110*g.offers.size()+220*i
		var y:=160
		var r:=Rect2(x,y,210,242)
		if ready: buttons.append({"key":"pick%d"%i,"rect":r})
		var active:=ready and r.has_point(pointer)
		var edge:=col if active else (Color("a89061") if g.relic else Color("4b5b67"))
		var panel:=Color("121a22").lerp(col,.094 if active else .017)
		draw_rect(r,panel)
		draw_rect(r,edge,false,1.25)
		box(x+1,y+1,208,30,Color(col,.1 if active else .04))
		box(x+11,y-1,40,2.5,col)
		if g.relic:
			for j in 3: draw_line(Vector2(x+93+7*j,y+22),Vector2(x+98+7*j,y+11),GOLD,3,true)
		text(("RELIC" if g.relic else "BASIC")+"  /  0%d"%(i+1),x+13,y+16,10,GOLD if g.relic else col)
		text("[%d]"%(i+1),x+197,y+16,10,col,RIGHT)
		scope(Vector2(x+105,y+70),key,col,active)
		image("mod_"+key,Vector2(x+26,y+128),16.,col)
		text(entry.title.to_upper(),x+47,y+128,21,PAPER,LEFT,true)
		wrap_line(upgrade_description(key),x+13,y+156,185,11,Color("d0dce2") if active else GREY)
		box(x+13,y+227,184,1,Color(edge,.53))
		for j in 5: box(x+13+j*6,y+225,3,4,col if active else edge)
		if not ready:
			draw_rect(r,Color(INK,.24))
			box(x+13,y+226,184.*(1.-float(g.pick_delay)/Sim.PICK_DELAY),2,col)
	text("NEXT  /  "+g.next_name(),420,441,11,GREY,MID)

func guide() -> void:
	heading("SIXTRACK   /   120 BPM","CONTROLS",48)
	var rows:=[
		["WASD  /  ARROWS","Move","P  /  ESC","Pause"],
		["MOUSE  /  CLICK","Aim and fire","M","Sound"],
		["SPACE  /  RMB","Dash","G","Fullscreen"],
		["F","Fire at nearest","F3","FPS counter"],
		["Q  /  WHEEL","Cycle ammo","F4","Frame limit"],
		["1 – 3","Ammo or draft pick","F5","VSync"],
		["[  /  ]","Beat offset","F6","Effects"]
	]
	for i in rows.size():
		var y:=151+i*27
		for j in 2:
			var x:=117+316*j
			box(x,y+12,284,1,Color("29313a"))
			text(rows[i][j*2],x+4,y,11,LIME)
			text(rows[i][j*2+1],x+280,y,11,PAPER,RIGHT)
	dash_option(323,345)
	button("start",Rect2(323,386,194,40),"START RUN",true,LIME)
	button("home",Rect2(323,434,194,32),"MAIN MENU")

func dash_option(x: int, y: int) -> void:
	button("cursor_dash",Rect2(x,y,194,29),"F7  DASH TO CURSOR "+("ON" if game.dash_to_cursor else "OFF"),false,LIME if game.dash_to_cursor else PAPER)

func pause_menu() -> void:
	var g:=game
	heading(g.stage_label()+"   /   "+g.room_name(),"PAUSED",32)
	text("WASD  move   /   Click  shoot   /   Space  dash   /   Q  cycle ammo",420,118,11,PAPER,MID)
	text("ON BEAT   %d / %d"%[g.perfects,g.attempts],420,138,10,LIME,MID)
	for i in g.build.size():
		var m: Dictionary=g.catalog.mods[g.build[i]]
		text(("RELIC / " if m.relic else "")+m.title.to_upper(),88,156+i*16,10,Color(m.color))
		text(upgrade_description(g.build[i]),245,156+i*16,10,GREY)
	button("fps",Rect2(110,273,142,29),"F3  COUNTER "+("ON" if show_fps else "OFF"))
	button("limit",Rect2(259,273,150,29),"F4  LIMIT "+("OFF" if not cap else "%d FPS"%cap))
	button("vsync",Rect2(416,273,141,29),"F5  VSYNC "+("ON" if vsync else "OFF"),false,LIME if vsync else PAPER)
	button("effects",Rect2(564,273,166,29),"F6  EFFECTS "+("REDUCED" if rig.simple else "FULL"))
	dash_option(175,313)
	button("earlier",Rect2(407,313,30,29),"-")
	text("BEAT OFFSET  %+d ms"%g.offset_ms,529,328,11,PAPER,MID)
	button("later",Rect2(621,313,30,29),"+")
	text("ON  /  Reach the cursor anywhere in the arena." if g.dash_to_cursor else "OFF  /  Dash toward the cursor within normal range.",420,359,10,GREY,MID)
	button("pause",Rect2(323,384,194,40),"RESUME",true,LIME)
	button("home",Rect2(323,432,194,32),"MAIN MENU")

func results() -> void:
	var g:=game
	var won:=g.state=="win"
	heading("ALL LEVELS CLEARED" if won else g.stage_label()+"   /   "+g.room_name(),"CORE DESTROYED" if won else "SIGNAL LOST",92)
	text("RUN SCORE    /    %06d"%g.score,420,192,14,PAPER,MID)
	var stats:=[str(g.kills),str(g.loops),str(g.reclaims),"%d / %d"%[g.perfects,g.attempts]]
	for i in 4:
		var x:=116+154*i
		box(x,220,144,79,Color("151a20"))
		box(x,220,144,2,LIME)
		text(["KILLS","LOOP KILLS","RECLAIMED","ON BEAT"][i],x+72,242,11,LIME,MID)
		text(stats[i],x+72,272,24,PAPER,MID,true)
	button("again",Rect2(323,336,194,40),"PLAY AGAIN",true,LIME)
	button("home",Rect2(323,384,194,32),"MAIN MENU")
