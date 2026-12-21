extends "res://src/preview.gd"

const MIX_TEXTURES := ["+ PAD","+ ACID","+ IMPACTS","+ CHORDS","+ ORGAN","+ STRINGS"]

func _draw() -> void:
	buttons.clear()
	if game.state=="lab": return
	if game.state=="soundcheck": soundcheck()
	elif game.state=="home": title()
	elif game.state in ["play","burst"]: arena()
	if game.state not in ["home","play","burst","soundcheck"]:
		interlude()
		buttons.clear()
		match game.state:
			"intro": headliner_intro()
			"complete": completion_screen()
			"draft": selection()
			"module": module_selection()
			"paused": pause_menu()
			"guide": guide()
			"playtests": playtests_menu()
			"rush_menu": rush_menu()
			"win","lost": results()
	var live:=game.state=="play"
	var x:=720 if live else 729
	var y:=12 if live else 25
	button("mute",Rect2(x,y,34,26),"OFF" if muted else "SND",false,GREY if muted else PAPER)
	button("screen",Rect2(x+39,y,31,26),"[ ]")
	if live: button("pause",Rect2(x+75,y,26,26),"II")
	if show_fps:
		var fps_x:=582 if game.state in ["play","burst","soundcheck","rush_menu","playtests"] else 705
		var fps_y:=26 if live else 38
		if live and game.world_size!=Sim.SIZE:
			fps_x=314
			fps_y=35
		text("%d FPS"%Engine.get_frames_per_second(),fps_x,fps_y,10,LIME,RIGHT)

func title() -> void:
	bars(Vector2(55,38),10.)
	text("SIXTRACK    /    VOL. 05    /    "+ProjectSettings.get_setting("application/config/version"),91,38,10,PAPER)
	text("P H O S P H O R",54,132,11,palette.beam)
	box(171,131,155,1.,DIM)
	# Offset ink passes on the original wordmark.
	for offset in [-2,2,0]:
		var col: Color=PAPER if offset==0 else (palette.enemy if offset>0 else palette.beam)
		draw_texture_rect(images.logo,Rect2(49+offset,155+offset,335,60),false,col)
	text("LOOP SHOOTER   /   120 BPM",54,237,11,palette.beam)
	button("colour",Rect2(508,477,196,28),"[C]   "+palette.name,false,palette.beam)
	button("start",Rect2(54,259,224,37),"START RUN",true,palette.beam)
	button("classic",Rect2(54,302,224,27),"QUICK START  /  SIX ROUNDS")
	button("rush_menu",Rect2(54,333,224,27),"BOSS RUSH  /  PRACTICE")
	button("playtests",Rect2(54,364,224,27),"PLAYTESTS",false,GOLD)
	button("guide",Rect2(54,395,224,27),"CONTROLS")
	button("soundcheck",Rect2(54,426,224,27),"SOUNDCHECK")
	button("stage_size",Rect2(54,457,224,27),"STAGE  /  "+("OPEN" if game.open_stage else "FIXED"),false,palette.ship)
	text("PERSONAL BEST",54,507,10,GREY)
	text("%06d"%record,156,507,13,PAPER)
	if game.god_mode: text("F8  /  GOD MODE ON",253,507,10,GOLD)

func playtests_menu() -> void:
	text("SIXTRACK   /   120 BPM",80,48,11,palette.ship)
	headline("PLAYTESTS",78,92,50,LEFT)
	button("home",Rect2(593,42,120,28),"MAIN MENU")
	text("LOOP LENGTH",80,147,18,PAPER,LEFT,true)
	text("QUICK START   /   SIX ROUNDS   /   SAME OPENING",760,147,11,GREY,RIGHT)
	loop_card("loop2",80,palette.beam)
	loop_card("loop4",428,palette.ship)
	text("R restarts the run. Pause to try the other loop length.",420,312,11,PAPER,MID)
	box(80,337,680,1,DIM)
	button("odd",Rect2(80,358,184,35),"ODD TIME  /  7/8 + 5/8",false,GOLD)
	text("Destroy the Shifter to keep the next bar in 7/8.",286,376,12,PAPER)
	button("lab",Rect2(80,406,184,35),"WEAPON LAB",false,LIME)
	text("Compare all 42 loadouts against crowds and a boss.",286,424,12,PAPER)
	text("Playtests leave your personal best unchanged.",420,483,11,GREY,MID)

