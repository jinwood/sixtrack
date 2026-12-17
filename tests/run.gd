extends SceneTree
const Sim=preload("res://src/simulation.gd")
var failures:=0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL: ", message)

func advance(g: Sim,n: int) -> void:
	for j in n:
		g.tick()
		g.events.clear()

func clean() -> Sim:
	var g:=Sim.new()
	g.start("classic",21)
	g.trails.clear()
	g.mobs.clear()
	g.spawn_in=99
	g.pos=Vector2(100,200)
	g.aim=Vector2(700,200)
	return g

func pacing() -> void:
	var g:=Sim.new()
	g.start("standard",49)
	var times:=[[],[],[],[]]
	for room in 4:
		g.wave=room
		g.start_room()
		g.invulnerable=60.
		var arrivals:=g.mobs.size()
		var last:=g.serial
		var chimes:=0
		for tick in (30*Sim.HZ if room<3 else 1):
			if room<3: g.mobs.clear()
			g.tick()
			if g.serial!=last:
				arrivals+=1
				last=g.serial
				for bar in Sim.CHAMBER_BARS[room]:
					check(abs(g.frame-bar*Sim.BAR)>=Sim.QUARTER,"breathing room on unlock")
				for m in g.mobs:
					if room==0: check(m.kind=="bug" or (m.kind=="dart" and g.seconds>=23.),"opening enemy pool")
					if room==1 and m.kind=="gun": check(g.seconds>=16.,"delayed guns")
			for ev in g.events:
				if ev.get("audio")=="chamber": chimes+=1
				if ev.get("kind")=="chamber":
					times[room].append(0 if room==3 else g.frame)
					check(ev.data==g.capacity-1,"correct chamber lights")
				check(ev.get("kind")!="text","no combat text")
			g.events.clear()
		check(chimes==times[room].size(),"exactly one chime per new chamber")
		if room<3:
			check(g.state=="draft" and arrivals<=[20,32,45][room],"set ends on time within arrival budget")
			print("Set ",room+1," arrivals: ",arrivals)
	check(times==[[8*Sim.HZ,22*Sim.HZ],[10*Sim.HZ],[8*Sim.HZ],[0]],"chamber schedule")
	g.start("standard",49)
	g.invulnerable=60.
	advance(g,9*Sim.HZ)
	check(g.mobs.size()<=3,"first ten seconds capped")
	g.start("classic",49)
	g.invulnerable=60.
	advance(g,23*Sim.HZ)
	check(g.capacity==6 and g.timed(),"quick start stays at six rounds")

func mechanics() -> void:
	var g:=Sim.new()
	g.start("standard",29)
	check(g.state=="play" and g.mobs.size()==1 and g.capacity==1,"direct start with a live target")
	g.aim=g.mobs[0].pos
	g.fire()
	check(g.trails.size()==1 and g.kills==1,"live first shot")
	g.dash()
	advance(g,30)
	check(g.trails.is_empty() and g.capacity==1 and g.reclaims==1,"dash works immediately without rushing progression")
	g.invulnerable=30
	advance(g,8*Sim.HZ-g.frame)
	check(g.capacity==2 and not g.timed(),"second round before beat scoring")
	advance(g,6*Sim.HZ)
	check(g.timed(),"beat unlock")
	advance(g,8*Sim.HZ)
	check(g.capacity==3,"third round")
	g.draft()
	check(g.offers[0]=="auto","guaranteed auto")
	g.choose(0)
	check(g.available()==2 and g.capacity==3 and g.mobs.size()==3,"scatter before fourth chamber")
	g.invulnerable=20
	advance(g,10*Sim.HZ)
	check(g.capacity==4,"fourth chamber")
	g.draft()
	g.choose(0)
	check(g.relic and g.offers.size()==3 and g.catalog.mods[g.offers[0]].relic,"relic tier")
	g.choose(1)
	check(g.capacity==4 and g.available()==3 and g.mobs.size()==4,"slug before fifth chamber")
	g.invulnerable=20
	advance(g,8*Sim.HZ)
	check(g.capacity==5,"fifth chamber")
	g.draft()
	g.choose(0)
	check(g.boss!=null and g.boss.hp==56 and g.capacity==6,"boss")
	g.boss.hp=1
	g.aim=g.boss.pos
	g.fire()
	advance(g,130)
	check(g.state=="win","victory")
	g.start("standard",923)
	g.hp=1
	g.injure()
	g.tick()
	check(g.state=="lost","defeat")
	g=clean()
	advance(g,54)
	var tank:=g.spawn(Vector2(210,200),"tank")
	g.fire()
	check(g.perfects==1 and tank.hp==1 and g.trails[0].beat==4,"on-beat damage")
	advance(g,245)
	check(tank.hp==1,"no duplicate repeat on nearest kick")
	advance(g,1)
	check(g.loops==1,"repeat timing")
	g=clean()
	advance(g,30)
	g.held=true
	g.fire()
	advance(g,70)
	check(g.trails.size()==1,"semi-auto")
	g.build.append("auto")
	advance(g,90)
	check(g.trails.size()==6 and g.perfects==0 and g.attempts==1,"full auto")
	g=clean()
	g.select(1)
	advance(g,30)
	var wing:=g.spawn(Vector2(300,257),"bug")
	tank=g.spawn(Vector2(126,200),"tank")
	g.fire()
	check(wing.hp==0 and tank.hp==2,"scatter fan hits once")
	g=clean()
	g.wave=2
	g.select(2)
	advance(g,30)
	var far:=g.spawn(Vector2(550,200),"tank")
	tank=g.spawn(Vector2(202,200),"tank")
	g.fire()
	check(tank.hp==0 and far.hp==3,"slug hits nearest")
	for k in g.catalog.mods:
		var s:=clean()
		s.build.append(k)
		s.spawn_in=.25
		for j in 450:
			if j%50==0:
				s.aim=Vector2(610,j%350)
				s.fire()
			if j%95==0: s.dash()
			advance(s,1)
		check(s.trails.size()<=s.capacity and s.pos.is_finite(),"smoke "+k)

