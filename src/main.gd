extends "res://src/arena.gd"

func _draw() -> void:
	buttons.clear()
	if game.state in ["home","guide"]: title()
	else: arena()
	if game.state not in ["home","play","burst"]:
		box(0,0,840,525,Color("04070bf2"))
		buttons.clear()
		match game.state:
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
	box(0,0,840,525,INK)
	var rotation_angle:=now*.095-.65
	draw_set_transform(Vector2(690,254),rotation_angle)
	image("disc",Vector2.ZERO,353)
	for i in 6:
		var a:=i*TAU/6
		var lum:=.18+.82*pow((1+cos(a+now*PI))/2,7)
		var at:=Vector2.from_angle(a)*160
		image("halo",at,80,Color(LIME,lum*.45))
		draw_circle(at,19,Color(LIME,lum))
		draw_circle(at,13,Color(PAPER,lum*.45))
	draw_set_transform(Vector2.ZERO)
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
	button("guide",Rect2(54,348,193,32),"HOW TO PLAY      >")
	if completed: button("classic",Rect2(54,387,193,29),"QUICK START  /  SIX ROUNDS")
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

func selection() -> void:
	var g:=game
	heading("SET 0%d COMPLETE   /   %d OF %d HP"%[g.wave+1,g.hp,g.max_hp],"CHOOSE A RELIC" if g.relic else "CHOOSE AN UPGRADE",61)
	var hint_line:="One last upgrade before the boss."
	if g.wave==0: hint_line="Slug unlocked for set two." if g.classic else "Set two adds a fourth round and Scatter ammo."
	if g.wave==1: hint_line="Choose a relic next." if not g.relic else ("Choose one relic for the rest of your run." if g.classic else "Set three adds Slug. Press 3 in combat for a heavy single hit.")
	text(hint_line,420,157,12,GREY,MID)
	for i in 3:
		var key:=g.offers[i]
		var entry: Dictionary=g.catalog.mods[key]
		var col:=Color(entry.color)
		var x:=95+220*i
		var y:=182
		var r:=Rect2(x,y,210,218)
		buttons.append({"key":"pick%d"%i,"rect":r})
		var active:=r.has_point(pointer)
		draw_rect(r,Color("171d24").lerp(col,.12 if active else (.045 if g.relic else 0.0)))
		draw_rect(r,col if active else Color("47505b"),false,1.2)
		if g.relic: box(x,y,210,2,col)
		text(("RELIC" if g.relic else "BASIC")+"  //  0%d"%(i+1),x+16,y+22,10,col)
		text("[%d]"%(i+1),x+194,y+22,10,col,RIGHT)
		image("mod_"+key,Vector2(x+42,y+65),28,col)
		text(entry.title.to_upper(),x+16,y+113,25,PAPER,LEFT,true)
		wrap_line(entry.description,x+16,y+140,180,11)
	text("NEXT  /  "+("RELIC SELECTION" if g.wave==1 and not g.relic else Sim.ROOMS[g.wave+1]),420,438,11,GREY,MID)

func guide() -> void:
	heading("SURVIVE THREE SETS   /   DESTROY THE CONDUCTOR","HOW TO PLAY",50)
	var keys:=["WASD + CLICK","Q / WHEEL / 1–3","120 BPM"]
	var titles:=["MOVE & SHOOT","MIX AMMO","CATCH THE BEAT"]
	var help_text:=["Click once per shot. Each trail fires every two seconds. Dash over it with Space or right click to reload.","Pulse pierces crowds. Set two adds Scatter for short bursts. Set three adds Slug for heavy hits.","Click as the cursor ring turns lime. Gain +1 damage on that shot and every repeat. Only the first shot of a burst qualifies."]
	for i in 3:
		var x:=95+i*220
		box(x,151,210,148,Color("141a20"))
		box(x,151,210,2,LIME)
		text(keys[i],x+13,171,10,LIME)
		text(titles[i],x+13,194,17,PAPER,LEFT,true)
		wrap_line(help_text[i],x+13,218,186,10)
	text("F  nearest target    P  pause    M  sound    G  fullscreen    F3  FPS    F4  limit    F5  VSync    F6  FX",420,323,10,GREY,MID)
	button("guided",Rect2(323,356,194,40),"SOUNDCHECK",true,LIME)
	button("home",Rect2(323,404,194,32),"MAIN MENU")

func pause_menu() -> void:
	var g:=game
	heading("SOUNDCHECK" if g.lesson!="" else "SET 0%d   /   %s"%[g.wave+1,Sim.ROOMS[g.wave]],"PAUSED",54)
	text("WASD  move   /   Click  shoot   /   Space  dash   /   Q  cycle ammo",420,148,11,PAPER,MID)
	text("ON BEAT   %d / %d      +1 DAMAGE ON THE SHOT AND ITS REPEATS"%[g.perfects,g.attempts],420,173,10,LIME,MID)
	for i in g.build.size():
		var m: Dictionary=g.catalog.mods[g.build[i]]
		text(("RELIC / " if m.relic else "")+m.title.to_upper(),88,197+i*19,10,Color(m.color))
		text(m.description,245,197+i*19,10,GREY)
	button("fps",Rect2(110,273,142,29),"F3  COUNTER "+("ON" if show_fps else "OFF"))
	button("limit",Rect2(259,273,150,29),"F4  LIMIT "+("OFF" if not cap else "%d FPS"%cap))
	button("vsync",Rect2(416,273,141,29),"F5  VSYNC "+("ON" if vsync else "OFF"),false,LIME if vsync else PAPER)
	button("effects",Rect2(564,273,166,29),"F6  EFFECTS "+("REDUCED" if rig.simple else "FULL"))
	button("earlier",Rect2(298,313,30,29),"-")
	text("BEAT OFFSET  %+d ms"%g.offset_ms,420,328,11,PAPER,MID)
	button("later",Rect2(512,313,30,29),"+")
	text("Increase beat offset if your audio arrives late.",420,359,10,GREY,MID)
	button("pause",Rect2(323,384,194,40),"RESUME",true,LIME)
	button("home",Rect2(323,432,194,32),"MAIN MENU")

func results() -> void:
	var g:=game
	var won:=g.state=="win"
	heading("ALL FOUR SETS CLEARED" if won else "SET 0%d   /   %s"%[g.wave+1,Sim.ROOMS[g.wave]],"CORE DESTROYED" if won else "SIGNAL LOST",92)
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