func loop_card(key: String, x: int, tint: Color) -> void:
	var beats:=Sim.Mode.new(key).loop_beats
	var rect:=Rect2(x,169,332,119)
	var active:=rect.has_point(pointer)
	buttons.append({"key":key,"rect":rect})
	sleeve(rect,tint,active)
	text("%d BEATS"%beats,x+18,197,26,tint,LEFT,true)
	text("[%d]   PLAY  >"%beats,x+314,197,11,PAPER,RIGHT)
	text("Half bar   /   1 second" if beats==2 else "Full bar   /   2 seconds   /   DEFAULT",x+18,224,12,PAPER)
	# Two bars of the same three notes. Only the distance between repeats changes.
	for i in 32:
		var phase:=i%(4*beats)
		var h:=18. if phase==0 else (11. if phase in [3,5] else 4.)
		var col:=tint if h>4. else DIM
		if not rig.simple and i==int(now*8.)%32: col=PAPER
		box(x+18+i*9+10*(i/16),257-h*.5,6,h,col)

func weapon_picker(x: float, y: float) -> void:
	text("STARTING WEAPON",x,y-13,11,PAPER)
	text("TAB  /  CYCLE",x+223,y-13,10,GREY,RIGHT)
	var preview:=practice_weapon
	for i in Sim.Pulse.WEAPONS.size():
		var key: String=Sim.Pulse.WEAPONS[i]
		var r:=Rect2(x+i*76,y,71,27)
		buttons.append({"key":"weapon_"+key,"rect":r})
		var selected:=key==practice_weapon
		var hover:=r.has_point(pointer)
		if hover: preview=key
		var col:=weapon_color(key)
		draw_rect(r,col if selected else palette.night.lerp(col,.18 if hover else .06))
		draw_rect(r,PAPER if hover else (col if selected else DIM),false,1.)
		text(key.to_upper(),r.get_center().x,r.get_center().y,12,INK if selected else col,MID)
	text(weapon_summary(preview),x,y+40,10,weapon_color(preview))

# Show the letter printed on the player's own keyboard.
func key_label(position_key: Key) -> String:
	var label:=DisplayServer.keyboard_get_label_from_physical(position_key)
	return OS.get_keycode_string(label if label!=KEY_NONE else position_key)

func rush_menu() -> void:
	text("SIXTRACK   /   PRACTICE",64,50,11,GOLD)
	headline("BOSS RUSH",62,96,54,LEFT)
	button("home",Rect2(593,42,120,28),"MAIN MENU")
	text("ALL SIX BOSSES",64,130,19,LIME,LEFT,true)
	text("3 ROUNDS",287,130,11,GREY,RIGHT)
	var names:=PackedStringArray()
	for key in practice_modules: names.append(game.catalog.modules[key].title)
	text("No chips installed" if names.is_empty() else " + ".join(names),64,155,12,PAPER)
	for i in 6:
		var at:=Vector2(78+39*i,187)
		var col: Color=Sim.ACCENTS[i]
		if i<5: draw_line(at+Vector2(14,0),at+Vector2(25,0),DIM,1.5,true)
		ring(at,13,col,1.25)
		for j in i+3:
			var a:=j*TAU/(i+3)+(0. if rig.simple else now*.47)
			draw_line(at+Vector2.from_angle(a)*5.,at+Vector2.from_angle(a+.3)*10.,col,1.6,true)
		dot(at,2.1,PAPER)
	weapon_picker(64,236)
	button("rush",Rect2(64,300,223,38),"FULL RUSH",true,LIME)
	text("R   /   Retry current boss",64,360,11,PAPER)
	text("No personal bests in Boss Rush.",64,381,11,GREY)
	god_option(64,415)
	box(326,147,1,304,DIM)
	text("SINGLE BOSS",365,130,19,PAPER,LEFT,true)
	text("Click or press 1–6",505,130,11,GREY)
	button("rounds",Rect2(648,116,128,27),"ROUNDS  /  %d"%practice_rounds)
	for i in Sim.GENRES.size():
		var r:=Rect2(365,150+i*35,411,31)
		var col: Color=Sim.ACCENTS[i]
		buttons.append({"key":"boss%d"%(i+1),"rect":r})
		draw_rect(r,palette.night.lerp(col,.23 if r.has_point(pointer) else .08))
		if r.has_point(pointer): draw_rect(r,col,false,1.)
		box(r.position.x,r.position.y,3,31,col)
		var y:=r.get_center().y
		text("%02d"%(i+1),379,y,11,col)
		text(Sim.HEADLINERS[i],412,y,16,PAPER,LEFT,true)
		text(">",761,y,13,col,RIGHT)
	text("STARTING MODULES   %d / %d"%[practice_modules.size(),Sim.Pulse.LIMIT],365,382,12,BLUE)
	text("APPLY TO "+practice_weapon.to_upper(),776,382,10,GREY,RIGHT)
	var keys: Array=game.catalog.modules.keys()
	var hint:="Weapon and chips apply to Full Rush and Single Boss."
	for i in keys.size():
		var key: String=keys[i]
		var entry: Dictionary=game.catalog.modules[key]
		var r:=Rect2(365+(i%3)*139,403+(i/3)*35,133,30)
		var on:=key in practice_modules
		var enabled:=on or practice_modules.size()<Sim.Pulse.LIMIT
		var col:=Color(entry.color) if enabled else Color("53616b")
		if enabled: buttons.append({"key":"socket_"+key,"rect":r})
		draw_rect(r,col if on else palette.night.lerp(palette.beam,.09))
		draw_rect(r,col if on or r.has_point(pointer) else DIM,false,1.)
		module_icon(key,r.position+Vector2(17,15),9,INK if on else col)
		text(entry.title.to_upper(),r.position.x+34,r.position.y+15,11,INK if on else col)
		text(key_label(PRACTICE_KEYS[i]),r.end.x-10,r.position.y+15,11,INK if on else col,RIGHT)
		if enabled and r.has_point(pointer):
			hint=("Remove " if on else "Equip ")+entry.title+"   /   "+item_description(entry,practice_weapon)
	text(hint,570,490,11,PAPER,MID)

