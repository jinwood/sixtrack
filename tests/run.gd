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

func clear_with_orbs(g: Sim) -> void:
	var rounds:=g.capacity
	var cards:=g.build.size()
	for i in g.xp_goal()-g.xp:
		g.hit(g.spawn(g.pos,"bug"),1,false)
	advance(g,1)
	check(g.xp==g.xp_goal() and g.orbs.is_empty(),"full XP ends the set")
	check(g.state=="complete" and g.reward_left==Sim.SET_CLEAR_TICKS,"XP splash before every reward")
	advance(g,Sim.SET_CLEAR_TICKS-1)
	g.choose(0)
	check(g.state=="complete" and g.capacity==rounds and g.build.size()==cards and g.offers.is_empty(),"no early reward or selection")
	advance(g,1)

func pickups() -> void:
	var g:=clean()
	for gap in [0,Sim.STEP,Sim.QUARTER/2]:
		g.frame+=gap
		g.events.clear()
		g.orbs.append(Sim.XPOrb.new(g.pos,g.frame))
		g.collect_xp()
		check(g.events.has({"audio":"xp"})==(gap!=Sim.STEP),"group quick XP pickups into one tap")
	check(g.xp==3,"every grouped pickup counts")
	g=clean()
	var at:=Vector2(450,200)
	for i in g.xp_goal():
		var m:=g.spawn(at,"bug")
		g.hit(m,1,i%2==1)
		g.hit(m,1,true)
	g.tick()
	check(g.orbs.size()==g.xp_goal() and g.xp==0 and g.state=="play","kills drop once, no progress at range")
	g.state="paused"
	advance(g,Sim.ORB_LIFETIME)
	g.state="play"
	advance(g,Sim.ORB_LIFETIME-2)
	check(g.orbs.size()==g.xp_goal(),"expiry uses play time only")
	advance(g,1)
	check(g.orbs.is_empty() and g.xp==0,"missed orbs expire")
	g.hit(g.spawn(at,"bug"),1,true)
	g.hit(g.spawn(at+Vector2(60,0),"bug"),1,false)
	g.dash_to_cursor=true
	g.dash(Vector2(777,200))
	advance(g,28)
	check(g.xp==2 and g.orbs.is_empty(),"cursor dash collects along the path")
	g.hit(g.spawn(Vector2(677,200),"bug"),1,false)
	g.moving=Vector2.LEFT
	advance(g,50)
	check(g.xp==3,"walk through an orb")
	g.moving=Vector2.ZERO
	g.hit(g.spawn(g.pos,"bug"),1,false)
	g.hit(g.spawn(g.pos,"bug"),1,false)
	g.tick()
	check(g.xp==g.xp_goal() and g.state=="complete","overlapping pickups cannot overfill")
	advance(g,Sim.SET_CLEAR_TICKS+Sim.PICK_DELAY)
	g.choose(0)
	check(g.xp==0 and g.orbs.is_empty(),"fresh set resets XP")
	g.wave=g.set_count()
	g.start_room()
	g.hit(g.spawn(g.pos,"bug"),1,false)
	g.tick()
	check(g.orbs.is_empty() and g.xp==0 and g.state=="play","boss adds cannot advance the set")
	g.start("standard",12)
	var first:=g.xp_goal()
	for level in range(2,7):
		g.level=level
		check(g.xp_goal()>first,"lower introductory quota")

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
		check(arrivals<=[19,27,34,47][room],"arrival budget")
		print("Set ",room+1," arrivals: ",arrivals)
		check(g.state=="play" and g.xp==0,"time alone cannot clear a set")
		advance(g,2*Sim.HZ)
		check(g.serial>last,"spawns continue after 30 seconds")
		clear_with_orbs(g)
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
	clear_with_orbs(g)
	check(g.capacity==6 and g.timed() and g.state=="draft","quick start skips redundant award")
	check(g.pick_delay==Sim.PICK_DELAY,"quick start draft guard")