func schedule(fps: int) -> Array:
	# Same tick-indexed controls, varying number of snapshots between ticks.
	var g:=Sim.new()
	g.start("classic",72819)
	g.invulnerable=30
	var ticks:=0
	var partial:=0
	var smooth:=0
	for i in fps*12:
		partial+=Sim.HZ
		while partial>=fps:
			partial-=fps
			g.moving=Vector2.from_angle(ticks*.021)
			g.aim=Sim.CENTER+Vector2.from_angle(ticks*.05)*180
			if ticks%49==0: g.fire()
			if ticks%170==0: g.dash()
			if ticks%250==0: g.select(1-g.selected)
			g.tick()
			g.events.clear()
			ticks+=1
		var visual:=g.old.lerp(g.pos,float(partial)/fps)
		if visual!=g.pos and visual!=g.old: smooth+=1
	check(ticks==1440 and g.seconds==12.0,"fixed rate %d"%fps)
	if fps>120: check(smooth>0,"intermediate snapshots at %d"%fps)
	return [g.frame,g.pos,g.score,g.mobs.size(),g.trails.size(),g.loops,g.reclaims,g.perfects]

func bot_runs() -> void:
	var wins:=0
	for seed_id in 10:
		var g:=Sim.new()
		g.start("standard",seed_id)
		for tick in 19000:
			if g.state=="draft":
				g.choose(seed_id%3)
			if g.state=="win" or g.state=="lost": break
			if tick%18==0:
				var near:=INF
				for m in g.mobs:
					if g.pos.distance_to(m.pos)<near:
						near=g.pos.distance_to(m.pos)
						g.aim=m.pos
				if g.trails.size()==g.capacity or near<38:
					var best:=INF
					for l in g.trails:
						var q:=l.nearest(g.pos)
						var d:=q.distance_to(g.pos)
						if d>1 and d<best:
							best=d
							g.aim=q
					g.dash()
				elif near<INF: g.fire()
			g.moving=(Sim.CENTER+Vector2.from_angle(tick/120.0*1.4)*Vector2(180,128)-g.pos).normalized()
			advance(g,1)
		if g.state=="win": wins+=1
		check(g.state in ["win","lost"],"run terminates")
	print("Seeded runs: %d won out of 10"%wins)
	check(wins>0,"bot can win")

func _initialize() -> void:
	pacing()
	mechanics()
	var expected:=schedule(60)
	for fps in [24,30,75,90,120,144,165,200,240,360,500,1000]:
		check(schedule(fps)==expected,"schedule %d"%fps)
	print("Frame-pacing comparison 24–1000 Hz: ",expected)
	bot_runs()
	print("FAILURES: ",failures)
	quit(int(failures>0))