func soundcheck() -> void:
	var g:=game
	var col:=g.accent()
	var count:=g.mobs.size()-1
	for i in count:
		var m:=g.mobs[i+1]
		var angle:=i*TAU/count+(0. if rig.simple else g.seconds*TAU/16.)
		var radial:=Vector2.UP.rotated(angle)
		paint_enemy(m,OFFSET,Sim.CENTER+radial*112.)
	box(SCREEN.position.x,SCREEN.position.y,SCREEN.size.x,74-SCREEN.position.y,palette.night)
	box(SCREEN.position.x,451,SCREEN.size.x,SCREEN.end.y-451,palette.night)
	headline("SOUNDCHECK",39,38,23,LEFT)
	for i in 64:
		var u:=i/63.
		var phase:=0. if rig.simple else g.song_seconds
		var h:=2.+absf(sin(11.*u-phase*3.)+sin(29.*u+phase*6.))*(2.+g.arrangement*1.5)
		box(260+i*4,38-h,2,2*h,Color(col.lerp(palette.beam,u),.76))
	ring(Vector2(420,262),140,Color(col,.46),1.,fposmod(g.song_seconds,2.)*.5 if not rig.simple else 1.)
	text("120 BPM",192,39,11,GREY)
	button("home",Rect2(607,25,110,26),"MAIN MENU")
	text("NOW PLAYING",62,219,11,col)
	text("TRACK %02d"%g.level,61,255,34,PAPER,LEFT,true)
	text(g.headliner(),62,289,13,col)
	var texture: String=MIX_TEXTURES[g.level-1]
	if g.level==Sim.ORCHESTRA:
		button("finale",Rect2(62,315,163,28),"TAB   "+Sim.FINALES[g.finale_index].to_upper()+"   >",false,col)
		texture=["+ CHOIR","+ STRINGS","+ ACID","+ GROWL","+ GUITARS","+ RIFF"][g.finale_index]
	text("MIX  /  %d OF 4"%g.arrangement,625,219,11,col)
	for i in 5:
		var rect:=Rect2(625+28*i,237,24,34)
		buttons.append({"key":"mix%d"%i,"rect":rect})
		draw_rect(rect,Color(INK,.84))
		var h:=4.+i*5.
		box(rect.position.x+4,266-h,16,h,PAPER if rect.has_point(pointer) else (col if i<=g.arrangement else Color("4b5660")))
	text(["KICK","DRUMS","+ BASS",texture,"FULL MIX"][g.arrangement],625,289,11,PAPER)
	for i in Sim.GENRES.size():
		var x:=34+i*129
		var active:=g.level==i+1
		var r:=Rect2(x,468,125,38)
		buttons.append({"key":"track%d"%(i+1),"rect":r})
		draw_rect(r,col if active else palette.night.lerp(palette.beam,.21 if r.has_point(pointer) else .063))
		text("TRACK %02d"%(i+1),r.get_center().x,487,14,INK if active else Sim.ACCENTS[i],MID,true)

