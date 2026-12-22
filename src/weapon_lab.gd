extends "res://src/layout.gd"
## Standalone scene or opened through Playtests. No player save or score.
signal closed
const Trial=preload("res://src/weapon_trial.gd")
const Shell=preload("res://phosphor/shell.gd")
const MONO=preload("res://art/mono.ttf")
const HEAD=preload("res://art/type.ttf")
const INK:=Color("0d081d")
const PANEL:=Color("19122f")
const LINE:=Color("403458")
const PAPER:=Color("f6f5ff")
const MUTED:=Color("b5aecb")
const CYAN:=Color("58efff")
const LIME:=Color("dcff43")
const LILAC:=Color("c5a2ff")
const TARGETS:={"bug":Color("ff4188"),"dart":Color("ff744c"),"tank":Color("ffad50"),"gun":Color("ffd861"),"boss":Color("ff618d")}
const PAGE_SIZE:=14
const STAGE_COUNT:=len(Trial.STAGES)
const CSV_HEADER:="loadout,focus,trigger,stage,track,rounds,targets,hp,clear_ticks,seconds,shots,reloads,repeat_kills,targets_left,reclaims,hits_taken,empty_ticks\n"

var trial:=Trial.new(1,[])
var catalog: Dictionary=trial.catalog.modules
var builds:=Trial.loadouts(catalog.keys())
var selected:=builds.find(["press","rattle","vinyl"])
var stage:=1
var focused:=false
var rapid:=false
const RULE_NAMES:=["STACKED  /  4 BEATS","CHAMBERS  /  4 BEATS","STACKED  /  2 BEATS"]
var rules:=Trial.Rules.LIVE
var speed:=1
var playing:=false
var elapsed:=0.
var results: Array[Array]=[]
var order: Array[int]=[]
var page:=0
var sockets:=-1
var cursor:=0
var pending: Trial
var zones: Dictionary={}
var pointer:=Vector2.ZERO
var copied:=0.
var info:=false

func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--weapon-csv="):
			hide()
			set_process(false)
			get_tree().quit(export_all(arg.trim_prefix("--weapon-csv=")))
			return
	if get_parent()==get_tree().root: fit_screen()
	reset_table()
	replay(false)

func label(id: int) -> String:
	var names:=PackedStringArray()
	for key in builds[id]: names.append(catalog[key].title)
	return "Plain Pulse" if names.is_empty() else (" / " if rules==Trial.Rules.CHAMBERS else " + ").join(names)

func csv_row(id: int, index: int, g: Trial) -> String:
	var cleared:=g.kills==g.total
	return "%s,%s,%s,%s,%d,%d,%d,%d,%s,%s,%d,%d,%d,%d,%d,%d,%d\n"%[
		label(id),str(g.focused),"rapid" if g.rapid else "eighths",Trial.STAGES[index],
		g.level,g.capacity,g.total,g.health_pool,str(g.frame) if cleared else "",
		"%.6f"%g.seconds if cleared else "",g.shots,g.reloads,g.loops,g.total-g.kills,
		g.reclaims,g.hits_taken,g.empty_ticks]

func export_all(path: String) -> int:
	var file:=FileAccess.open(path,FileAccess.WRITE)
	if not file:
		printerr("Cannot write weapon results to ",path)
		return 1
	file.store_string(CSV_HEADER)
	var incomplete:=0
	for fast in [false,true]:
		for focus in [false,true]:
			for id in builds.size():
				for index in STAGE_COUNT:
					var g:=Trial.new(index,builds[id],focus,fast,rules)
					if g.measure()<0: incomplete+=1
					file.store_string(csv_row(id,index,g))
	file.flush()
	var error:=file.get_error()
	file.close()
	print("Weapon Lab: ",builds.size()*STAGE_COUNT*4," trials, ",incomplete," timeouts. ",path)
	return int(error!=OK or incomplete>0)

func reset_table() -> void:
	cursor=0
	pending=null
	copied=0.
	results.clear()
	for id in builds.size(): results.append([])
	rank_rows()

func rank_rows() -> void:
	order.clear()
	for id in builds.size():
		if sockets<0 or builds[id].size()==sockets: order.append(id)
	if cursor==builds.size()*STAGE_COUNT: order.sort_custom(faster)
	page=0

