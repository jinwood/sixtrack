extends "res://src/preview.gd"

func _draw() -> void:
	buttons.clear()
	if game.state=="soundcheck": soundcheck()
	elif game.state in ["home","guide"]: title()
	elif game.state=="rush_menu": draw_texture_rect(images.veil,Rect2(0,0,840,525),false)
	else: arena()
	if game.state not in ["home","play","burst","soundcheck"]:
		box(0,0,840,525,Color("04070bf2"))
		buttons.clear()
		match game.state:
			"reward": chamber_reward()
			"intro": headliner_intro()
			"complete": completion_screen()
			"draft": selection()
			"module": module_selection()
			"paused": pause_menu()
			"guide": guide()
			"rush_menu": rush_menu()
			"win","lost": results()
	var live:=game.state=="play"
	var x:=720 if live else 729
	var y:=12 if live else 25
	button("mute",Rect2(x,y,34,26),"OFF" if muted else "SND",false,GREY if muted else PAPER)
	button("screen",Rect2(x+39,y,31,26),"[ ]")
	if live: button("pause",Rect2(x+75,y,26,26),"II")
	if show_fps:
		text("%d FPS"%Engine.get_frames_per_second(),562 if live or game.state=="soundcheck" else 705,26 if live else 38,10,LIME,RIGHT)

func title() -> void:
	draw_texture_rect(images.veil,Rect2(0,0,840,525),false)
	for i in 68:
		box(365+fmod(i*231.1+now*7,490),525-fmod(i*94.61+now*(2+i%5),525),1,1,Color(LIME,.52))
	for i in 3: draw_line(Vector2(42+7*i,42),Vector2(46+7*i,29),LIME,4,true)
	text("SIXTRACK   /   ARCADE",70,36,10)
	box(54,156,25,2,LIME)
	text("LOOP SHOOTER   //   120 BPM",89,157,10,LIME)
	draw_texture_rect(images.logo,Rect2(49,174,419,75),false)
	button("start",Rect2(54,290,193,38),"START RUN",true,LIME)
	button("classic",Rect2(54,334,193,27),"QUICK START  /  SIX ROUNDS")
	button("rush_menu",Rect2(54,367,193,27),"BOSS RUSH  /  PRACTICE",false,GOLD)
	button("guide",Rect2(54,400,193,27),"CONTROLS      >")
	button("soundcheck",Rect2(54,433,193,27),"SOUNDCHECK  /  SIX TRACKS")
	text("PERSONAL BEST",43,490,10,GREY)
	text("%06d"%record,145,490,13)
	if game.god_mode: text("F8  /  GOD MODE ON",799,490,10,GOLD,RIGHT)
	else: text("VOL. 05   /   V%s"%ProjectSettings.get_setting("application/config/version"),799,490,10,GREY,RIGHT)