func god_mode() -> void:
	var g:=clean()
	g.hp=1
	g.toggle_god_mode()
	var m:=g.spawn(g.pos,"bug")
	g.projectile(m,Vector2.ZERO)
	advance(g,1)
	check(g.hp==1 and g.state=="play" and g.hurt<=0,"god mode blocks contact and projectiles")
	g.wave=g.set_count()
	g.start_room()
	advance(g,23*Sim.STEP)
	check(g.warning==g.pos.y,"god mode preserves boss telegraph")
	advance(g,8*Sim.STEP)
	check(g.hp==1 and g.state=="play" and g.warning<0,"god mode survives the warning band")
	g.hit(g.boss,g.boss_health(),true)
	advance(g,2*Sim.HZ+Sim.REWARD_TICKS)
	g.choose(0)
	check(g.level==2 and g.god_mode and g.test_run,"god mode carries through boss and draft")
	g.toggle_god_mode()
	g.injure()
	g.tick()
	check(g.state=="lost" and g.test_run,"damage resumes without restoring record eligibility")
	g.start("standard",7)
	check(not g.god_mode and not g.test_run,"fresh unassisted run")

func mix_beat(g: Sim, count: int) -> void:
	g.mobs.clear()
	for i in count: g.spawn(Vector2(600,200),"bug")
	var previous:=g.arrangement
	g.step+=1
	g.music_step()
	if g.step%16!=0:
		check(g.arrangement==previous,"hold mix between downbeats")
	else:
		check(absi(g.arrangement-previous)<=1,"one layer per bar")
	var expected:="kick"
	if g.arrangement>1:
		expected="beat%d_%d_%d"%[g.arrangement-2,(g.step>>5)%4,g.step%16]
	check(g.events.back().audio==expected,"uninterrupted scoring kick")
	for i in 3:
		g.step+=1
		g.music_step()

func music() -> void:
	var g:=clean()
	var state_before:=g.rng.state
	for level in range(Sim.SYNTH,Sim.ORCHESTRA+1):
		g.level=level
		g.step=-1
		g.arrangement=0
		mix_beat(g,1)
		for count in [2,1,2,1,0,0,0,1,6,0,1,1]:
			mix_beat(g,count)
			check(g.arrangement==1,"no changes for threshold chatter or brief clears")
		for count in [2,2,1,2]: mix_beat(g,count)
		check(g.arrangement==2,"three strong kicks add a layer")
		for i in 8: mix_beat(g,6)
		check(g.arrangement==4,"sustained pressure reaches full mix")
		for i in 16: mix_beat(g,0)
		check(g.arrangement==0,"sustained clear releases to pulse")
	check(g.rng.state==state_before,"music leaves run RNG alone")
	var lengths: Array[int]=[]
	var opening: Array=[]
	for count in [0,1,2,4,6]:
		g.mobs.clear()
		for i in count: g.spawn(Vector2(600,200),"bug")
		for level in range(Sim.SYNTH,Sim.ORCHESTRA+1):
			g.level=level
			g.events.clear()
			for i in 128:
				g.step=i
				g.music_step()
			if level==Sim.SYNTH:
				opening=g.events.duplicate()
				lengths.append(g.events.size()/8)
			else:
				check(g.events==opening,"shared eight-bar synth pattern "+g.genre())
	check(lengths==[4,6,10,11,14],"distinct patterns with more notes as the room fills")
	g.level=Sim.SYNTH
	g.wave=g.set_count()
	g.start_room()
	g.tick()
	check(g.arrangement>=3,"boss maintains musical pressure")

