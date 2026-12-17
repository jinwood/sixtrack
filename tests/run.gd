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
	for room in 4:
		check(g.wave==room and g.state=="play","correct set after reward")
		var rounds:=g.capacity
		g.invulnerable=60.
		var arrivals:=g.mobs.size()
		var last:=g.serial
		for tick in 30*Sim.HZ:
			g.mobs.clear()
			g.tick()
			if g.state=="play": check(g.capacity==rounds,"no mid-set unlock")
			if g.serial!=last:
				arrivals+=1
				last=g.serial
				for m in g.mobs:
					if room==0: check(m.kind=="bug" or (m.kind=="dart" and g.seconds>=23.),"opening enemy pool")
					if room==1 and m.kind=="gun": check(g.seconds>=16.,"delayed guns")
			for ev in g.events:
				check(ev.get("audio")!="chamber","no chamber chime")
				check(ev.get("kind")!="text","no combat text")
			g.events.clear()
		check(arrivals<=[18,27,34,47][room],"arrival budget")
		print("Set ",room+1," arrivals: ",arrivals)
		if room%2==0:
			check(g.state=="reward" and g.capacity==rounds+1 and g.offers.is_empty(),"only ammo")
			advance(g,Sim.REWARD_TICKS)
		else:
			check(g.state=="draft" and not g.relic and g.capacity==rounds,"only upgrade")
			check(g.pick_delay==Sim.PICK_DELAY,"draft input guard")
			advance(g,Sim.PICK_DELAY)
			g.choose(0)
	check(g.boss!=null and g.capacity==3 and g.build.size()==2,"first boss loadout")
	g.start("standard",49)
	g.invulnerable=60.
	advance(g,9*Sim.HZ)
	check(g.mobs.size()<=3,"first ten seconds capped")
	g.start("classic",49)
	g.invulnerable=60.
	advance(g,30*Sim.HZ)
	check(g.capacity==6 and g.timed() and g.state=="draft","quick start skips redundant award")
	check(g.pick_delay==Sim.PICK_DELAY,"quick start draft guard")

func music() -> void:
	var g:=clean()
	var state_before:=g.rng.state
	for pair in [[0,0],[1,1],[2,2],[4,3],[6,4],[0,3],[0,2],[0,1],[0,0]]:
		var count: int=pair[0]
		var expected: int=pair[1]
		g.mobs.clear()
		for i in count: g.spawn(Vector2(600,200),"bug")
		g.step+=1
		g.music_step()
		check(g.arrangement==expected,"music follows crowd on quarter note %d"%g.step)
		check(g.events.back().audio==("kick" if expected<=1 else "beat%d_%d_%d"%[expected-2,(g.step>>5)%4,g.step%16]),"drum pattern")
		g.mobs.clear()
		for i in 3:
			g.step+=1
			g.music_step()
			check(g.arrangement==expected,"no mid-beat switches")
	check(g.rng.state==state_before,"music leaves run RNG alone")
	var lengths: Array[int]=[]
	for count in [0,1,2,4,6]:
		g.mobs.clear()
		for i in count: g.spawn(Vector2(600,200),"bug")
		g.events.clear()
		for i in 16:
			g.step=i
			g.music_step()
		lengths.append(g.events.size())
	check(lengths==[4,6,10,11,14],"distinct patterns with more notes as the room fills")
	g.wave=g.set_count()
	g.start_room()
	g.tick()
	check(g.arrangement>=3,"boss maintains musical pressure")

