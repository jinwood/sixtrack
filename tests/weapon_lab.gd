extends SceneTree
const Trial=preload("res://src/weapon_trial.gd")
const Lab=preload("res://src/weapon_lab.gd")
var failures:=0

func check(ok: bool,what: String) -> void:
	if ok: return
	failures+=1
	printerr("FAIL: ",what)

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var lab:=preload("res://weapon_lab.tscn").instantiate() as Lab
	root.add_child(lab)
	lab.set_process(false)
	var counts:=[0,0,0,0]
	for id in lab.builds.size():
		var build:=lab.builds[id]
		counts[build.size()]+=1
		check(lab.builds.find(build)==id,"unique build "+lab.label(id))
	check(counts==[1,6,15,20],"all module combinations")
	for stage in 3:
		var g:=Trial.new(stage,[])
		check(g.total==8*(stage+1) and g.capacity==[1,3,6][stage],"wave size and rack")
		var start:=g.mobs.duplicate()
		var positions:=PackedVector2Array()
		var short_range:=Trial.Pulse.new(["buckshot"]).reach
		for m in g.mobs:
			positions.append(m.pos)
			check(m.pos.distance_to(g.pos)<=short_range,"all targets in reach")
			check(m.hp==Trial.HEALTH[m.kind][g.level-1],"uses live track health")
		var clear:=g.measure()
		check(clear>0 and g.kills==start.size() and g.reclaims==0,"plain Pulse clears by kills")
		check(g.bullets.is_empty() and g.incoming.is_empty() and g.xp==0,"no return fire, waves or XP")
		for i in start.size(): check(start[i].pos==positions[i],"targets never moved")
		var again:=Trial.new(stage,[])
		check(again.measure()==clear and again.shots==g.shots,"repeatable clear")
	var chase:=Trial.new(Trial.CONDUCTOR,["buckshot"],true,true)
	var start_pos:=chase.pos
	var start_core:=chase.boss.pos
	check(chase.mode.practice and chase.capacity==6 and chase.health_pool==chase.boss_health(),"live six-round Conductor")
	var pulse:=Trial.new(Trial.CONDUCTOR,[],true,true)
	pulse.advance()
	chase.advance()
	check(pulse.shots==1 and chase.shots==0,"Pulse can open from spawn while Buckshot must close the gap")
	for tick in Trial.BAR-1: chase.advance()
	check(chase.boss.pos!=start_core and chase.pos!=start_pos and not chase.bullets.is_empty(),"moving pilot and live boss attacks")
	var duration:=chase.measure()
	check(duration>=6*Trial.BAR and duration<12*Trial.BAR,"focused rapid Buckshot sees at least three sweeps")
	check(chase.hits_taken>0 and chase.empty_ticks>0 and chase.reclaims>0 and chase.reloads==0,"live risk and dash reclaims")
	check(chase.shots==chase.reclaims+chase.trails.size() and chase.kills==1 and chase.incoming.is_empty(),"no free ammo or extra targets")
	var retry:=Trial.new(Trial.CONDUCTOR,["buckshot"],true,true)
	check(retry.measure()==duration and retry.hits_taken==chase.hits_taken,"reproducible boss time and hits")
	for fast in [false,true]:
		for focus in [false,true]:
			if lab.rapid!=fast: lab.action("rapid")
			if lab.focused!=focus: lab.action("focus")
			while lab.cursor<lab.builds.size()*Lab.STAGE_COUNT: lab.calculate()
			for row in lab.results:
				for cell in row: check(cell.ticks>0,"no timed out builds")
				check(row[Trial.CONDUCTOR].ticks>=4*Trial.BAR,"all builds reach a second sweep")
			for stage in Lab.STAGE_COUNT:
				lab.action("stage%d"%stage)
				for i in range(1,lab.order.size()):
					check(not lab.faster(lab.order[i],lab.order[i-1]),"sorted by selected trial")
				lab.action("row%d"%lab.order[0])
				lab.action("speed")
				for i in 600:
					lab._process(1./30.)
					if not lab.playing: break
				var result: Dictionary=lab.results[lab.selected][stage]
				check(lab.trial.done() and lab.trial.frame==result.ticks,"replay matches timing")
				check(lab.csv_row(lab.selected,stage,lab.trial)==result.csv,"CSV matches replay")
				check(result.lethal==(lab.trial.hits_taken>=lab.trial.max_hp),"flag unsurvivable clears")
	lab.action("filter2")
	check(lab.order.size()==15,"pairs filter")
	lab.action("next")
	check(lab.page==1,"last page")
	lab.action("plain")
	for key in ["vinyl","press","fork","rail"]: lab.action("chip"+key)
	check(lab.trial.modules==["fork","press","vinyl"],"manual selection respects limit and order")
	check(lab.trial.period()==16 and lab.trial.chamber_modules(1)==lab.trial.modules,"campaign stack is the lab default")
	lab.action("rules")
	check(lab.trial.period()==16 and lab.trial.chamber_modules(1)==["press"],"individual chambers remain available")
	lab.action("rules")
	check(lab.trial.period()==8 and lab.trial.chamber_modules(1)==lab.trial.modules,"previous two-beat gun remains playable")
	lab.action("rules")
	check(lab.trial.period()==16 and lab.trial.chamber_modules(2)==lab.trial.modules,"return to full four-beat stack")
	lab.action("play")
	lab._process(.2)
	lab.action("play")
	var frame:=lab.trial.frame
	lab._process(.5)
	check(frame>0 and lab.trial.frame==frame,"paused trial")
	lab.action("restart")
	check(lab.trial.frame==0 and lab.trial.kills==0,"restart clears timeline")
	lab.free()
	print("Weapon Lab failures: ",failures)
	quit(int(failures>0))