func faster(a: int,b: int) -> bool:
	var x: int=results[a][stage].ticks
	var y: int=results[b][stage].ticks
	if x==y: return a<b
	return x>=0 and (y<0 or x<y)

func calculate() -> void:
	# Bound the work per rendered frame, including when a weapon times out.
	var stop:=Time.get_ticks_usec()+4500
	while cursor<builds.size()*STAGE_COUNT and Time.get_ticks_usec()<stop:
		var id:=cursor/STAGE_COUNT
		var index:=cursor%STAGE_COUNT
		if pending==null: pending=Trial.new(index,builds[id],focused,rapid,rules)
		for i in 32:
			pending.advance()
			if pending.done(): break
		if pending.done():
			var ticks:=pending.frame if pending.kills==pending.total else -1
			results[id].append({"ticks":ticks,"csv":csv_row(id,index,pending),
				"lethal":pending.hits_taken>=pending.max_hp})
			pending=null
			cursor+=1
			if cursor==builds.size()*STAGE_COUNT: rank_rows()

func replay(run:=true) -> void:
	trial=Trial.new(stage,builds[selected],focused,rapid,rules)
	playing=run
	elapsed=0.

func _process(delta: float) -> void:
	if cursor<builds.size()*STAGE_COUNT: calculate()
	copied=maxf(0.,copied-delta)
	if playing and not info:
		elapsed+=delta*speed
		while elapsed>=Trial.DT and not trial.done():
			trial.advance()
			elapsed-=Trial.DT
		if trial.done(): playing=false
	queue_redraw()

func change_module(key: String) -> void:
	var next:=builds[selected].duplicate()
	if key in next: next.erase(key)
	elif next.size()<Trial.Pulse.LIMIT: next.append(key)
	else: return
	var canonical:=catalog.keys().filter(func(k): return k in next)
	selected=builds.find(canonical)
	sockets=-1
	rank_rows()
	page=order.find(selected)/PAGE_SIZE
	replay(false)

func action(key: String) -> void:
	if info:
		if key in ["info","exit"]: info=false
		return
	match key:
		"info": info=true
		"exit":
			if closed.get_connections().is_empty(): get_tree().quit()
			else: closed.emit()
		"play":
			if trial.done(): replay()
			else: playing=not playing
		"restart": replay()
		"speed": speed=1 if speed==4 else speed*2
		"focus","rapid","rules":
			if key=="focus": focused=not focused
			elif key=="rapid": rapid=not rapid
			else: rules=(rules+1)%RULE_NAMES.size() as Trial.Rules
			reset_table()
			replay(false)
		"copy":
			if cursor!=builds.size()*STAGE_COUNT: return
			var csv:=CSV_HEADER
			for row in results:
				for cell in row: csv+=cell.csv
			DisplayServer.clipboard_set(csv)
			copied=2.
		"prev","next":
			page=clampi(page+(-1 if key=="prev" else 1),0,(order.size()-1)/PAGE_SIZE)
		"plain":
			selected=0
			sockets=-1
			rank_rows()
			page=order.find(selected)/PAGE_SIZE
			replay(false)
		_:
			if key.begins_with("stage"):
				stage=int(key.substr(5,1))
				rank_rows()
				replay(false)
			elif key.begins_with("filter"):
				sockets=int(key.trim_prefix("filter"))
				rank_rows()
			elif key.begins_with("row"):
				selected=int(key.trim_prefix("row"))
				replay()
			elif key.begins_with("chip"):
				change_module(key.trim_prefix("chip"))
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		# The number row follows its position on every keyboard layout.
		var key: Key=event.physical_keycode if event.physical_keycode>=KEY_1 and event.physical_keycode<=KEY_4 else event.keycode
		match key:
			KEY_ESCAPE: action("exit")
			KEY_SPACE,KEY_ENTER: action("play")
			KEY_R: action("restart")
			KEY_1,KEY_2,KEY_3,KEY_4: action("stage%d"%(key-KEY_1))
			KEY_LEFT: action("prev")
			KEY_RIGHT: action("next")
			_: return
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouse or event is InputEventScreenTouch:
		pointer=get_global_transform_with_canvas().affine_inverse()*event.position
		if event is InputEventMouseMotion or not event.pressed: return
		if event is InputEventMouseButton:
			if event.button_index==MOUSE_BUTTON_WHEEL_UP: action("prev")
			if event.button_index==MOUSE_BUTTON_WHEEL_DOWN: action("next")
			if event.button_index!=MOUSE_BUTTON_LEFT or event.double_click: return
		for key in zones:
			if zones[key].has_point(pointer):
				get_viewport().set_input_as_handled()
				action(key)
				return