func cursor_dash() -> void:
	var g:=clean()
	g.dash()
	advance(g,30)
	check(g.pos.distance_to(Vector2(273,200))<.01,"normal range remains the default")
	g=clean()
	g.dash_to_cursor=true
	g.build.append("cut")
	var tank:=g.spawn(Vector2(388,200),"tank")
	g.trails.append(Sim.Trail.new(Vector2(512,50),Vector2.DOWN,0,12))
	g.dash(Vector2(758,200))
	g.aim=Vector2(200,140)
	advance(g,28)
	check(g.pos.distance_to(Vector2(758,200))<.01,"dash reaches cursor captured at press")
	check(tank.hp==1 and g.reclaims==1,"long dash hits once and reclaims crossed trail")
	advance(g,40)
	g.dash(Vector2(-100,900))
	advance(g,28)
	check(g.pos.distance_to(Vector2(17,408))<.01,"cursor dash stays in bounds")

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
	g.invulnerable=40
	advance(g,14*Sim.HZ-g.frame)
	check(g.timed() and g.capacity==1,"beat scoring independent of music density")
	g.hp=3
	advance(g,16*Sim.HZ)
	check(g.state=="reward" and g.capacity==2 and g.hp==4,"first clear awards ammo")
	advance(g,Sim.REWARD_TICKS-1)
	g.choose(0)
	check(g.state=="reward" and g.build.is_empty(),"no draft on first clear")
	advance(g,1)
	check(g.state=="play" and g.wave==1 and g.available()==2,"automatic start with scatter")
	g.invulnerable=40
	advance(g,30*Sim.HZ)
	check(g.state=="draft" and g.offers[0]=="auto" and g.capacity==2,"guaranteed auto in first draft")
	advance(g,Sim.PICK_DELAY-1)
	g.choose(0)
	check(g.build.is_empty(),"ignore early selection")
	advance(g,1)
	g.choose(0)
	check(g.wave==2 and g.capacity==2 and g.state=="play","upgrade goes straight to set three")
	g.invulnerable=40
	advance(g,30*Sim.HZ)
	check(g.state=="reward" and g.capacity==3 and g.available()==3,"third chamber and slug")
	advance(g,Sim.REWARD_TICKS)
	check(g.wave==3 and g.build.size()==1,"no second upgrade yet")
	g.invulnerable=40
	advance(g,30*Sim.HZ+Sim.PICK_DELAY)
	check(g.state=="draft" and not g.relic and g.next_name()=="THE CONDUCTOR","second upgrade before boss")
	g.choose(0)
	check(g.boss!=null and g.boss.hp==56 and g.capacity==3 and g.build.size()==2,"three rounds at the boss")
	g.invulnerable=40
	g.aim=g.pos+Vector2.DOWN
	g.held=true
	advance(g,2*Sim.HZ)
	g.held=false
	check(g.trails.size()==3,"full auto stops at three looping shots")
	g.dash()
	advance(g,30*Sim.HZ)
	check(g.capacity==3 and g.trails.is_empty() and g.state=="play","reclaim without gaining chambers during the boss")
	g.boss.hp=1
	g.aim=g.boss.pos
	g.fire()
	advance(g,130)
	check(g.state=="draft" and g.relic and g.offers.size()==3,"boss defeat awards a relic")
	for key in g.offers: check(g.catalog.mods[key].relic,"only relics after boss")
	g.choose(1)
	check(g.build.size()==2 and g.state=="draft","relic input guard")
	advance(g,Sim.PICK_DELAY)
	var picked:=g.offers[1]
	var points:=g.score
	g.choose(1)
	check(g.level==2 and g.wave==0 and g.capacity==3 and g.score==points,"next level carries ammo and score")
	check(g.state=="play" and g.timed() and g.boss==null and picked in g.build,"relic active in level two")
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

func full_run(mode: String) -> void:
	var g:=Sim.new()
	g.start(mode,198)
	var sequence: Array[String]=[]
	for level in [1,2,3]:
		check(g.level==level and g.wave==0,"level begins at first set")
		for i in g.set_count():
			g.frame=30*Sim.HZ-1
			g.tick()
			if g.state=="reward":
				sequence.append("ammo")
				advance(g,Sim.REWARD_TICKS)
			else:
				check(not g.relic and g.offers.size()>=2,"available basic choices")
				for key in g.offers: check(not g.catalog.mods[key].relic and not key in g.build,"unique basic")
				sequence.append("upgrade")
				advance(g,Sim.PICK_DELAY)
				g.choose(0)
		check(g.boss!=null and g.capacity==(6 if g.classic else [3,5,6][level-1]),"boss rounds")
		sequence.append("boss")
		g.hit(g.boss,100,true)
		advance(g,2*Sim.HZ)
		if level<3:
			check(g.relic and g.offers.size()==3,"post-boss draft")
			sequence.append("relic")
			g.choose(0)
	var expected:=["ammo","upgrade","ammo","upgrade","boss","relic","ammo","upgrade","ammo","upgrade","boss","relic","ammo","upgrade","boss"]
	if g.classic:
		while "ammo" in expected: expected.erase("ammo")
	check(sequence==expected and g.state=="win","complete reward sequence "+mode)
	g.start(mode,199)
	check(g.level==1 and g.wave==0 and g.build.is_empty() and g.capacity==(6 if g.classic else 1),"fresh restart")

func bot_runs() -> void:
	var wins:=0
	for seed_id in 10:
		var g:=Sim.new()
		g.start("standard",seed_id)
		for tick in 70000:
			if g.state=="draft":
				g.choose(seed_id%g.offers.size())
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
	music()
	cursor_dash()
	mechanics()
	var expected:=schedule(60)
	for fps in [24,30,75,90,120,144,165,200,240,360,500,1000]:
		check(schedule(fps)==expected,"schedule %d"%fps)
	print("Frame-pacing comparison 24–1000 Hz: ",expected)
	full_run("standard")
	full_run("classic")
	bot_runs()
	print("FAILURES: ",failures)
	quit(int(failures>0))