func headliner_intro() -> void:
	var g:=game
	var phase:=1.-float(g.reward_left)/Sim.REWARD_TICKS
	image("halo",portrait.position,120,Color(g.accent(),.43))
	ring(portrait.position,56,Color(g.accent(),.48),1.,1. if rig.simple else phase)
	heading("TRACK %02d  /  BOSS"%g.level,g.headliner(),201)
	box(276,304,288,1.5,DIM)
	box(276,304,288*phase,1.5,g.accent())

func completion_screen() -> void:
	var g:=game
	var tint:=g.accent()
	var elapsed:=1.-float(g.reward_left)/Sim.SET_CLEAR_TICKS
	var pulse:=0. if rig.simple else sin(PI*smoothstep(0.,.52,elapsed))
	if g.boss and not rig.simple: pulse=.5+.5*cos(TAU*g.song_seconds)
	var center:=Vector2(420,262)
	image("halo",center,300,Color(tint,.13+.07*pulse))
	for r in [181,185,194,198,202]:
		ring(center,r,Color(tint,.1),1.)
	ring(center,194,Color(tint,.55),2.,1. if rig.simple else smoothstep(0.,.94,elapsed))
	text("TRACK %02d / %02d"%[g.level,Sim.GENRES.size()],420,169,13,tint,MID)
	headline(g.completion_title(),420,229,64)
	if not g.boss:
		text("SET %02d   /   %s"%[g.wave+1,g.room_name()],420,284,13,GREY,MID)
		text("%d / %d XP"%[g.xp,g.xp_goal()],420,333,14,MINT,MID)
		xp_bar(300,352,240,7)
		if g.standard() and g.level==Sim.SYNTH:
			var tips:=["DASH THROUGH YOUR TRAIL TO RELOAD",
				"HOLD SHIFT TO FOCUS YOUR AIM",
				"EACH SHOT REPEATS UNTIL YOU RECLAIM IT",
				"DEFEAT THE CONDUCTOR TO UNLOCK A SECOND CHAMBER"]
			text(tips[g.wave],420,391,11,PAPER,MID)
		return
	text(g.headliner()+" DEFEATED",420,284,13,GREY,MID)
	if g.standard() and g.level<Sim.ORCHESTRA:
		text("NEXT   /   TRACK %02d   •   %d ROUNDS"%[g.level+1,g.level+1],420,311,12,LIME,MID)
	text("CLICK OR PRESS ANY KEY TO CONTINUE",420,395,11,PAPER,MID)
	box(300,349,240,2,DIM)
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