func tracks() -> void:
	var g:=Sim.new()
	g.start("standard",82)
	var attacks: Array[Array]=[]
	for level in range(1,7):
		g.level=level
		g.wave=g.set_count()
		g.start_room()
		check(g.room_name()==g.headliner() and g.boss.hp==g.boss_health(),"boss identity and health")
		g.invulnerable=10
		g.spawn_in=99.
		var volley_ticks: Array[int]=[]
		for tick in 2*Sim.BAR:
			g.tick()
			if not g.bullets.is_empty() and g.frame>=Sim.BAR and g.frame<2*Sim.BAR:
				volley_ticks.append(g.frame%Sim.BAR)
			g.bullets.clear()
			g.events.clear()
		check(not volley_ticks.is_empty() and not volley_ticks in attacks,"distinct volley rhythm "+g.genre())
		attacks.append(volley_ticks)
		if level==Sim.CHIP: check(volley_ticks==[0,100,180],"swing falls between sixteenths")
		g.boss.hp=g.boss_health()/2-1
		advance(g,Sim.QUARTER)
		check(g.raging() and g.arrangement==(3 if level==Sim.SYNTH else 4),"rage mix "+g.genre())

func late_draft() -> void:
	var g:=Sim.new()
	g.start("standard",22)
	g.level=Sim.ORCHESTRA
	g.build.assign(["armor","magnet","heavy","cut","stride","auto"])
	g.max_hp=7
	g.hp=3
	g.draft()
	check(g.offers==["armor"],"full basic pool falls back to Reinforced")
	advance(g,Sim.PICK_DELAY)
	g.choose(0)
	check(g.hp==6 and g.max_hp==9 and g.wave==1,"Reinforced stacks and advances")
	clear_with_orbs(g)
	check(g.state=="intro" and g.next_name()==g.headliner(),"boss title follows second half")
	advance(g,Sim.REWARD_TICKS)
	check(g.boss!=null,"boss title advances automatically")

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
	clear_with_orbs(g)
	check(g.state=="reward" and g.capacity==2 and g.hp==4,"first clear awards ammo")
	advance(g,Sim.REWARD_TICKS-1)
	g.choose(0)
	check(g.state=="reward" and g.build.is_empty(),"no draft on first clear")
	advance(g,1)
	check(g.state=="play" and g.wave==1 and g.available()==2,"automatic start with scatter")
	g.invulnerable=40
	clear_with_orbs(g)
	check(g.state=="draft" and g.offers[0]=="auto" and g.capacity==2,"guaranteed auto in first draft")
	advance(g,Sim.PICK_DELAY-1)
	g.choose(0)
	check(g.build.is_empty(),"ignore early selection")
	advance(g,1)
	g.choose(0)
	check(g.wave==2 and g.capacity==2 and g.state=="play","upgrade goes straight to set three")
	g.invulnerable=40
	clear_with_orbs(g)
	check(g.state=="reward" and g.capacity==3 and g.available()==3,"third chamber and slug")
	advance(g,Sim.REWARD_TICKS)
	check(g.wave==3 and g.build.size()==1,"no second upgrade yet")
	g.invulnerable=40
	clear_with_orbs(g)
	advance(g,Sim.PICK_DELAY)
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
	advance(g,130+Sim.REWARD_TICKS)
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
	# Use a later quota so the same inputs stay in combat for all 12 seconds.
	g.level=Sim.CHIP
	g.start_room()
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
	return [g.frame,g.pos,g.score,g.mobs.size(),g.trails.size(),g.loops,g.reclaims,g.perfects,g.xp,g.orbs.size()]