func rush_menu() -> void:
	text("SIXTRACK   /   PRACTICE",64,50,11,GOLD)
	text("BOSS RUSH",62,96,54,PAPER,LEFT,true)
	button("home",Rect2(593,42,120,28),"MAIN MENU")
	text("ALL SIX BOSSES",64,166,19,LIME,LEFT,true)
	text("Six headliners. One set.",64,199,12,PAPER)
	button("rush",Rect2(64,282,223,38),"FULL RUSH",true,LIME)
	text("R   /   Retry current boss",64,360,11,PAPER)
	text("No personal bests in Boss Rush.",64,381,11,GREY)
	god_option(64,415)
	box(326,147,1,304,Color("33404a"))
	text("BOSS SELECT",365,130,19,PAPER,LEFT,true)
	text("1–6   /   Single fight",776,130,11,GREY,RIGHT)
	for i in Sim.GENRES.size():
		var r:=Rect2(365,150+i*35,411,31)
		var col: Color=Sim.ACCENTS[i]
		buttons.append({"key":"boss%d"%(i+1),"rect":r})
		draw_rect(r,Color(col,.22 if r.has_point(pointer) else .075))
		box(r.position.x,r.position.y,3,31,col)
		var y:=r.get_center().y
		text("%02d"%(i+1),379,y,11,col)
		text(Sim.HEADLINERS[i],412,y,16,PAPER,LEFT,true)
		text(Sim.GENRES[i]+"    >",761,y,11,col,RIGHT)
	text("PULSE MODULES   %d / 3"%practice_modules.size(),365,382,12,BLUE)
	button("rounds",Rect2(648,368,128,27),"ROUNDS  /  %d"%practice_rounds)
	var keys: Array=game.catalog.modules.keys()
	for i in keys.size():
		var key: String=keys[i]
		var entry: Dictionary=game.catalog.modules[key]
		var r:=Rect2(365+(i%3)*139,403+(i/3)*35,133,30)
		var on:=key in practice_modules
		var enabled:=on or practice_modules.size()<Sim.Pulse.LIMIT
		var col:=Color(entry.color) if enabled else Color("53616b")
		if enabled: buttons.append({"key":"socket_"+key,"rect":r})
		draw_rect(r,col if on else Color("141e26"))
		draw_rect(r,col if on or r.has_point(pointer) else Color("37434b"),false,1.)
		module_icon(key,r.position+Vector2(17,15),9,INK if on else col)
		text(entry.title.to_upper(),r.position.x+34,r.position.y+15,11,INK if on else col)
		if enabled and r.has_point(pointer): text(entry.description,570,490,11,col,MID)

func soundcheck() -> void:
	var g:=game
	var col:=g.accent()
	var count: int=[0,1,2,4,6][g.arrangement]
	for i in count:
		var m:=g.mobs[i+1]
		var angle:=i*TAU/count+(0. if rig.simple else g.seconds*TAU/16.)
		var radial:=Vector2.UP.rotated(angle)
		paint_enemy(m,OFFSET,Sim.CENTER+radial*112.)
	box(0,0,840,74,INK)
	box(0,451,840,74,INK)
	text("SOUNDCHECK",40,38,22,PAPER,LEFT,true)
	text("120 BPM",192,39,11,GREY)
	button("home",Rect2(607,25,110,26),"MAIN MENU")
	text("TRACK  %02d / 06"%g.level,62,219,11,col)
	text(g.genre(),61,255,34,PAPER,LEFT,true)
	text(g.headliner(),62,289,13,col)
	text("MIX  /  %d OF 4"%g.arrangement,625,219,11,col)
	for i in 5:
		var rect:=Rect2(625+28*i,237,24,34)
		buttons.append({"key":"mix%d"%i,"rect":rect})
		draw_rect(rect,Color(INK,.84))
		var h:=4.+i*5.
		box(rect.position.x+4,266-h,16,h,PAPER if rect.has_point(pointer) else (col if i<=g.arrangement else Color("4b5660")))
	text(["PULSE","BASS","RHYTHM","LEAD","FULL MIX"][g.arrangement],625,289,11,PAPER)
	for i in Sim.GENRES.size():
		var x:=34+i*129
		var active:=g.level==i+1
		var r:=Rect2(x,468,125,38)
		buttons.append({"key":"track%d"%(i+1),"rect":r})
		draw_rect(r,col if active else Color("1d252d") if r.has_point(pointer) else Color("10161c"))
		text("%02d"%(i+1),x+10,488,10,INK if active else Sim.ACCENTS[i])
		text(Sim.GENRES[i],x+31,487,13,INK if active else PAPER,LEFT,true)

func headliner_intro() -> void:
	var g:=game
	heading("TRACK %02d   /   %s   /   BOSS"%[g.level,g.genre()],g.headliner(),201)
	box(276,304,288,1.5,Color("303a41"))
	box(276,304,288*(1.-float(g.reward_left)/Sim.REWARD_TICKS),1.5,g.accent())