func guide() -> void:
	heading("SIXTRACK   /   120 BPM","CONTROLS",28)
	var rows:=[
		["WASD  /  ARROWS","Move and steer","P  /  ESC","Pause"],
		["SHIFT  (HOLD)","Brake and focus","ENTER","Start or resume"],
		["MOUSE  /  CLICK","Aim and fire","M","Sound"],
		["WEAPON DRAFT","After bosses 1, 3 and 5","PICK ONE","Add a chip or swap weapons"],
		["MELEE","Click to swing or thrust","MELEE RELOAD","Dash through the cut"],
		["SPACE  /  RMB","Dash","G","Fullscreen"],
		["F","Fire at nearest","1 – 6","Select loaded chamber"],
		["1 – 3","Choose a numbered card","F4","Frame limit"],
		["R  /  BOSS RUSH","Retry","F5","VSync"],
		["[  /  ]","Beat offset","F6","Effects"],
		["C","Cycle palette","0","Pass weapon choice"],
		["DASH THROUGH LOOP","Reclaim a round","F3","FPS counter"],
		["MIDDLE DRAG","Pan in Open Stage","RELEASE","Follow ship"],
		["SOUND FX","Collect a diamond","1 – 6","Choose the pitch to modify"]
	]
	for i in rows.size():
		var y:=102+i*17
		for j in 2:
			var x:=117+316*j
			box(x,y+10,284,1,DIM)
			text(rows[i][j*2],x+4,y,11,LIME)
			text(rows[i][j*2+1],x+280,y,11,PAPER,RIGHT)
	text("Shots repeat from where you fired them.",420,350,12,PAPER,MID)
	text("Dash through a trail to reclaim its round and stop the loop.",420,370,11,MINT,MID)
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
	heading(g.stage_label()+"   /   "+g.room_name(),"PAUSED",32)
	text("HEALTH    %d / %d"%[g.hp,g.max_hp],76,70,11,PAPER)
	text("LOADED    %d / %d"%[g.capacity-g.trails.size(),g.capacity],76,88,11,MINT)
	text("EQUIPPED WEAPON",763,67,10,GREY,RIGHT)
	text(g.weapon.to_upper(),763,87,19,weapon_color(g.weapon),RIGHT,true)
	var stats:="MANUAL ATTACKS  %d   /   RECLAIMED  %d"%[g.attempts,g.reclaims]
	if g.mode.loop_beats:
		stats+="     •     LOOP KILLS   %d / %d     •     "%[g.loops,g.kills]+loop_stats()
	text(stats,420,110,10,GREY,MID)
	if g.mode.odd_time:
		text("7/8   2 + 2 + 3       /       5/8   2 + 3",420,189,14,GOLD,MID)
		text("Destroy the gold hourglass to bring back 7/8 at the next bar.",420,218,12,PAPER,MID)
	module_slots(136)
	if not g.sound_modules.is_empty():
		for slot in g.capacity:
			var stack: Dictionary=g.sound_modules.get(slot,{})
			var x:=80+116*slot
			text(PITCHES[slot],x,165,10,PAPER)
			if slot>0: box(x-5,159,1,12,DIM)
			if stack.is_empty(): text("DRY",x+20,165,10,GREY)
			for key in Sim.SOUND_MODULES:
				if not stack.has(key): continue
				var count: int=stack[key]
				var label:=str(count) if count<1000 else "%dk"%(count/1000)
				sound_icon(Vector2(x+21,165),key,.72)
				text(label,x+28,165,9 if label.length()>2 else 10,Sim.SOUND_MODULES[key])
				x+=31
	if g.build.is_empty() and not g.mode.odd_time:
		text(weapon_summary(g.weapon),420,199,14,weapon_color(g.weapon),MID)
		text("Shots repeat from where you fired them.",420,222,11,MINT,MID)
		text("Dash through a trail to reload.",420,242,11,PAPER,MID)
	var items:=g.equipped_items()
	var rows:=ceili(items.size()*.5)
	for i in items.size():
		var key:=items[i]
		var m: Dictionary=g.catalog.mods[key]
		var rank:=g.tier(key)
		var x:=118+324*(i/rows)
		var y:=221+16*(i%rows)-(rows-1)*8
		if m.relic: ring(Vector2(x,y),9,GOLD,1.)
		mod_icon(key,Vector2(x,y),7.,upgrade_ink(key))
		var label: String=m.title.to_upper() if m.relic else m.title.to_upper()+"  T%d"%rank
		text(label,x+16,y,10,upgrade_ink(key))
		text(item_description(m,g.weapon,rank,true),x+105,y,10,GREY)
	button("fps",Rect2(110,273,142,29),"F3  COUNTER "+("ON" if show_fps else "OFF"))
	button("limit",Rect2(259,273,150,29),"F4  LIMIT "+("OFF" if not cap else "%d FPS"%cap))
	button("vsync",Rect2(416,273,141,29),"F5  VSYNC "+("ON" if vsync else "OFF"),false,LIME if vsync else PAPER)
	button("effects",Rect2(564,273,166,29),"F6  EFFECTS "+("REDUCED" if rig.simple else "FULL"))
	dash_option(110,313)
	god_option(311,313)
	button("earlier",Rect2(512,313,30,29),"-")
	text("BEAT OFFSET  %+d ms"%g.offset_ms,621,328,11,PAPER,MID)
	button("later",Rect2(700,313,30,29),"+")
	if g.mode.loop_beats:
		text("PLAYTEST  /  %d BEATS     •     R  /  RESTART RUN     •     PERSONAL BEST OFF"%g.mode.loop_beats,420,359,10,GOLD,MID)
	elif g.test_run:
		text("TEST RUN  /  Personal best disabled for this run",420,359,10,GOLD,MID)
	else:
		text("HOLD SHIFT TO BRAKE AND FOCUS YOUR AIM",420,359,10,MINT,MID)
	button("colour",Rect2(110,386,194,33),"[C]   "+palette.name,false,palette.beam)
	var output:="HDR" if DisplayServer.window_is_hdr_output_enabled() else "SDR"
	button("hdr",Rect2(536,386,194,33),"HDR "+("AUTO" if hdr_auto else "OFF")+"   /   "+output,false,palette.ship if output=="HDR" else PAPER)
	if g.world_size!=Sim.SIZE:
		text("OPEN STAGE   /   Drag with middle mouse to pan. Release to follow.     •     SEED  %d"%g.run_seed,420,514,10,palette.beam,MID)
	else:
		text("F9  /  Skip set or boss during play. Disables personal best.     •     SEED  %d"%g.run_seed,420,514,10,GREY,MID)
	button("pause",Rect2(323,384,194,40),"RESUME",true,LIME)
	volume_controls(472)
	if g.mode.rush:
		button("retry",Rect2(217,432,194,32),"R  /  RETRY BOSS")
		button("rush_menu",Rect2(429,432,194,32),"BOSS SELECT")
	elif g.mode.loop_beats:
		loop_retry_buttons(432)
	elif g.mode.odd_time:
		button("playtests",Rect2(217,432,194,32),"PLAYTESTS")
		button("home",Rect2(429,432,194,32),"MAIN MENU")
	else: button("home",Rect2(323,432,194,32),"MAIN MENU")