func full_run(mode: String) -> void:
	var g:=Sim.new()
	g.start(mode,198)
	var sequence: Array[String]=[]
	for level in [1,2,3,4,5,6]:
		check(g.level==level and g.wave==0,"level begins at first set")
		for i in g.set_count():
			clear_with_orbs(g)
			if g.state in ["reward","intro"]:
				sequence.append("intro" if g.state=="intro" else "ammo")
				advance(g,Sim.REWARD_TICKS)
			else:
				check(not g.relic and not g.offers.is_empty(),"available basic choices")
				if level>1: check((i+1)*2==g.set_count(),"midpoint upgrade")
				for key in g.offers:
					check(not g.catalog.mods[key].relic and (key=="armor" or not key in g.build),"only armor repeats")
				sequence.append("upgrade")
				advance(g,Sim.PICK_DELAY)
				g.choose(0)
		check(g.boss!=null and g.capacity==(6 if g.classic else [3,5,6,6,6,6][level-1]),"boss rounds")
		sequence.append("boss")
		g.hit(g.boss,g.boss_health(),true)
		advance(g,1)
		check(g.state=="burst","boss collapse precedes splash")
		for i in Sim.HZ+1:
			if g.state!="burst": break
			advance(g,1)
		check(g.state=="complete" and g.reward_left==Sim.REWARD_TICKS,"level complete splash")
		g.choose(0)
		advance(g,Sim.REWARD_TICKS-1)
		check(g.state=="complete" and g.level==level,"splash stays on cleared track")
		advance(g,1)
		if level<6:
			check(g.state=="draft" and g.pick_delay==Sim.PICK_DELAY and g.relic and g.offers.size()==3,"post-boss draft")
			sequence.append("relic")
			advance(g,Sim.PICK_DELAY)
			g.choose(0)
	var expected:=["upgrade","upgrade","boss"] if g.classic else ["ammo","upgrade","ammo","upgrade","boss"]
	for level in range(2,7):
		expected.append("relic")
		if not g.classic and level==2:
			expected.append_array(["ammo","upgrade","ammo","intro","boss"])
		elif not g.classic and level==3:
			expected.append_array(["upgrade","ammo","boss"])
		else:
			expected.append_array(["upgrade","intro","boss"])
	check(g.build.size()==12 and g.max_hp==5+2*g.build.count("armor"),"seven upgrades and five relics")
	check(sequence==expected and g.state=="win","complete reward sequence "+mode)
	g.start(mode,199)
	check(g.level==1 and g.wave==0 and g.build.is_empty() and g.capacity==(6 if g.classic else 1),"fresh restart")

func bot_runs(mode:="standard",measure:=false) -> void:
	var wins:=0
	var times: Array[Array]=[]
	for level in Sim.GENRES: times.append([])
	var runs:=5 if measure else 10
	for seed_id in runs:
		var g:=Sim.new()
		g.start(mode,seed_id)
		if measure: g.toggle_god_mode()
		var entered:=0
		var current_level:=1
		for tick in 120000:
			if g.state=="draft":
				g.choose(seed_id%g.offers.size())
			# Include the boss and all transitions, picking cards as soon as allowed.
			if measure and (g.level!=current_level or g.state=="win"):
				times[current_level-1].append(float(tick-entered)/Sim.HZ)
				entered=tick
				current_level=g.level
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
			var destination:=Sim.CENTER+Vector2.from_angle(tick/120.0*1.4)*Vector2(180,128)
			var distance:=INF
			for orb in g.orbs:
				var d:=g.pos.distance_squared_to(orb.pos)
				if d<distance:
					distance=d
					destination=orb.pos
			g.moving=g.pos.direction_to(destination)
			advance(g,1)
		if g.state=="win": wins+=1
		check(g.state in ["win","lost"],"run terminates")
	if measure:
		check(wins==runs,"all timing runs finish")
		if wins!=runs: return
		var medians: Array[int]=[]
		for level in times.size():
			times[level].sort()
			var seconds:=roundi(times[level][runs/2])
			medians.append(seconds)
			if level>0: check(seconds>=60 and seconds<=125,"level duration "+Sim.GENRES[level])
		print(mode," median level seconds ",medians)
		return
	print("Seeded runs: %d won out of 10"%wins)
	check(wins>0,"bot can win")

func _initialize() -> void:
	pickups()
	pacing()
	god_mode()
	music()
	tracks()
	late_draft()
	cursor_dash()
	mechanics()
	var expected:=schedule(60)
	for fps in [24,30,75,90,120,144,165,200,240,360,500,1000]:
		check(schedule(fps)==expected,"schedule %d"%fps)
	print("Frame-pacing comparison 24–1000 Hz: ",expected)
	full_run("standard")
	full_run("classic")
	bot_runs()
	if "--pace" in OS.get_cmdline_user_args():
		bot_runs("standard",true)
		bot_runs("classic",true)
	print("FAILURES: ",failures)
	quit(int(failures>0))