func text(s: String,x: float,y: float,size:=11,col:=PAPER,align:=HORIZONTAL_ALIGNMENT_LEFT,heading:=false) -> void:
	var font: Font=HEAD if heading else MONO
	var width:=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size*2).x*.5
	if align==HORIZONTAL_ALIGNMENT_CENTER: x-=width*.5
	if align==HORIZONTAL_ALIGNMENT_RIGHT: x-=width
	draw_set_transform(Vector2.ZERO,0,Vector2(.5,.5))
	draw_string(font,Vector2(x*2,y*2+(font.get_ascent(size*2)-font.get_descent(size*2))*.5),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size*2,col)
	draw_set_transform(Vector2.ZERO)

func button(key: String,rect: Rect2,s: String,on:=false,col:=CYAN,enabled:=true) -> void:
	if enabled: zones[key]=rect
	var hover:=enabled and rect.has_point(pointer)
	draw_rect(rect,col if on else (PANEL.lerp(col,.16) if hover else PANEL))
	draw_rect(rect,col if hover or on else LINE,false,1.)
	var c:=rect.get_center()
	text(s,c.x,c.y,10,INK if on else (col if enabled else Color("827895")),HORIZONTAL_ALIGNMENT_CENTER)

func _draw() -> void:
	zones.clear()
	draw_rect(SCREEN,INK)
	for i in 5:
		var h: int=[8,17,26,12,19][i]
		draw_rect(Rect2(23+i*5,31-h*.5,3,h),CYAN)
	text("WEAPON LAB",59,30,28,PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	button("info",Rect2(244,17,116,27),"HOW IT WORKS",false,LILAC)
	button("rapid",Rect2(382,17,112,27),"RAPID FIRE" if rapid else "EIGHTH NOTES",rapid)
	button("focus",Rect2(502,17,98,27),"FOCUS  ON" if focused else "FOCUS  OFF",focused)
	button("copy",Rect2(608,17,94,27),"COPIED" if copied>0. else "COPY CSV",false,LIME,cursor==builds.size()*STAGE_COUNT)
	button("exit",Rect2(710,17,107,27),"PLAYTESTS" if not closed.get_connections().is_empty() else "EXIT",false,PAPER)
	draw_line(Vector2(22,57),Vector2(818,57),LINE)
	draw_line(Vector2(373,72),Vector2(373,503),LINE)
	draw_trial()
	draw_table()
	if info: draw_info()

func draw_info() -> void:
	zones.clear()
	draw_rect(SCREEN,Color(INK,.85))
	draw_rect(Rect2(118,64,604,397),PANEL)
	draw_rect(Rect2(118,64,604,397),LINE,false,1.)
	text("RANGE RULES",146,99,23,PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	button("info",Rect2(607,86,87,26),"CLOSE",false,CYAN)
	text("STATIONARY WAVES",146,139,12,LIME)
	text("Early, Mid and Late use enemy health from tracks 1, 3 and 6.",146,161)
	text("The ship aims at the nearest target. All are within Buckshot range.",146,179)
	text("The rack refills one loop after the last shot.",146,197)
	text("BOSS   /   THE CONDUCTOR",146,232,12,LIME)
	text("The pilot chases the boss and dashes to reclaim rounds when empty.",146,254)
	text("No reinforcements. After %d damage per bar, Pulse deals %d%% damage."%[
		Trial.Encounter.GUARD_THRESHOLD,100*Trial.Encounter.GUARDED_SCALE],146,272)
	text("The pilot keeps fighting. An asterisk marks runs that cost %d+ HP."%trial.max_hp,146,290)
	text("COMPARISON",146,325,12,LIME)
	text("Eighth notes fire every 0.25 s. Rapid fire uses the trigger delay.",146,347)
	text("Stacked applies every chip to every shot. Chambers splits them by pitch.",146,365)
	text("Select a column to rank by time. Negative percentages beat plain Pulse.",146,383)
	text("Copy CSV includes all 42 builds for this focus and trigger setting.",146,401)
	text("Space   Play / pause      R   Replay      1–4   Trial     Esc   Back",146,434,11,LILAC)

func draw_trial() -> void:
	var g:=trial
	text(label(selected).to_upper(),23,79,17,PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	for i in STAGE_COUNT:
		button("stage%d"%i,Rect2(23+i*85,96,82,24),Trial.STAGES[i].to_upper(),stage==i)
	var rect:=Rect2(23,127,337,229)
	draw_rect(rect,PANEL)
	for i in 17:
		draw_line(Vector2(31+20*i,127),Vector2(31+20*i,356),Color(LINE,.29))
	for i in 11:
		draw_line(Vector2(23,141+20*i),Vector2(360,141+20*i),Color(LINE,.29))
	var ratio:=320./Trial.SIZE.x if g.boss else .65
	var origin:=rect.get_center()-Trial.CENTER*ratio
	var c:=origin+g.pos*ratio
	if g.boss:
		if g.warning>=0.:
			draw_rect(Rect2(origin.x,origin.y+(g.warning-27.)*ratio,Trial.SIZE.x*ratio,54.*ratio),Color(TARGETS.boss,.24))
		for b in g.bullets: draw_circle(origin+b.pos*ratio,2.,TARGETS.boss)
	else:
		for r in Trial.RADII: draw_arc(c,r*ratio,0,TAU,96,Color(LILAC,.23),.8,true)
	for l in g.trails:
		var col:=l.pattern.tint
		var power:=clampf(l.flash/.18,0.,1.)
		if l.orbit:
			var o:=l.orbit
			draw_arc(origin+o.center*ratio,o.radius*ratio,0,TAU,48,Color(col,.55),1.,true)
			for point in o.points:
				draw_circle(origin+point*ratio,maxf(1.8,l.radius*ratio*.52),col,true,-1,true)
		else:
			var start:=origin+l.origin*ratio
			for hit in l.impacts:
				var end:=origin+hit*ratio if g.boss else c+(hit-g.pos).limit_length(164.)*ratio
				draw_line(start,end,Color(col,.12+power*.24),4.+power*3.,true)
				draw_line(start,end,Color(col,.42+power*.58),1.+power,true)
	for m in g.mobs:
		if m.hp<=0: continue
		var p:=origin+m.pos*ratio
		var color: Color=PAPER if m.flash>0 else TARGETS[m.kind]
		var t:=Transform2D(Shell.heading(m,m.pos,g.pos,g.seconds),p).scaled_local(Vector2.ONE*ratio)
		for poly in Shell.faces(m,0.,true,g.level):
			var points:=t*poly
			draw_colored_polygon(points,INK.lerp(color,.45))
			points.append(points[0])
			draw_polyline(points,color,1.25,true)
		draw_circle(p,1.5,PAPER)
		if m.hp>1 or m==g.boss:
			var maximum: int=g.health_pool if m==g.boss else g.enemy_health(m.kind)
			draw_arc(p,(m.radius+4)*ratio,-PI*.5,-PI*.5+TAU*m.hp/maximum,48,LILAC if g.core_guarded() else color,1.3,true)
	var axis:=g.pos.direction_to(g.aim)
	var side:=axis.orthogonal()
	draw_colored_polygon(PackedVector2Array([c+axis*10,c-axis*7+side*6,c-axis*4,c-axis*7-side*6]),CYAN)
	if g.boss:
		text("%s   %d%%"%[g.headliner(),ceili(maxf(0.,g.boss.hp)*100/g.health_pool)],32,142,11,PAPER)
		if g.core_guarded() and not g.done(): text("GUARDED",197,142,10,LILAC)
		text("%d HITS TAKEN"%g.hits_taken,32,341,10,TARGETS.boss if g.hits_taken>=g.max_hp else MUTED)
		text("%d RECLAIMED"%g.reclaims,194,341,10,MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		text("%02d / %02d"%[g.kills,g.total],32,142,11,PAPER)
		text("KILLS",32,156,9,MUTED)
		text("%d HP"%g.health_pool,32,341,10,MUTED)
	text("%.2f s"%g.seconds,351,142,12,LIME,HORIZONTAL_ALIGNMENT_RIGHT)
	text("%d ROUNDS"%g.capacity,351,341,10,MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
	if g.done():
		draw_rect(Rect2(91,221,201,40),Color(INK,.96))
		text("CLEAR   %.3f s"%g.seconds if g.kills==g.total else "TIMEOUT",191,241,18,LIME,HORIZONTAL_ALIGNMENT_CENTER,true)
	elif g.reload_at>=0:
		text("RELOADING",191,342,9,LIME,HORIZONTAL_ALIGNMENT_CENTER)
	var best: String="..."
	if results[selected].size()>stage and results[0].size()>stage:
		var ticks: int=results[selected][stage].ticks
		var base: int=results[0][stage].ticks
		best="TIMEOUT" if ticks<0 else "%.3f s"%(float(ticks)/Trial.HZ)
		if ticks>=0 and base>0:
			best+="   %+.1f%% vs Pulse"%[100.*(ticks-base)/base]
	text(best,23,373,11,LIME)
	text("%d SHOTS"%g.shots,360,373,10,MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
	button("play",Rect2(23,390,152,28),"PAUSE" if playing else ("RESUME" if g.frame and not g.done() else "PLAY TRIAL"),true,LIME)
	button("restart",Rect2(182,390,108,28),"RESTART",false,PAPER)
	button("speed",Rect2(297,390,63,28),"%dx"%speed)
	text("MODULES  %d / 3"%builds[selected].size(),23,437,10,MUTED)
	button("rules",Rect2(124,427,130,20),RULE_NAMES[rules],rules!=Trial.Rules.LIVE,LILAC)
	button("plain",Rect2(260,427,100,20),"PLAIN PULSE",false,LILAC)
	var keys:=catalog.keys()
	for i in keys.size():
		var key: String=keys[i]
		var on:=key in builds[selected]
		button("chip"+key,Rect2(23+i%3*114,453+i/3*28,109,23),catalog[key].title.to_upper(),on,Color(catalog[key].color),on or builds[selected].size()<Trial.Pulse.LIMIT)

func draw_table() -> void:
	var complete:=cursor==builds.size()*STAGE_COUNT
	text("CLEAR TIMES",388,79,17,PAPER,HORIZONTAL_ALIGNMENT_LEFT,true)
	text("SECONDS" if complete else "%d / %d"%[cursor,builds.size()*STAGE_COUNT],530,79,10,MUTED)
	for i in 4:
		var filter: int=[-1,1,2,3][i]
		button("filter%d"%filter,Rect2(589+i*58,68,54,22),["ALL","1 MOD","2 MOD","3 MOD"][i],filter==sockets,LILAC)
	text("#",395,108,10,MUTED)
	text("LOADOUT",421,108,10,MUTED)
	for i in STAGE_COUNT:
		button("stage%d"%i+"sort",Rect2(596+i*56,97,53,22),Trial.STAGES[i].to_upper()+(" v" if stage==i else ""),stage==i)
	for i in PAGE_SIZE:
		var ix:=page*PAGE_SIZE+i
		if ix>=order.size(): break
		var id:=order[ix]
		var rect:=Rect2(388,123+i*24,430,23)
		zones["row%d"%id]=rect
		var y:=rect.get_center().y
		var on:=selected==id
		if on or rect.has_point(pointer) or i%2==0:
			draw_rect(rect,PANEL.lerp(CYAN,.19) if on else (LINE if rect.has_point(pointer) else PANEL))
		if on: draw_rect(Rect2(388,y-11,2,22),CYAN)
		var rank:=ix
		while complete and rank>0 and results[order[rank-1]][stage].ticks==results[id][stage].ticks:
			rank-=1
		text("%02d"%(rank+1) if complete else "--",395,y,10,MUTED)
		text(label(id),421,y,11,CYAN if on else PAPER)
		for j in STAGE_COUNT:
			var s:="..."
			var right:=640+j*56
			if results[id].size()>j:
				var ticks: int=results[id][j].ticks
				s="DNF" if ticks<0 else "%.3f"%(float(ticks)/Trial.HZ)
				if results[id][j].lethal: text("*",right+2,y,11,TARGETS.boss)
			text(s,right,y,11,LIME if stage==j else MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
	text("Click a row to replay",388,486,10,MUTED)
	text("* %d+ hits"%trial.max_hp,553,486,10,TARGETS.boss)
	var pages:=ceili(float(order.size())/PAGE_SIZE)
	button("prev",Rect2(642,473,40,26),"<",false,PAPER,page>0)
	text("%d / %d"%[page+1,pages],730,486,11,PAPER,HORIZONTAL_ALIGNMENT_CENTER)
	button("next",Rect2(778,473,40,26),">",false,PAPER,page+1<pages)