func volume_controls(y: int) -> void:
	for i in MIXERS.size():
		var key: String=MIXERS.keys()[i]
		var x:=110+213*i
		var level: int=volumes[key]
		button("volume_%s_down"%key,Rect2(x,y,28,26),"-")
		button("volume_%s_up"%key,Rect2(x+166,y,28,26),"+")
		var tint:=GREY if muted or level==0 else PAPER
		text("%s  %d%%"%[key.to_upper(),level],x+97,y+9,10,tint,MID)
		box(x+37,y+19,120,3,DIM)
		box(x+37,y+19,1.2*level,3,GREY if muted else MINT)

func loop_stats() -> String:
	var seconds:=game.combat_ticks/Sim.HZ
	var empty:=roundi(100.*game.empty_rack_ticks/maxi(1,game.combat_ticks))
	return "TIME EMPTY   %d%%     •     COMBAT   %d:%02d"%[empty,seconds/60,seconds%60]

func loop_retry_buttons(y: int) -> void:
	button("loop2",Rect2(110,y,194,32),"[2]  RESTART  /  2 BEATS",false,palette.beam)
	button("loop4",Rect2(323,y,194,32),"[4]  RESTART  /  4 BEATS",false,palette.ship)
	button("playtests",Rect2(536,y,194,32),"PLAYTESTS")

func results() -> void:
	var g:=game
	var won:=g.state=="win"
	var title:="ALL TRACKS CLEARED" if won and not g.mode.practice else g.stage_label()+"   /   "+g.room_name()
	if g.mode.odd_time: title="ODD TIME   /   %d OF %d XP"%[g.xp,g.xp_goal()]
	heading(title,("SET CLEARED" if g.mode.odd_time else "CORE DESTROYED") if won else "SIGNAL LOST",92)
	var label:="TEST RUN" if g.test_run else "RUN SCORE"
	if g.mode.loop_beats: label="PLAYTEST  /  %d BEATS"%g.mode.loop_beats
	text(label+"    /    %06d"%g.score,420,188,14,PAPER,MID)
	text("SEED  %d"%g.run_seed,420,207,10,GREY,MID)
	var stats:=[str(g.kills),str(g.loops),str(g.reclaims),str(g.attempts)]
	for i in 4:
		var x:=116+154*i
		sleeve(Rect2(x,220,144,79),palette.ship if won else palette.enemy,false)
		text(["KILLS","LOOP KILLS","RECLAIMED","MANUAL ATTACKS"][i],x+72,242,11,palette.ship if won else palette.enemy,MID)
		text(stats[i],x+72,272,24,PAPER,MID,true)
	if g.mode.loop_beats:
		text(loop_stats(),420,322,11,GREY,MID)
		loop_retry_buttons(346)
		button("home",Rect2(323,392,194,32),"MAIN MENU")
		return
	button("again",Rect2(323,336,194,40),"RETRY BOSS" if g.mode.rush and (not won or g.mode.practice) else "PLAY AGAIN",true,LIME)
	if g.mode.rush: button("rush_menu",Rect2(323,384,194,32),"BOSS SELECT")
	if g.mode.odd_time: button("playtests",Rect2(323,384,194,32),"PLAYTESTS")
	button("home",Rect2(323,424 if g.mode.rush or g.mode.odd_time else 384,194,32),"MAIN MENU")