func completion_screen() -> void:
	var g:=game
	var tint:=g.accent()
	var duration:=Sim.REWARD_TICKS if g.boss else Sim.SET_CLEAR_TICKS
	var elapsed:=1.-float(g.reward_left)/duration
	var pulse:=0. if rig.simple else sin(PI*smoothstep(0.,.52,elapsed))
	var center:=Vector2(420,262)
	image("halo",center,300,Color(tint,.13+.07*pulse))
	for r in [181,185,194,198,202]:
		ring(center,r,Color(tint,.1),1.)
	ring(center,194,Color(tint,.55),2.,1. if rig.simple else smoothstep(0.,.94,elapsed))
	text("TRACK %02d / %02d    •    %s"%[g.level,Sim.GENRES.size(),g.genre()],420,169,13,tint,MID)
	text(g.completion_title(),420,229,64,PAPER,MID,true)
	if not g.boss:
		text("SET %02d   /   %s"%[g.wave+1,g.room_name()],420,284,13,GREY,MID)
		text("%d / %d XP"%[g.xp,g.xp_goal()],420,333,14,MINT,MID)
		xp_bar(300,352,240,7)
		return
	text(g.headliner()+" DEFEATED",420,284,13,GREY,MID)
	box(300,349,240,2,Color("35434e"))
	box(300,349,48*(g.level-1),2,tint)
	for i in Sim.GENRES.size():
		var at:=Vector2(300+48*i,350)
		var active:=i==g.level-1
		var color: Color=Sim.ACCENTS[i] if i<g.level else Color("53616b")
		if active:
			image("halo",at,38+12*pulse,Color(tint,.65))
			ring(at,16+6*pulse,tint,1.5)
		dot(at,10,INK)
		ring(at,9,color,1.5)
		if i<g.level: dot(at,5,color)

func chamber_reward() -> void:
	var g:=game
	var elapsed:=1.-float(g.reward_left)/Sim.REWARD_TICKS
	var charge:=1. if rig.simple else smoothstep(.05,.26,elapsed)
	var pulse:=0. if rig.simple else sin(PI*smoothstep(.12,.64,elapsed))
	text(g.stage_label()+" COMPLETE",420,150,13,LIME,MID)
	text("CHAMBER",420,209,68,PAPER,MID,true)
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
	text("Another mouth in the choir.",420,331,13,LIME,MID)
	text("NEXT  /  "+g.next_name(),420,404,11,GREY,MID)
	box(276,370,288,1.5,Color("303a41"))
	box(276,370,288*elapsed,1.5,LIME)

func guide() -> void:
	heading("SIXTRACK   /   120 BPM","CONTROLS",28)
	var rows:=[
		["WASD  /  ARROWS","Move and steer","P  /  ESC","Pause"],
		["SHIFT  (HOLD)","Brake and focus","ENTER","Start or resume"],
		["MOUSE  /  CLICK","Aim and fire","M","Sound"],
		["SPACE  /  RMB","Dash","G","Fullscreen"],
		["F","Fire at nearest","F3","FPS counter"],
		["1 – 3","Choose a card","F4","Frame limit"],
		["R  /  BOSS RUSH","Retry","F5","VSync"],
		["[  /  ]","Beat offset","F6","Effects"]
	]
	for i in rows.size():
		var y:=132+i*31
		for j in 2:
			var x:=117+316*j
			box(x,y+12,284,1,Color("29313a"))
			text(rows[i][j*2],x+4,y,11,LIME)
			text(rows[i][j*2+1],x+280,y,11,PAPER,RIGHT)
	dash_option(217,392)
	god_option(429,392)
	button("start",Rect2(217,433,194,40),"START RUN",true,LIME)
	button("home",Rect2(429,433,194,40),"MAIN MENU")
	text("F9  /  Skip current set or boss during play. Disables personal best.",420,497,10,GOLD,MID)

func dash_option(x: int, y: int) -> void:
	button("cursor_dash",Rect2(x,y,194,29),"F7  DASH TO CURSOR "+("ON" if game.dash_to_cursor else "OFF"),false,LIME if game.dash_to_cursor else PAPER)

func god_option(x: int, y: int) -> void:
	button("god_mode",Rect2(x,y,194,29),"F8  GOD MODE "+("ON" if game.god_mode else "OFF"),false,GOLD if game.god_mode else PAPER)

func pause_menu() -> void:
	var g:=game
	heading(g.stage_label()+"   /   "+g.genre()+"   /   "+g.room_name(),"PAUSED",32)
	text("ON BEAT   %d / %d"%[g.perfects,g.attempts],420,111,10,GREY,MID)
	module_slots(g.modules,136)
	var rows:=ceili(g.build.size()*.5)
	for i in g.build.size():
		var m: Dictionary=g.catalog.mods[g.build[i]]
		var x:=118+324*(i/rows)
		var y:=210+18*(i%rows)-(rows-1)*9
		if m.relic: ring(Vector2(x,y),9,GOLD,1.)
		mod_icon(g.build[i],Vector2(x,y),7.,Color(m.color))
		text(m.title.to_upper(),x+16,y,10,Color(m.color))
		text(m.description,x+105,y,10,GREY)
	button("fps",Rect2(110,273,142,29),"F3  COUNTER "+("ON" if show_fps else "OFF"))
	button("limit",Rect2(259,273,150,29),"F4  LIMIT "+("OFF" if not cap else "%d FPS"%cap))
	button("vsync",Rect2(416,273,141,29),"F5  VSYNC "+("ON" if vsync else "OFF"),false,LIME if vsync else PAPER)
	button("effects",Rect2(564,273,166,29),"F6  EFFECTS "+("REDUCED" if rig.simple else "FULL"))
	dash_option(110,313)
	god_option(311,313)
	button("earlier",Rect2(512,313,30,29),"-")
	text("BEAT OFFSET  %+d ms"%g.offset_ms,621,328,11,PAPER,MID)
	button("later",Rect2(700,313,30,29),"+")
	if g.test_run:
		text("TEST RUN  /  Personal best disabled for this run",420,359,10,GOLD,MID)
	text("F9  /  Skip set or boss during play. Disables personal best.",420,490,10,GREY,MID)
	button("pause",Rect2(323,384,194,40),"RESUME",true,LIME)
	if g.rush:
		button("retry",Rect2(217,432,194,32),"R  /  RETRY BOSS")
		button("rush_menu",Rect2(429,432,194,32),"BOSS SELECT")
	else: button("home",Rect2(323,432,194,32),"MAIN MENU")

func results() -> void:
	var g:=game
	var won:=g.state=="win"
	var title:="ALL TRACKS CLEARED" if won and not g.practice else g.stage_label()+"   /   "+g.room_name()
	heading(title,"CORE DESTROYED" if won else "SIGNAL LOST",92)
	text(("TEST RUN" if g.test_run else "RUN SCORE")+"    /    %06d"%g.score,420,192,14,PAPER,MID)
	var stats:=[str(g.kills),str(g.loops),str(g.reclaims),"%d / %d"%[g.perfects,g.attempts]]
	for i in 4:
		var x:=116+154*i
		box(x,220,144,79,Color("151a20"))
		box(x,220,144,2,LIME)
		text(["KILLS","LOOP KILLS","RECLAIMED","ON BEAT"][i],x+72,242,11,LIME,MID)
		text(stats[i],x+72,272,24,PAPER,MID,true)
	button("again",Rect2(323,336,194,40),"RETRY BOSS" if g.rush and (not won or g.practice) else "PLAY AGAIN",true,LIME)
	if g.rush: button("rush_menu",Rect2(323,384,194,32),"BOSS SELECT")
	button("home",Rect2(323,424 if g.rush else 384,194,32),"MAIN MENU")
