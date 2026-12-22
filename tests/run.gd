extends "res://tests/suite.gd"
const Sim=preload("res://src/simulation.gd")

func advance(g: Sim,n: int) -> void:
	for j in n:
		g.tick()
		g.events.clear()

func clean(opening:="classic") -> Sim:
	var g:=Sim.new()
	g.open_stage=false # Fixtures here use the original walls.
	g.start(opening,21)
	g.trails.clear()
	g.mobs.clear()
	g.incoming.clear()
	g.events.clear()
	g.spawn_in=99
	g.pos=Vector2(100,200)
	g.aim=Vector2(700,200)
	return g

func clear_with_orbs(g: Sim) -> void:
	var rounds:=g.capacity
	var cards:=g.build.size()
	for i in g.xp_goal()-g.xp:
		g.hit(g.spawn(g.pos,"bug"),3,false)
	advance(g,1)
	check(g.xp==g.xp_goal() and g.orbs.is_empty(),"full XP ends the set")
	check(g.state=="complete" and g.reward_left==Sim.SET_CLEAR_TICKS,"XP splash before every reward")
	check(g.completion_title()=="SET COMPLETE","XP clears only the current set")
	advance(g,Sim.SET_CLEAR_TICKS-1)
	g.choose(0)
	check(g.state=="complete" and g.capacity==rounds and g.build.size()==cards and g.offers.is_empty(),"no early reward or selection")
	advance(g,1)

func pickups() -> void:
	var g:=clean()
	for i in 5:
		g.frame+=Sim.STEP
		g.events.clear()
		g.orbs.append(Sim.XPOrb.new(g.pos,g.frame))
		g.collect_xp()
		check(g.events.has({"audio":"xp"})==(i%2==0),"continuous pickups sound every half beat")
		check(g.last_pickup==g.frame,"every pickup flashes the XP bar")
	check(g.xp==5,"every grouped pickup counts")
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
	g.hit(g.spawn(g.pos+Vector2(55,0),"bug"),1,true)
	g.hit(g.spawn(g.pos+Vector2(115,0),"bug"),1,false)
	g.dash_to_cursor=true
	g.dash(Vector2(777,200))
	advance(g,28)
	check(g.xp==2 and g.orbs.is_empty(),"cursor dash collects along the path")
	g.hit(g.spawn(g.pos+Vector2.LEFT*100,"bug"),1,false)
	g.moving=Vector2.LEFT
	advance(g,50)
	check(g.xp==3,"walk through an orb")
	g.moving=Vector2.ZERO
	for i in g.xp_goal()-g.xp+1: g.hit(g.spawn(g.pos,"bug"),1,false)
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

func sound_pickups() -> void:
	var g:=clean()
	var spawn_state:=g.rng.state
	var heal_state:=g.heal_rng.state
	var keys: Dictionary={}
	for i in 1600:
		var mob:=g.spawn(Vector2(780,17),"tank")
		var before:=g.sound_rng.state
		g.hit(mob,1,false)
		check(g.sound_rng.state==before,"surviving enemies never roll a sound drop")
		g.hit(mob,10,i%2==0)
		var after:=g.sound_rng.state
		g.hit(mob,10,true)
		check(after==g.sound_rng.state,"one sound roll per kill")
	for drop in g.sound_drops:
		keys[drop.module]=true
		check(Rect2(Vector2.ZERO,g.world_size).has_point(drop.pos),"sound pickup stays on stage")
	check(keys.size()==Sim.SOUND_MODULES.size() and g.sound_drops.size()<g.kills,"only some kills drop sound modules")
	check(g.orbs.size()==1600 and g.rng.state==spawn_state and g.heal_rng.state==heal_state,"sound drops preserve XP, spawns and healing")
	for opening in ["standard","classic"]:
		for seed_value in 20:
			g=clean(opening)
			g.sound_rng.seed=seed_value
			var halfway:=ceili(g.xp_goal()*.5)
			for i in halfway: g.hit(g.spawn(Vector2(300,200),"bug"),9,false)
			check(not g.sound_drops.is_empty(),"every set drops a sound module by halfway")
			if g.capacity==1:
				for drop in g.sound_drops: check(drop.module!="Chord","Chord waits for a second round")
	g=clean()
	g.modules.assign(["fork","rattle","press"])
	g.sound_drops.append(Sim.SoundDrop.new(g.pos+Vector2(95,0),g.frame,"Swell"))
	g.select_chamber(3)
	g.dash_to_cursor=true
	g.dash(g.aim)
	advance(g,24)
	check(g.sound_modules=={3:"Swell"} and g.xp==0 and g.next_slot()==3,"dash installs on the selected pitch without spending it")
	g.fire()
	var trail:=g.trails[0]
	check(trail.slot==3 and trail.pattern.waves==3 and trail.ends.size()==2 and trail.pattern.damage==2.5,"sound leaves the stacked weapon intact")
	g.sound_drops.append(Sim.SoundDrop.new(g.pos,g.frame,"Slide"))
	g.tick()
	check(g.sound_modules=={3:"Swell",4:"Slide"},"next pickup follows automatic cycling")
	g.sound_drops.append(Sim.SoundDrop.new(g.pos,g.frame,"Chord"))
	g.tick()
	check(g.sound_modules=={3:"Swell",4:"Chord"},"a new module replaces the old one")
	g.start_room()
	check(g.sound_modules=={3:"Swell",4:"Chord"} and g.sound_drops.is_empty(),"fitted modules carry into the next room")
	g=clean()
	g.capacity=2
	g.fire()
	advance(g,20)
	g.fire()
	check(g.next_slot()==-1 and g.sound_slot()==1,"empty rack targets the last shot")
	g.select_chamber(0)
	g.sound_drops.append(Sim.SoundDrop.new(g.pos,g.frame,"Ratchet"))
	g.tick()
	check(g.sound_modules=={0:"Ratchet"} and g.next_slot()==-1,"target a looping pitch without reloading")
	g.events.clear()
	g.strike(g.trails[0],true)
	check(g.events.back().data.mod=="Ratchet","already looping trail picks up the module on repeat")
	g.dash_contact()
	check(g.sound_modules=={0:"Ratchet"} and g.trails.is_empty(),"reclaim keeps the module")
	aim_module()
	g.sound_drops.append(Sim.SoundDrop.new(g.pos+Vector2.UP*100,g.frame,"Chord"))
	g.state="paused"
	advance(g,Sim.SOUND_LIFETIME)
	g.state="play"
	advance(g,Sim.SOUND_LIFETIME-1)
	check(g.sound_drops.size()==1,"pause freezes the sound drop")
	advance(g,1)
	check(g.sound_drops.is_empty(),"unclaimed sound drops expire")
	g.start_rush(0,[],3,17)
	check(g.sound_modules.is_empty(),"fresh run clears every module")
	g.sound_modules[0]="Swell"
	g.enter_boss()
	var checkpoint:=g.sound_rng.state
	g.hit(g.spawn(g.pos,"bug"),1,false)
	g.sound_drops.append(Sim.SoundDrop.new(g.pos,g.frame,"Slide"))
	g.tick()
	check(g.sound_modules[0]=="Slide" and g.orbs.is_empty(),"boss rooms allow sound pickups without XP")
	g.retry_boss()
	check(g.sound_modules=={0:"Swell"} and g.sound_rng.state==checkpoint,"boss retry restores the starting module and drop sequence")

# Damage one tank takes from a strike and its follow-ups.
func mod_damage(g: Sim, l: Sim.Trail, at: Vector2, echo:=true, pluck:=false) -> float:
	g.mobs.clear()
	var target:=g.spawn(at,"bug")
	target.hp=50.
	g.strike(l,echo,false,pluck)
	for i in 40:
		g.advance_bursts(l)
		g.advance_rolls(l)
	g.events.clear()
	return 50.-target.hp

func sound_modules() -> void:
	var g:=clean()
	var ahead:=Vector2(300,200)
	var l:=Sim.Trail.new(g.pos,Vector2.RIGHT,0,0)
	g.trails.append(l)
	for key in Sim.SOUND_MODULES:
		g.sound_modules[0]=key
		check(is_equal_approx(mod_damage(g,l,ahead,false),1.),"first shot stays plain with "+key)
	check(l.repeats==0,"the opening shot is not a repeat")
	g.sound_modules[0]="Swell"
	var grown: Array[float]=[]
	for i in 6: grown.append(mod_damage(g,l,ahead))
	check(grown==[1.25,1.5,1.75,2.,2.,2.],"Swell climbs for four repeats, then holds")
	check(is_equal_approx(mod_damage(g,l,ahead,true,true),2.*Sim.RHYTHM_GAIN) and l.repeats==6,"a pluck uses the current Swell without advancing it")
	check(is_equal_approx(mod_damage(g,Sim.Trail.new(g.pos,Vector2.RIGHT,0,0),ahead),1.25),"reclaiming and firing again starts Swell over")
	g.sound_modules[0]="Chord"
	check(is_equal_approx(mod_damage(g,l,ahead),1.),"Chord needs company")
	for slot in [2,5]: g.trails.append(Sim.Trail.new(Vector2(50,400),Vector2.DOWN,slot,0))
	check(is_equal_approx(mod_damage(g,l,ahead),1.+2*Sim.CHORD_GAIN),"Chord counts the other loops")
	check(g.looping_after(l)==[2,5] and g.looping_after(g.trails[1])==[5,0],"Chord plays the next loops round the rack")
	g.sound_modules[0]="Ratchet"
	check(is_equal_approx(mod_damage(g,l,ahead),1.+2*Sim.RATCHET_SHARE) and l.rolls.is_empty(),"Ratchet lands three hits")
	g.mobs.clear()
	var front:=g.spawn(Vector2(250,200),"bug")
	var back:=g.spawn(Vector2(400,200),"bug")
	front.hp=1.
	back.hp=2.
	g.strike(l,true)
	for i in Sim.RATCHET_TICKS.back(): g.advance_rolls(l)
	check(front.hp==0. and is_equal_approx(back.hp,1.5),"later hits of a roll reach past a kill")
	g.events.clear()
	g.modules.assign(["rattle"])
	var burst:=Sim.Trail.new(g.pos,Vector2.RIGHT,0,0,g.modules)
	check(is_equal_approx(mod_damage(g,burst,ahead),1.+2*Sim.RATCHET_SHARE+2*Sim.Pulse.RATTLE_FOLLOWUP),"Ratchet and Rattle keep separate clocks")
	g.modules.clear()
	g.sound_modules[0]="Slide"
	l.repeats=0
	var above:=g.pos+Vector2.RIGHT.rotated(-.2)*200.
	var below:=g.pos+Vector2.RIGHT.rotated(.2)*200.
	var grazes: Array[float]=[]
	for at: Vector2 in [below,below,above,above]: grazes.append(mod_damage(g,l,at))
	check(grazes==[.5,0.,0.,.5],"Slide grazes alternate sides")
	check(is_equal_approx(mod_damage(g,l,ahead),1.),"Slide never hits the same enemy twice")
	l.repeats=0
	check(mod_damage(g,l,g.pos+Vector2.RIGHT.rotated(.2)*400.)==0.,"Slide stops at its reach")
	# Every module has to do something with every weapon.
	for weapon in Sim.Pulse.WEAPONS:
		for key in Sim.SOUND_MODULES:
			var gained:=0.
			for side in [-1,1]:
				for angle in range(0,90,3):
					var at:=g.pos+Vector2.RIGHT.rotated(side*deg_to_rad(angle))*80.
					var hits: Array[float]=[]
					for mod in ["",key]:
						g.sound_modules[0]=mod
						var blade:=Sim.Trail.new(g.pos,Vector2.RIGHT,0,0,[],false,false,g.world_size,weapon)
						g.trails[0]=blade
						hits.append(mod_damage(g,blade,at)+mod_damage(g,blade,at))
					check(hits[1]>=hits[0]-.001,"%s never weakens %s"%[key,weapon])
					gained+=hits[1]-hits[0]
			check(gained>1.,"%s helps %s"%[key,weapon])
	# Vinyl refreshes its records instead of drawing a line.
	g.modules.assign(["vinyl"])
	for key in Sim.SOUND_MODULES:
		g.sound_modules[0]=key
		var groove:=Sim.Trail.new(g.pos,Vector2.RIGHT*200,0,0,g.modules)
		g.trails.assign([groove])
		g.mobs.clear()
		var target:=g.spawn(groove.orbit.center,"bug")
		target.hp=50.
		groove.orbit.elapsed=groove.orbit.arrival
		g.strike(groove,true)
		var expected: float={"Swell":1.25,"Ratchet":1.5,"Slide":1.,"Chord":1.}[key]
		check(is_equal_approx(groove.record_strike.damage,expected) and groove.rolls.is_empty(),"records take "+key)
		check(is_equal_approx(50.-target.hp,.5 if key=="Slide" else 0.),"only Slide cuts inside the groove")
	g=clean()
	g.sound_modules[0]="Ratchet"
	g.fire()
	g.strike(g.trails[0],true)
	g.pos=g.trails[0].nearest(g.pos+Vector2.RIGHT*60)
	g.mobs.clear()
	var safe:=g.spawn(ahead,"tank")
	var health:=safe.hp
	g.dash_contact()
	advance(g,20)
	check(safe.hp==health and g.trails.is_empty(),"reclaiming stops a roll")

func arrivals() -> void:
	var g:=Sim.new()
	var positions: Array[Vector2]=[]
	for seed_id in 40:
		g.start("classic",seed_id)
		check(g.incoming.size()==6 and g.mobs.is_empty(),"six marked arrivals")
		check(g.events.size()==6,"one cue per opening enemy")
		for m in g.incoming:
			check(g.events.has({"voice":"bug","arrival":true,"pos":m.pos}),"cue at marker")
			check(m.pos.distance_to(g.pos)>=Sim.SPAWN_CLEARANCE,"clear of ship")
			check(Rect2(Vector2.ZERO,g.world_size).grow(-m.radius).has_point(m.pos),"whole shell on deck")
			for other in g.incoming:
				if m!=other: check(m.pos.distance_to(other.pos)>=48.,"separate opening markers")
		positions.append(g.incoming[0].pos)
	g.start("classic",0)
	check(positions[0]==g.incoming[0].pos and positions[0]!=positions[1],"seeded placement")
	g.start("standard",120)
	var first:=g.incoming[0]
	var marker:=first.pos
	var start:=g.pos
	g.strike(Sim.Trail.new(g.pos,first.pos-g.pos,0,0,[],false,false,g.world_size),false)
	advance(g,Sim.ARRIVAL_TICKS-1)
	check(g.mobs.is_empty() and g.kills==0 and g.orbs.is_empty(),"warning is intangible")
	g.state="paused"
	advance(g,Sim.HZ)
	check(g.frame==Sim.ARRIVAL_TICKS-1 and g.incoming[0]==first,"pause freezes marker")
	g.state="play"
	g.pos=first.pos
	var rng_state:=g.rng.state
	g.tick()
	check(g.mobs.is_empty() and g.hp==g.max_hp and g.incoming.size()==1,"dash into marker stays safe")
	check(g.incoming==[first] and first.pos==marker and g.rng.state==rng_state,"blocked arrival holds its original marker")
	check(not g.events.any(func(e): return e.get("arrival",false)),"blocked arrival does not replay its chime")
	g.announce("gun")
	var other:=g.incoming.back() as Sim.Actor
	advance(g,Sim.ARRIVAL_TICKS)
	check(g.mobs==[other] and g.incoming==[first],"blocked marker lets later enemies land on time")
	g.pos=start
	g.tick()
	check(g.mobs==[other,first] and g.incoming.is_empty(),"held enemy activates once the ship moves clear")
	check(first.pos==marker and first.old==marker,"first active frame stays at the announced position")
	g.start_rush(Sim.SYNTH,[],3,32)
	check(g.events.has({"voice":"boss","arrival":true,"pos":g.boss.pos}),"boss arrival cue")
	g.spawn_in=0.
	advance(g,Sim.STEP-1)
	check(g.incoming.is_empty(),"reinforcement waits for a sixteenth")
	g.tick()
	check(g.incoming.size()==1,"boss reinforcement has warning")
	g.retry_boss()
	check(g.incoming.is_empty() and g.mobs==[g.boss],"retry clears pending arrivals")

func enemy_audio() -> void:
	var g:=clean()
	g.song_offset=37
	g.offset_ms=70
	var beats:={"bug":[1,2,3,4],"gun":[1,2,3,4],"tank":[1,3],"dart":[2,4],
		"shield":[1,3],"amp":[1,2],"flanker":[1,3]}
	for kind in beats: g.spawn(Vector2(620,200),kind)
	for tick in Sim.BAR:
		g.tick()
		var heard: Array[String]=[]
		for ev in g.events:
			if ev.has("voice"): heard.append(ev.voice)
		for kind in beats:
			var due: bool=g.song_frame%Sim.QUARTER==0 and (1+g.song_frame%Sim.BAR/Sim.QUARTER) in beats[kind]
			check(heard.count(kind)==int(due),"musical accent "+kind)
		g.events.clear()
	g.soundcheck(Sim.TRANCE)
	for tick in Sim.BAR: g.tick()
	for ev in g.events: check(not ev.has("voice"),"soundcheck has no enemies in the mix")

func spawn_rates() -> void:
	# Count scheduled arrivals on a fresh downbeat without hitting the crowd cap.
	# Each row follows the track's set order and ends with boss reinforcements.
	var expected:={
		"standard":[[26,33,34,40,11],[34,46,53,53,11],[49,55,11],[64,68,11],[69,69,11],[72,72,11]],
		"classic":[[53,69,14],[57,77,14],[58,78,14],[60,80,14],[67,82,14],[70,86,14]]
	}
	var g:=Sim.new()
	for mode in ["standard","classic"]:
		g.start(mode,49)
		var previous:=0
		for level in range(Sim.SYNTH,Sim.ORCHESTRA+1):
			g.level=level
			for set_id in g.set_count()+1:
				g.wave=set_id
				g.start_room()
				var count:=g.incoming.size()
				g.incoming.clear()
				for tick in 30*Sim.HZ:
					g.frame+=1
					g.pace_room()
					if g.incoming.is_empty(): continue
					check(g.song_frame%Sim.STEP==0,"arrival stays on a sixteenth")
					count+=g.incoming.size()
					g.incoming.clear()
				check(count==expected[mode][level-1][set_id],"30-second spawn count "+mode+" "+g.stage_label())
				if set_id==0:
					check(count>previous,"each track opens faster "+mode+" "+g.genre())
					previous=count

func synth_ramp() -> void:
	var g:=Sim.new()
	g.start("standard",49)
	# Leave one slot for a pair. A held marker counts towards the cap.
	g.spawn_random()
	g.spawn(Sim.CENTER,"bug")
	g.spawn_in=0.
	g.pace_room()
	check(g.serial==3 and g.incoming.size()==3,"only one of the pair fits")
	g.incoming.clear()
	g.pace_room()
	check(g.incoming.is_empty() and g.spawn_in>1.,"no backlog after a full room")
	for mode in ["standard","classic"]:
		g.start(mode,49)
		g.wave=g.set_count()-1
		g.start_room()
		check(g.incoming.size()==(8 if g.mode.quick else 7),"Redline opening crowd")
		for section in 3:
			g.xp=ceili(g.xp_goal()*section/3.)
			g.spawn_in=0.
			g.pace_room()
			var steps: int=([5,4,3] if g.mode.quick else [9,7,6])[section]
			check(is_equal_approx(g.spawn_in,steps*Sim.STEP*Sim.DT),"fast pickups advance Redline "+mode)

func pacing() -> void:
	var g:=Sim.new()
	g.start("standard",49)
	for room in 4:
		check(g.wave==room and g.state=="play","correct set after reward")
		var rounds:=g.capacity
		g.invulnerable=60.
		var opening:=g.incoming.size()
		check(opening==1+2*room,"growing opening crowd")
		var first:={}
		var last:=g.serial
		for tick in 30*Sim.HZ:
			g.incoming.clear()
			g.tick()
			if g.state=="play": check(g.capacity==rounds,"no mid-set unlock")
			if g.serial!=last:
				last=g.serial
				for m in g.incoming:
					opening+=1
					first.get_or_add(m.kind,opening)
					if room==0: check(m.kind in ["bug","dart"],"opening enemy pool")
			for ev in g.events:
				check(ev.get("audio")!="chamber","no chamber chime")
				check(ev.get("kind")!="text","no combat text")
			g.events.clear()
		if room==0: check(first.get("dart")==8,"dart before the first bar of XP fills")
		if room==1: check(first.get("tank")==5 and first.get("gun")==12,"tank before gunner in Override")
		check(opening==[26,33,34,40][room],"opening opening on the continuing song")
		print("Set ",room+1," opening: ",opening)
		check(g.state=="play" and g.xp==0,"time alone cannot clear a set")
		advance(g,2*Sim.HZ)
		check(g.serial>last,"spawns continue after 30 seconds")
		clear_with_orbs(g)
		if room%2==0:
			check(g.state=="play" and g.wave==room+1 and g.capacity==1 and g.offers.is_empty(),"straight to the next one-round set")
		else:
			check(g.state=="draft" and not g.relic and g.capacity==rounds,"only upgrade")
			check(g.pick_delay==Sim.PICK_DELAY,"draft input guard")
			advance(g,Sim.PICK_DELAY)
			g.choose(0)
	check(g.boss!=null and g.capacity==1 and g.build.size()==2,"first boss loadout")
	g.start("standard",49)
	g.invulnerable=60.
	advance(g,9*Sim.HZ)
	check(g.mobs.size()+g.incoming.size()<=4,"first ten seconds capped")
	g.start("classic",49)
	g.invulnerable=60.
	clear_with_orbs(g)
	check(g.capacity==6 and g.state=="draft","quick start skips redundant award")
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
	advance(g,2*Sim.BAR-Sim.WARNING_TICKS)
	check(g.warning==g.pos.y,"god mode preserves boss telegraph")
	advance(g,Sim.WARNING_TICKS)
	check(g.hp==1 and g.state=="play" and g.warning<0,"god mode survives the warning band")
	g.hit(g.boss,g.boss_health(),true)
	advance(g,2*Sim.HZ)
	g.resolve_completion()
	advance(g,Sim.PICK_DELAY)
	g.choose(0)
	advance(g,Sim.PICK_DELAY)
	g.choose(0)
	check(g.level==2 and g.god_mode and g.test_run,"god mode carries through boss and draft")
	check(g.hp==g.max_hp,"ship is fully repaired on the next track")
	g.hp=1
	g.toggle_god_mode()
	g.injure()
	g.tick()
	check(g.state=="lost" and g.test_run,"damage resumes without restoring record eligibility")
	g.start("standard",7)
	check(not g.god_mode and not g.test_run,"fresh unassisted run")

func music() -> void:
	# Neither the opening pack nor fast XP and kills may bring the pad
	# into Synth's first set. Check the actual bar edges, including retries.
	for mode in ["standard","classic","loop2","loop4"]:
		var opening:=clean(mode)
		opening.xp=opening.xp_goal()-1
		for i in 12: opening.spawn(Vector2(500+25*i,200),"bug").speed=0.
		opening.kills+=9
		advance(opening,4*Sim.BAR-1)
		check(opening.arrangement==Sim.Mix.DRUMS,"four bars of Synth drums "+mode)
		advance(opening,1)
		check(opening.arrangement==Sim.Mix.BASS,"bass on the next downbeat "+mode)
		advance(opening,8*Sim.BAR)
		check(opening.arrangement==Sim.Mix.BASS,"no pad in Synth set one "+mode)
		opening.advance_room()
		# Exercise the XP floor in isolation, with no further threats.
		opening.incoming.clear()
		opening.spawn_in=99.
		opening.xp=opening.xp_goal()-1
		advance(opening,3*Sim.BAR-1)
		check(opening.arrangement==Sim.Mix.BASS,"keep bass through the start of set two "+mode)
		advance(opening,1)
		check(opening.arrangement==Sim.Mix.TEXTURE,"pad enters in set two "+mode)
		advance(opening,3*Sim.BAR)
		check(opening.arrangement==(Sim.Mix.FULL if opening.mode.quick else Sim.Mix.TEXTURE),"Synth set two limit "+mode)
		opening.start(mode,21)
		advance(opening,2*Sim.BAR)
		check(opening.arrangement==Sim.Mix.DRUMS,"retry restores the drum intro "+mode)
	# After the opening phrases, a sustained fight can climb once per bar.
	var g:=clean("standard")
	g.level=Sim.TRANCE
	g.frame=10*Sim.BAR
	g.step=g.frame/Sim.STEP
	for i in 12: g.spawn(Vector2(500+25*i,200),"bug").speed=0.
	for mix in range(Sim.Mix.DRUMS,Sim.Mix.FULL):
		advance(g,Sim.BAR-1)
		check(g.arrangement==mix,"wait for beat one before adding a layer")
		advance(g,1)
		check(g.arrangement==mix+1,"crowd builds the mix one layer at a time")
	g.mobs.clear()
	advance(g,2*Sim.BAR-1)
	check(g.arrangement==Sim.Mix.FULL,"brief clear keeps the groove")
	advance(g,1)
	check(g.arrangement==Sim.Mix.TEXTURE,"two quiet bars release one layer")
	for i in 4: g.projectile_at(Vector2(700,100),Vector2.ZERO)
	advance(g,4*Sim.BAR)
	check(g.arrangement==Sim.Mix.BASS,"projectiles sustain bass without enemies")
	g.bullets.clear()
	# Clearing a wave between beats has to register even with no survivors.
	for i in 6: g.hit(g.spawn(Vector2(700,200),"bug"),1,false)
	advance(g,Sim.BAR)
	check(g.arrangement==Sim.Mix.TEXTURE and g.xp==0,"kills contribute independently of XP")
	g=clean("standard")
	g.frame=10*Sim.BAR
	g.step=g.frame/Sim.STEP
	advance(g,Sim.BAR-Sim.STEP)
	for i in 9: g.spawn(Vector2(600+25*i,200),"bug")
	advance(g,Sim.STEP)
	check(g.arrangement==Sim.Mix.DRUMS,"single crowded step cannot force a change")
	# Even a sustained crowd can't front-load a later track. A cleared room
	# must still release layers after the opening phrases have passed.
	for mode in ["standard","classic"]:
		for level in range(Sim.TRANCE,Sim.ORCHESTRA+1):
			g=clean(mode)
			g.level=level
			g.start_room()
			g.incoming.clear()
			g.spawn_in=99.
			for i in 24: g.spawn(Vector2(400+19*i,200),"bug").speed=0.
			for bar in range(1,11):
				advance(g,Sim.BAR)
				var expected:=Sim.Mix.DRUMS+int(bar>=2)+int(bar>=5)+int(bar>=10)
				check(g.arrangement==expected,"crowded opening "+mode+" "+g.genre())
			g.mobs.clear()
			advance(g,2*Sim.BAR)
			check(g.arrangement==Sim.Mix.TEXTURE,"late track quiet release")
			g.arranger.threats=9.
			g.arranger.advance(g)
			check(g.arrangement==Sim.Mix.TEXTURE,"nine threats no longer force Full")
			g.kills+=24
			g.arranger.advance(g)
			check(g.arrangement==Sim.Mix.FULL,"a big clear can still bring back Full")
	# Compare identical quiet rooms at each stage, including compressed routes.
	for mode in ["standard","classic"]:
		for level in range(Sim.SYNTH,Sim.ORCHESTRA+1):
			g.start(mode,21)
			g.level=level
			for wave in g.set_count():
				g.wave=wave
				g.start_room(wave>0)
				g.incoming.clear()
				g.mobs.clear()
				g.spawn_in=99.
				if wave==0: check(g.arrangement==Sim.Mix.DRUMS,"reset to drums "+g.genre())
				if wave>=2: check(g.arrangement==Sim.Mix.FULL,"full on set three and four "+g.genre())
				advance(g,4*Sim.BAR)
				var minimum: int=([1,2,4,4] if g.level==Sim.SYNTH or g.set_count()==4 else [1,4])[wave]
				check(g.arrangement==minimum,"quiet stage floor "+g.genre())
				g.xp=ceili(g.xp_goal()*.5)
				advance(g,Sim.BAR)
				check(g.arrangement==mini(minimum+1,Sim.Mix.FULL),"halfway progress "+g.genre())
	# A very early clear can't skip the song's opening four bars.
	g.start("classic",7)
	g.god_mode=true
	advance(g,37)
	g.advance_room()
	advance(g,4*Sim.BAR-38)
	check(g.arrangement==1,"mid-bar choice holds the drum intro")
	advance(g,1)
	check(g.arrangement==2,"fast clears still get bass before texture")
	advance(g,Sim.BAR)
	check(g.arrangement==3,"texture follows on a separate downbeat")
	advance(g,3*Sim.BAR)
	check(g.arrangement==4,"short routes reach full in the second set")
	g=clean("standard")
	advance(g,37)
	g.advance_room()
	g.advance_room()
	advance(g,Sim.BAR-38)
	check(g.arrangement==Sim.Mix.DRUMS,"even skipped sets wait for a downbeat")
	advance(g,1)
	check(g.arrangement==Sim.Mix.FULL,"the third set guarantees the full mix after fast clears")

	var lengths: Array[int]=[]
	var opening: Array=[]
	var drums:=["beat0_0_0","beat0_0_14","beat0_0_4","beat0_0_14","beat0_0_8","beat0_0_14","beat0_0_12","beat0_0_14"]
	for mix in 5:
		for level in range(Sim.SYNTH,Sim.ORCHESTRA+1):
			g.soundcheck(level)
			g.arrangement=mix
			g.events.clear()
			var state_before:=g.rng.state
			for i in 128:
				g.step=i
				g.music_step()
			check(g.rng.state==state_before,"music leaves run RNG alone")
			check(g.arrangement==mix,"Soundcheck holds the selected mix")
			if level==Sim.TRANCE:
				opening=g.events.duplicate()
				lengths.append(g.events.size()/8)
				if mix==1:
					for i in opening.size(): check(opening[i].audio==drums[i%8],"backbeat and hats before bass")
			elif level==Sim.SYNTH:
				check(g.events.size()==(32 if mix==Sim.Mix.KICK else 0),"only the isolated kick is sequenced in Synth")
			elif level in Sim.PULSE_LOOPS:
				check(g.events.is_empty(),"no extra synth over the baked mix at any density")
			else:
				check(g.events==opening,"shared eight-bar synth pattern "+g.genre())
	check(lengths==[4,8,10,11,14],"kick, drums, bass, texture and full patterns")
	for level in range(Sim.SYNTH,Sim.ORCHESTRA+1):
		g.start_rush(level,[],6,82)
		var looped:=level in [Sim.SYNTH,Sim.TRANCE,Sim.DARK_BREAKBEAT,Sim.DUB_TECHNO]
		check(g.events.count({"audio":"boss_accent"})==int(not looped),"only later bosses accent the entrance")
		g.events.clear()
		g.invulnerable=6.
		for tick in 2*Sim.BAR:
			g.tick()
			check(g.arrangement==(4 if level in [Sim.SYNTH,Sim.ORCHESTRA] else 3),"boss backing from the first kick")
			if looped or level in Sim.PULSE_LOOPS:
				for event in g.events:
					var key: String=event.get("audio","")
					check(key!="kick" and not key.begins_with("beat"),"no doubled drums over the boss loop")
			var due:=not looped and g.frame==2*Sim.BAR
			check(g.events.count({"audio":"boss_accent"})==int(due),"boss accent rhythm "+g.genre())
			g.events.clear()
		g.boss.hp=1
		g.hit(g.boss,1,true)
		g.tick()
		check(g.events.has({"audio":"boss_out"}) and g.arrangement==0,"brake the music on defeat")
		advance(g,Sim.HZ+1)
		check(g.track_complete() and g.arrangement==1,"return to the track's drums")
		var clock:=g.song_frame
		var notes: Array=[]
		for i in Sim.BAR:
			g.tick()
			for event in g.events: notes.append(event.audio)
			g.events.clear()
		check(g.song_frame==clock+Sim.BAR,"victory keeps the clock")
		if level==Sim.SYNTH or level in Sim.PULSE_LOOPS:
			check(notes.is_empty(),"victory leaves the drums to the loops")
		else:
			check(notes.size()==8 and notes.count("beat0_0_14")==4,"drums and hats after victory")
	# Mid-bar choices carry the regular groove to beat one, even if a
	# dedicated boss loop will replace the sequencer.
	for level in range(Sim.SYNTH,Sim.ORCHESTRA+1):
		g.start("standard",7)
		g.level=level
		g.wave=g.set_count()-1
		g.frame=4*Sim.BAR+3*Sim.STEP
		g.arrangement=Sim.Mix.FULL
		g.advance_room()
		g.invulnerable=10.
		g.spawn_in=99.
		var looped:=level in Sim.BOSS_LOOPS
		check(g.boss!=null and g.arranger.waiting_for_boss(g) and g.events.is_empty(),"no mid-bar entrance cue "+g.genre())
		g.state="paused"
		advance(g,Sim.BAR)
		g.state="play"
		advance(g,Sim.STEP-1)
		g.tick()
		check(g.arrangement==Sim.Mix.FULL and g.song_frame==4*Sim.BAR+Sim.QUARTER,"pause holds the incoming boss bar")
		check(g.events.has({"audio":"beat2_2_4"})==(level!=Sim.SYNTH and level not in Sim.PULSE_LOOPS),"keep the normal backbeat "+g.genre())
		advance(g,3*Sim.QUARTER-1)
		check(g.arranger.waiting_for_boss(g),"hold until the last tick "+g.genre())
		g.tick()
		check(not g.arranger.waiting_for_boss(g) and g.song_frame==5*Sim.BAR,"boss mix lands on beat one "+g.genre())
		check(g.events.count({"audio":"boss_accent"})==int(not looped),"one entrance accent for later bosses")
		check(g.events.filter(func(e): return e.get("voice")=="boss" and e.arrival).size()==1,"one boss chime "+g.genre())
		check(g.events.has({"audio":"beat1_2_0"})==(level==Sim.DUBSTEP),"sequenced downbeat only under Aftershock")
		if not looped:
			advance(g,Sim.BAR-1)
			g.tick()
			check(not g.events.has({"audio":"boss_accent"}),"no early accent on the next even bar")
			advance(g,Sim.BAR-1)
			g.tick()
			check(g.events.count({"audio":"boss_accent"})==1,"accent repeats two bars after entry")
	for level in [Sim.SYNTH,Sim.DARK_BREAKBEAT,Sim.DUB_TECHNO,Sim.ORCHESTRA]:
		g.soundcheck(level)
		g.tick()
		check(g.events.is_empty(),"Soundcheck leaves the downbeat to the pulse loop "+g.genre())
	# A timed intro ending on beat one must use that very downbeat.
	g.start("standard",7)
	g.level=Sim.DARK_BREAKBEAT
	g.wave=g.set_count()-1
	g.state="intro"
	g.reward_left=Sim.BAR
	advance(g,Sim.BAR-1)
	g.tick()
	check(g.boss!=null and not g.arranger.waiting_for_boss(g) and g.song_frame==Sim.BAR,"Blue Note joins an aligned intro immediately")
	for event in g.events: check(not event.has("audio"),"no duplicate hit on a timed boss entrance")

func intermission_music() -> void:
	var g:=clean()
	advance(g,37)
	g.finish_set()
	var frozen:=g.frame
	var clock:=g.song_frame
	# Finish a Quick Start set between beats, then stay on its cards for a loop.
	for i in Sim.SET_CLEAR_TICKS+8*Sim.BAR:
		g.tick()
		clock+=1
		check(g.frame==frozen and g.song_frame==clock,"only the music advances during the break")
		check(g.arranger.baked_beat(g) and g.events.is_empty(),"the Synth drum loop continues alone through the draft")
		g.events.clear()
	g.choose(0)
	check(g.frame==0 and g.song_frame==clock,"picking a card preserves song position")
	g.tick()
	for event in g.events:
		check(not event.has("audio"),"no extra kick on entering a set")
	advance(g,Sim.QUARTER-(g.song_frame%Sim.QUARTER))
	check(g.on_beat(g.nearest_beat()),"next scoring beat follows the menu clock")
	g.state="paused"
	clock=g.song_frame
	advance(g,Sim.BAR)
	check(g.song_frame==clock,"pause holds the music")
	g.start("standard",7)
	check(g.song_frame==0 and g.step==-1,"new run starts at the first downbeat")

func pursuit() -> void:
	# Compare a full bar of unobstructed travel with the old track averages.
	var averages:=[1.,1.,1.017,1.15,1.038,1.059]
	var distances:={}
	for level in range(Sim.SYNTH,Sim.ORCHESTRA+1):
		for kind: String in ["bug","dart","tank","gun"]:
			var g:=clean()
			g.level=level
			var start:=Vector2(700,200)
			var m:=g.spawn(start,kind)
			var speeds: Array[float]=[]
			for tick in Sim.BAR:
				advance(g,1)
				speeds.append(m.vel.length())
			var mean:=start.distance_to(m.pos)/(2.*m.speed)
			var label:=g.genre()+" "+kind
			check(start.distance_to(m.pos)>distances.get(kind,0.),"faster travel each track "+label)
			distances[kind]=start.distance_to(m.pos)
			check(absf(mean-averages[level-1])<(.09 if kind=="gun" else .025),"bar travel "+label)
			check(speeds.max()>1.3*m.speed and speeds.min()<m.speed,"push and glide "+label)
			if level!=Sim.SYNTH: continue
			var first:=speeds[Sim.QUARTER-1]
			var second:=speeds[2*Sim.QUARTER-1]
			if kind=="dart": check(first>second*2.,"dart pushes on beat two")
			elif kind=="tank": check(second>first*2.,"tank pushes on beat three")
			else: check(first>m.speed and second>m.speed,"push on every beat "+kind)

func gun_rhythm() -> void:
	var g:=clean()
	advance(g,37)
	g.start_room(true)
	g.mobs.clear()
	g.incoming.clear()
	g.trails.clear()
	g.spawn_in=99.
	g.offset_ms=70
	var a:=g.spawn(Vector2(32,80),"gun")
	var b:=g.spawn(Vector2(750,120),"gun")
	check(a.fire_at==4*Sim.QUARTER and b.fire_at==5*Sim.QUARTER,"stagger guns on the continuing song")
	advance(g,a.fire_at-g.song_frame-Sim.STEP)
	var planted:=a.pos
	g.state="paused"
	advance(g,Sim.BAR)
	g.state="play"
	advance(g,Sim.STEP-1)
	check(a.pos==planted and g.bullets.is_empty(),"gun holds its position before firing")
	var shots: Array[int]=[]
	for tick in Sim.GUN_PERIOD*3:
		advance(g,1)
		if g.bullets.is_empty(): continue
		check(g.bullets.size()==1,"gunners keep separate beats")
		shots.append(g.song_frame)
		var shot:=g.bullets[0]
		check(shot.pos.is_equal_approx(shot.old+shot.vel*Sim.DT),"bullet moves from launch")
		g.bullets.clear()
	check(shots==[240,300,540,600,840,900],"gun attacks stay on the kick without drift")

func tracks() -> void:
	var g:=Sim.new()
	g.start("standard",82)
	var attacks:=[[0],[30,90,150,210],[0,100,180],[0,90,120,180],[120,210],[0,90,120,210]]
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
			var heard:=false
			for event in g.events:
				if event.get("voice")=="boss" and not event.arrival: heard=true
			check(heard==(not g.bullets.is_empty()),"boss sounds on real volleys "+g.genre())
			check((g.volley_phase()==0.)==(not g.bullets.is_empty()),"recoil only on a real volley "+g.genre())
			if not g.bullets.is_empty() and g.frame>=Sim.BAR and g.frame<2*Sim.BAR:
				volley_ticks.append(g.frame%Sim.BAR)
			g.bullets.clear()
			g.events.clear()
		check(volley_ticks==attacks[level-1],"volley rhythm "+g.genre())
		g.boss.hp=g.boss_health()/2-1
		advance(g,Sim.QUARTER)
		check(g.raging() and g.arrangement==4,"rage mix "+g.genre())
		# Start a boss between beats and check a full bar in rage.
		advance(g,37)
		g.start_room(true)
		g.boss.hp=1
		g.invulnerable=10.
		g.spawn_in=99.
		advance(g,Sim.BAR)
		for tick in Sim.BAR:
			g.bullets.clear()
			advance(g,1)
			var due: bool=g.song_frame%Sim.BAR in attacks[level-1]
			check(due!=g.bullets.is_empty(),"rage volleys follow the song "+g.genre())
			check(due==(g.volley_phase()==0.),"boss ports follow the volley "+g.genre())

func equip(g: Sim, key: String, rank: int) -> void:
	for i in rank: g.build.append(key)

func tiered_rewards() -> void:
	var g:=Sim.new()
	g.start("standard",31)
	for key in g.catalog.mods:
		var entry: Dictionary=g.catalog.mods[key]
		g.start("standard",31)
		var limit:=1 if entry.relic else Sim.MAX_TIER
		for rank in range(1,limit+1):
			g.wave=0
			g.draft(entry.relic)
			if rank==1 and key not in g.offers: g.offers[0]=key
			check(g.offers.size()==3 and g.offers.count(key)==1,"next tier offered once "+key)
			advance(g,Sim.PICK_DELAY)
			g.choose(g.offers.find(key))
			check(g.tier(key)==rank and g.equipped_items()==[key],"one equipped item "+key)
			if key=="armor": check(g.max_hp==5+rank and g.hp==g.max_hp,"Shell increases HP once per pick")
			if key=="reach": check(g.dash_range()==150.+rank*15,"Stretch adds ten percentage points")
		g.draft(entry.relic)
		check(key not in g.offers and g.offers.size()==3,"capped item leaves pool "+key)
		g.offers[0]=key
		advance(g,Sim.PICK_DELAY)
		g.choose(0)
		check(g.tier(key)==limit and g.state=="draft","reject a stale capped card "+key)
	g.start("classic",9)
	check(g.build.is_empty() and g.tier("reach")==0 and g.dash_range()==150.,"fresh run resets tiers")
	g.start_rush(0,[],3,9)
	for rank in range(1,Sim.MAX_TIER+1):
		g.skip_stage()
		if rank==1: g.offers[0]="reach"
		check("reach" in g.offers and "pickup" not in g.offers and "sustain" not in g.offers,"Full Rush tier choices")
		advance(g,Sim.PICK_DELAY)
		g.choose(g.offers.find("reach"))
		check(g.relic and g.tier("reach")==rank,"upgrade precedes Full Rush relic")
		advance(g,Sim.PICK_DELAY)
		g.choose(0)
		if g.state=="module":
			advance(g,Sim.PICK_DELAY)
			g.pass_module()
		g.retry_boss()
		check(g.dash_range()==150.+rank*15 and g.build.size()==2*rank,"retry keeps tiers and relics")

func late_draft() -> void:
	var g:=Sim.new()
	g.start("standard",22)
	g.level=Sim.ORCHESTRA
	equip(g,"armor",5)
	g.build.append("auto")
	g.max_hp=10
	g.hp=3
	g.draft()
	check(g.offers.size()==3 and "armor" not in g.offers and "auto" in g.offers,"only uncapped items can return")
	for key in g.offers: check(g.offers.count(key)==1,"no duplicate offers")
	advance(g,Sim.PICK_DELAY)
	g.choose(0)
	check(g.hp==3 and g.max_hp==10 and g.wave==1,"capped Shell stays at five")
	clear_with_orbs(g)
	check(g.state=="intro" and g.next_name()==g.headliner(),"boss title follows second half")
	advance(g,Sim.REWARD_TICKS)
	check(g.boss!=null,"boss title advances automatically")

func upgrades() -> void:
	var g:=clean()
	var basics:=0
	for key in g.catalog.mods:
		if not g.catalog.mods[key].relic: basics+=1
	check(basics==16,"sixteen basic upgrades")
	g.hp=2
	g.draft()
	g.offers.assign(["armor","lead","tap"])
	advance(g,Sim.PICK_DELAY)
	g.choose(0)
	check(g.max_hp==6 and g.hp==4,"Shell adds one max HP and repairs two")
	g=clean()
	g.build.assign(["stride","cut"])
	g.dash()
	check(g.dash_left==150 and g.cooldown==.3,"dash bonuses split from movement and damage")
	g=clean()
	equip(g,"reach",4)
	equip(g,"reset",5)
	g.dash()
	check(g.dash_left==210 and is_equal_approx(g.cooldown,.3),"dash cards combine")
	advance(g,60)
	check(g.cooldown<=.00001 and g.pos.x==310,"extended endpoint and recharge")
	g=clean()
	equip(g,"pickup",5)
	equip(g,"reach",4)
	g.dash_to_cursor=true
	g.dash()
	check(g.dash_left==210,"Stretch caps cursor travel")
	g.hit(g.spawn(g.pos+Vector2(185,52),"bug"),1,false)
	advance(g,25)
	check(g.xp==1 and g.orbs.is_empty(),"Antenna sweeps a cursor dash")
	g=clean()
	equip(g,"pickup",5)
	equip(g,"sustain",5)
	g.hit(g.spawn(g.pos+Vector2(54,0),"bug"),2,false)
	g.hit(g.spawn(g.pos+Vector2(55,0),"bug"),2,false)
	g.old=g.pos
	g.collect_xp()
	check(g.xp==1 and g.orbs.size()==1 and g.orbs[0].lifetime==9*Sim.HZ,"pickup boundary and extended lifetime")
	advance(g,9*Sim.HZ-1)
	check(g.orbs.size()==1,"extended note survives")
	advance(g,1)
	check(g.orbs.is_empty(),"extended note expires")
	g=clean()
	g.build.append("battery")
	equip(g,"magnet",4)
	g.trails.append(Sim.Trail.new(g.pos+Vector2(0,25),Vector2.RIGHT,0,0))
	g.dash_contact()
	advance(g,Sim.QUARTER+15)
	check(g.charged(),"capacitor holds a second beat")
	advance(g,Sim.QUARTER)
	check(not g.charged(),"capacitor expires")
	for kit in [[],["buckshot"],["press"]]:
		g=clean()
		g.modules.assign(kit)
		for key in ["lead","stable","heavy","bore"]: equip(g,key,4)
		g.build.append("auto")
		g.focused=true
		advance(g,25)
		var m:=g.spawn(g.pos+Vector2(120,0),"tank")
		m.hp=30
		g.fire()
		var base:=2.5 if "press" in kit else 1.
		check(m.hp==30-(base+1) and is_equal_approx(g.trails[0].radius,16.8),"offbeat width stacks with Aperture")
		check(is_equal_approx(g.velocity.length(),g.trails[0].pattern.kick*.24),"focus stacks with stabilizer")
		g.strike(g.trails[0],true)
		check(m.hp==30-2*(base+1) and is_equal_approx(g.trails[0].radius,21.8),"offbeat width combines with Overdrive on repeats")
		g.recoil=0
		g.fire(false)
		check(m.hp==30-(3*base+2.25),"Latch boosts the automatic shot without repeating Lead In")
	g=clean()
	equip(g,"bore",4)
	var edge:=g.spawn(Vector2(245,220),"bug")
	edge.hp=5
	g.fire()
	var left:=edge.hp
	g.strike(g.trails[0],true)
	check(left<5 and edge.hp==left,"initial-only width changes actual hits")
	g=clean()
	g.build.assign(["tap","spread","double"])
	g.hp=1
	var seed_before:=g.rng.state
	var dummy:=g.spawn(g.pos+Vector2(12,0),"tank")
	dummy.hp=10000
	var trail:=Sim.Trail.new(g.pos,Vector2.RIGHT,0,0,["buckshot"])
	var rolls:=RandomNumberGenerator.new()
	rolls.state=g.heal_rng.state
	for i in 1000:
		g.strike(trail,true)
		var chance:=rolls.randi_range(1,1000)
		check(g.heal_rng.state==rolls.state,"one Tap roll per target and repeat")
		check(g.hp==(2 if chance<=5 else 1),"heal exactly on a winning roll")
		if g.hp>1: break
	check(g.hp==2 and g.rng.state==seed_before,"healing is independent of spawns and drafts")
	g.hp=g.max_hp
	g.strike(trail,true)
	check(g.hp==g.max_hp,"no overheal")
	for kind in ["bug","tank","dart","gun","flanker","shield","amp","boss"]:
		var control:=clean()
		g=clean()
		for sim in [g,control]:
			if kind=="boss": sim.start_rush(1,[],3,21)
			else: sim.spawn(Vector2(500,200),kind)
			if sim==g: sim.build.append("slow")
			sim.tick()
		if kind=="boss": check(g.boss.pos==control.boss.pos,"Drag spares bosses")
		else: check(g.mobs[0].vel.is_equal_approx(control.mobs[0].vel*.96),"Drag "+kind)

func cursor_dash() -> void:
	for cursor in [false,true]:
		for upgraded in [false,true]:
			var g:=clean()
			g.dash_to_cursor=cursor
			if upgraded: equip(g,"reach",4)
			equip(g,"cut",4)
			var start:=g.pos
			var distance:=210. if upgraded else 150.
			var tank:=g.spawn(Vector2(167,200),"tank")
			var distant:=g.spawn(Vector2(485,200),"tank")
			for x in [214,512]:
				g.trails.append(Sim.Trail.new(Vector2(x,50),Vector2.DOWN,g.trails.size(),12))
			g.dash(Vector2(758,200))
			g.aim=Vector2(200,140)
			advance(g,28)
			check(g.pos.is_equal_approx(start+Vector2.RIGHT*distance),"fixed direction and hard range cap")
			check(tank.hp==1 and distant.hp==3 and g.reclaims==1,"only crossed targets and trails count")
			advance(g,65)
			var near:=g.pos+Vector2(27,44)
			g.dash(near)
			advance(g,28)
			check(g.pos.distance_to(near)<.01,"nearby target shortens dash")
	var g:=clean()
	g.pos=Vector2(40,350)
	g.dash_to_cursor=true
	g.dash(Vector2(-100,900))
	advance(g,28)
	check(g.pos.distance_to(Vector2(17,408))<.01,"cursor dash stays in bounds")

func skip_stage() -> void:
	var g:=Sim.new()
	g.skip_stage()
	check(g.state=="home" and not g.test_run,"skip only available during a fight")
	for mode in ["standard","classic","rush","practice"]:
		if mode in ["rush","practice"]: g.start_rush(3 if mode=="practice" else 0,[],3,43)
		else: g.start(mode,43)
		g.state="paused"
		g.skip_stage()
		check(g.state=="paused" and g.test_run==g.mode.rush,"pause ignores skip")
		g.state="play"
		var bosses:=0
		var sets:=0
		var module_stops:=0
		for i in 50:
			match g.state:
				"play":
					var before:=g.song_frame
					if g.boss: bosses+=1
					else: sets+=1
					g.skip_stage()
					check(g.test_run and g.song_frame==before,"skip disables records without advancing music")
					if mode=="standard": check(g.capacity==g.level,"skips keep the track’s ammo")
				"draft","module":
					var choices:=g.offers.duplicate()
					var stage:=g.state
					g.skip_stage()
					check(g.state==stage and g.offers==choices and g.pick_delay==Sim.PICK_DELAY,"skip cannot choose a card")
					if stage=="module": module_stops+=1
					advance(g,Sim.PICK_DELAY)
					g.choose(0)
				"win": break
				_:
					check(false,"unexpected transition while skipping "+g.state)
					return
		check(g.state=="win" and bosses==(1 if g.mode.practice else 6),"shortcut finishes "+mode)
		check(sets==(0 if g.mode.rush else (12 if g.mode.quick else 16)),"skip visits each set "+mode)
		check(g.build.size()==(0 if g.mode.practice else (10 if g.mode.rush else 12)) and module_stops==(0 if g.mode.practice else 3),"all rewards offered "+mode)
	g.start("standard",43)
	check(not g.test_run and not g.god_mode,"skip flag resets on restart")

func movement() -> void:
	var g:=clean()
	var origin:=g.pos
	g.moving=Vector2.RIGHT
	advance(g,3)
	g.moving=Vector2.ZERO
	advance(g,3)
	check(g.velocity==Vector2.ZERO and g.pos.distance_to(origin)<2.,"a brief tap settles precisely")
	g.moving=Vector2.RIGHT
	advance(g,15)
	g.moving=Vector2.UP
	advance(g,6)
	check(g.velocity.y<0 and g.velocity.x>0 and is_equal_approx(g.velocity.length(),g.run_speed()),"corner keeps speed")
	advance(g,7)
	check(g.velocity.is_equal_approx(Vector2.UP*g.run_speed()),"turn settles onto the requested heading")
	g=clean()
	g.moving=Vector2.RIGHT
	advance(g,1)
	check(g.velocity.x>0 and g.velocity.x<g.run_speed(),"movement accelerates from rest")
	advance(g,14)
	check(g.velocity.x==g.run_speed(),"reach cruising speed")
	var at:=g.pos
	g.moving=Vector2.ZERO
	advance(g,5)
	check(g.pos.x>at.x and g.velocity.x>0,"coast on release")
	advance(g,20)
	check(g.velocity==Vector2.ZERO,"coasting ends")
	g.moving=Vector2.ONE
	advance(g,20)
	check(is_equal_approx(g.velocity.length(),g.run_speed()),"diagonal speed cap")
	g.moving=-Vector2.ONE
	advance(g,8)
	check(g.velocity.x<0 and g.velocity.y<0,"countersteering brakes faster than coasting")
	g.build.append("stride")
	advance(g,20)
	check(is_equal_approx(g.velocity.length(),220.5),"Glide speed")
	g.focused=true
	advance(g,6)
	check(g.velocity.length()<128.,"focus brakes into a slow strafe")
	g=clean()
	g.pos.x=Sim.EDGE.x
	g.moving=Vector2(-1,1)
	advance(g,10)
	check(g.velocity.x==0 and g.velocity.y>0 and g.pos.x==Sim.EDGE.x,"slide along a wall")
	g.moving=Vector2.RIGHT
	g.dash(g.pos+Vector2.RIGHT*200)
	advance(g,21)
	check(g.velocity.x>g.run_speed() and g.velocity.y==0,"steer through the dash for extra speed")
	advance(g,10)
	check(g.velocity.x==g.run_speed(),"dash momentum settles")
	g.aim=g.pos+Vector2.LEFT*100
	g.wave=2
	g.modules.assign(["press"])
	g.fire()
	check(g.velocity.x>g.run_speed() and g.velocity.length()<=Sim.MAX_SPEED,"fire backward for speed")
	g.focused=true
	g.start_room()
	check(g.velocity==Vector2.ZERO and not g.focused,"fresh room clears momentum and focus")

func downbeat_movement() -> void:
	var g:=clean()
	g.build.append("stride")
	g.moving=Vector2.RIGHT
	advance(g,Sim.BAR-11)
	g.moving=Vector2.UP
	g.tick()
	check(g.velocity.is_equal_approx(Vector2.UP*292.1625),"Snap turns 90 degrees instantly with Glide at the early edge")
	check(not g.events.has({"audio":"snap"}),"Snap leaves the kick audible")
	advance(g,Sim.SNAP_TICKS-1)
	check(g.velocity.is_equal_approx(Vector2.UP*292.1625),"Snap lasts half a beat")
	advance(g,4)
	check(g.velocity==Vector2.UP*220.5,"Snap settles to normal Glide speed")

	g=clean()
	g.moving=Vector2.RIGHT
	advance(g,5)
	g.moving=Vector2(1,-1).normalized()
	advance(g,4)
	check(g.snap_until==0,"starting and adding a diagonal leave the downbeat free")
	g.moving=Vector2.UP
	g.tick()
	check(g.velocity.is_equal_approx(Vector2.UP*Sim.RUN_SPEED*1.325),"brief key overlap still makes a right-angle Snap at the late edge")

	g=clean()
	g.moving=Vector2.RIGHT
	advance(g,Sim.BAR-12)
	g.moving=Vector2.LEFT
	advance(g,3)
	check(g.snap_until==0,"holding an early reversal into the window cannot trigger Snap")
	g.moving=Vector2(-1,1).normalized()
	advance(g,3)
	check(g.snap_until==0,"a 45 degree turn cannot trigger Snap")
	g.moving=-g.moving
	g.tick()
	check(g.velocity.normalized().is_equal_approx(g.moving) and g.movement_beat==Sim.BAR,"Snap reverses momentum before the bar line")
	var until:=g.snap_until
	advance(g,6)
	g.moving=-g.moving
	g.tick()
	check(g.snap_until==until,"another reversal cannot refresh Snap on the same downbeat")
	g.fire()
	g.dash()
	check(not g.breakbeat and g.cooldown==.75,"Snap spends the movement bonus")
	check(g.perfects==1 and g.dash_left>0,"Snap leaves the shot bonus and ordinary dash available")
	g.start_room()
	check(g.snap_until==0 and g.steer_dir==Vector2.ZERO and g.movement_beat<0,"new room clears movement bonuses")

	g=clean()
	g.mode=Sim.Mode.new()
	equip(g,"reach",4)
	equip(g,"reset",5)
	g.trails.append(Sim.Trail.new(g.pos,Vector2.UP,0,0))
	var origin:=g.pos
	g.projectile_at(origin+Vector2(4,38.9),Vector2.ZERO)
	g.projectile_at(origin+Vector2(95,40),Vector2.ZERO)
	g.projectile_at(origin+Vector2(248,0),Vector2.ZERO)
	g.dash(origin)
	g.dash()
	check(g.on_beat(g.nearest_beat()) and g.breakbeat and g.events.has({"audio":"breakbeat"}),"valid dash gets Breakbeat from the opening bar")
	check(is_equal_approx(g.cooldown,.3) and g.dash_left==210.,"Breakbeat keeps Rewind and Stretch")
	advance(g,1)
	check(g.bullets.size()==2 and g.reclaims==1,"sweep catches grazing bullets and still allows a reclaim")
	advance(g,24)
	check(g.bullets.size()==1 and g.bullets[0].pos==origin+Vector2(95,40),"Breakbeat reaches the last partial step and spares distant shots")
	g.projectile_at(g.pos+Vector2(0,22),Vector2.ZERO)
	advance(g,1)
	check(not g.breakbeat and g.bullets.size()==2,"no bullet clearing after landing")

	g=clean()
	g.offset_ms=100
	g.projectile_at(g.pos+Vector2(55,22),Vector2.ZERO)
	g.trails.append(Sim.Trail.new(g.pos+Vector2.RIGHT*60,Vector2.UP,0,0))
	g.dash()
	advance(g,18)
	check(g.bullets.size()==1 and g.charged(),"off-window launch can still earn a calibrated reclaim without Breakbeat")
	advance(g,Sim.BAR+12-g.frame)
	g.fire()
	g.dash()
	advance(g,1)
	check(g.breakbeat and g.charged() and g.perfects==1,"calibrated Breakbeat stacks with shot and reclaim timing")

func knockback() -> void:
	var previous:=0.
	for kit in [[],["buckshot"],["press"]]:
		var g:=clean()
		g.wave=2
		g.modules.assign(kit)
		var origin:=g.pos
		g.fire()
		var kick:=g.velocity
		check(kick.x<0 and kick.y==0 and g.trails[0].origin==origin,"kick opposite the aim from a fixed trail")
		g.fire()
		check(g.velocity==kick,"blocked shot cannot add kick")
		advance(g,30)
		var distance:=origin.x-g.pos.x
		check(distance>previous and g.velocity==Vector2.ZERO,"increasing kick from Pulse to Buckshot to Press")
		previous=distance
		g.strike(g.trails[0],true)
		g.capacity=1
		g.fire()
		check(g.velocity==Vector2.ZERO,"echo and empty trigger do not move the ship")
		g=clean()
		g.wave=2
		g.modules.assign(kit)
		g.focused=true
		g.fire()
		check(g.velocity.is_equal_approx(kick*.4),"focus cuts recoil")
		if "buckshot" in kit:
			var l:=g.trails[0]
			g.focused=false
			check(is_equal_approx((l.ends[2]-origin).angle(),deg_to_rad(7.)),"focused fan stays tight on release")

func beat_reclaim() -> void:
	var g:=clean()
	# Launch outside the window. Reach both trails on the kick at tick 60.
	advance(g,48)
	for i in 2: g.trails.append(Sim.Trail.new(Vector2(214,50),Vector2.DOWN,i,2))
	g.recoil=.36
	g.dash()
	advance(g,12)
	check(g.reclaims==2 and g.charged() and g.recoil<=0,"on-beat crossing readies the gun")
	g.fire()
	check(g.charged() and g.trails.is_empty(),"mid-dash trigger preserves charge")
	advance(g,60)
	var target:=g.spawn(Vector2(600,200),"tank")
	target.hp=10
	g.fire()
	check(is_equal_approx(target.hp,6.4) and g.perfects==1 and not g.charged(),"one charge stacks with the next kick")
	check(g.events.has({"audio":"accent"}),"charged kick plays its accent")
	g.strike(g.trails[0],true)
	check(is_equal_approx(target.hp,4.1),"only beat damage repeats")
	advance(g,16)
	g.fire()
	check(is_equal_approx(target.hp,3.1),"no second charge from a double reclaim")
	for offset in [0,100]:
		g=clean()
		g.offset_ms=offset
		advance(g,60)
		g.trails.append(Sim.Trail.new(Vector2(214,50),Vector2.DOWN,0,2))
		g.dash()
		advance(g,21)
		check(g.reclaims==1 and g.charged()==(offset==100),"judge contact time using beat calibration")
		g.state="paused"
		advance(g,Sim.HZ)
		check(g.charged()==(offset==100),"pause freezes charge")
		g.state="play"
		advance(g,Sim.HZ)
		check(not g.charged(),"unspent charge expires")

func pulse_hits() -> void:
	var g:=clean()
	advance(g,30)
	# Spawn in reverse order so the closest hit cannot depend on array order.
	var back:=g.spawn(Vector2(480,200),"tank")
	var middle:=g.spawn(Vector2(340,200),"bug")
	var front:=g.spawn(Vector2(200,200),"bug")
	g.fire()
	var trail:=g.trails[0]
	check(front.hp==0 and middle.hp==1 and back.hp==3,"Pulse stops even on a killing blow")
	check(trail.impacts[0]==front.pos and trail.ends[0].x>back.pos.x,"Pulse clips only its live beam")
	g.strike(trail,true)
	check(middle.hp==0 and back.hp==3 and trail.impacts[0]==middle.pos,"repeat finds the next living target and stops")
	g.pos=Vector2(600,200)
	g.dash_contact()
	check(g.trails.is_empty() and g.reclaims==1,"reclaim beyond the Pulse impact")
	g=clean()
	g.build.append("spread")
	var side:=Vector2.from_angle(Sim.SIDE_ANGLE)
	front=g.spawn(g.pos+side*130,"bug")
	back=g.spawn(g.pos+side*240,"bug")
	g.strike(Sim.Trail.new(g.pos,Vector2.RIGHT,0,0),true)
	check(front.hp==0 and back.hp==0,"Fracture side beams still pierce")

func melee() -> void:
	var g:=clean("standard")
	g.weapon="saber"
	advance(g,12) # Test an unaccented swing between the kick and the hat.
	var tank:=g.spawn(g.pos+Vector2(35,0),"tank")
	for angle in [-50,0,50]:
		g.spawn(g.pos+Vector2.RIGHT.rotated(deg_to_rad(angle))*80.,"dart")
	var behind:=g.spawn(g.pos-Vector2(48,0),"bug")
	var beyond:=g.spawn(g.pos+Vector2(130,0),"bug")
	g.projectile_at(g.pos+Vector2(42,0),Vector2.LEFT)
	g.fire()
	var l:=g.trails[0]
	check(g.kills==3 and tank.hp==1 and behind.hp==1 and beyond.hp==1,"saber cuts its whole arc once, including behind a tank")
	check(g.orbs.size()==3 and g.bullets.size()==1 and g.invulnerable<=0.,"normal XP, no bullet clear or free dodge")
	check(l.pattern.blade=="saber" and not l.orbit and g.velocity==Vector2.ZERO,"melee has its own shape and no recoil impulse")
	check(g.recoil==.25 and g.next_slot()==-1,"saber spends the only chamber")
	g.mobs.clear()
	g.bullets.clear()
	advance(g,Sim.QUARTER/2)
	g.fire()
	check(g.trails.size()==1 and g.dry>0,"swing blocked while the whole rack loops")
	g.pos+=Vector2(180,50)
	g.focused=true
	g.aim=Vector2.ZERO
	advance(g,Sim.BAR-g.frame-1)
	var target:=g.spawn(l.origin+Vector2(72,0),"bug")
	advance(g,1)
	check(target.hp<=0 and g.loops==1 and l.flash>0.,"saber repeats from the original position and aim")
	g.pos=l.origin+Vector2(75,40)
	g.dash(l.origin+Vector2(75,-50))
	advance(g,12)
	check(g.trails.is_empty() and g.reclaims==1,"dash through the rim recovers one whole sweep")
	g=clean()
	g.weapon="lance"
	g.select_chamber(4)
	g.focused=true
	var first:=g.spawn(g.pos+Vector2(120,0),"tank")
	first.hp=4.3
	g.projectile_at(g.pos+Vector2(60,23),Vector2.LEFT)
	g.projectile_at(g.pos+Vector2(60,45),Vector2.LEFT)
	var second:=g.spawn(g.pos+Vector2(128,0),"bug")
	var flank:=g.spawn(g.pos+Vector2(70,-30),"bug")
	g.fire()
	check(first.hp==0 and second.hp==1 and flank.hp==1,"on-beat lance deals 4.3 to the first target and parries within 26 units")
	check(g.bullets.size()==1 and g.bullets[0].pos.y==g.pos.y+45,"an on-beat thrust cuts only bullets in its path")
	check(g.trails[0].slot==4 and g.next_slot()==5 and g.perfects==1,"focused melee uses pitch selection and beat scoring")
	advance(g,44)
	g.fire()
	check(g.trails.size()==1,"lance has longer recovery")
	advance(g,1)
	g.fire()
	check(g.trails.size()==2 and g.trails[1].pattern.blade=="lance","Lance resumes on tick 45")
	g=clean()
	g.weapon="saber"
	g.frame=Sim.QUARTER/2
	g.fire()
	l=g.trails[0]
	g.strike(l,true)
	check(l.offbeat and l.radius==g.shot_radius(l.pattern)+Sim.OFFBEAT_WIDTH,"manual offbeat widens the melee repeat")
	g=clean()
	g.start_rush(Sim.SYNTH,[],6,24,"lance")
	g.encounter.full_damage_left=0.
	g.aim=g.boss.pos
	g.pos=g.aim+Vector2.DOWN*95.
	g.focused=true
	g.fire()
	check(is_equal_approx(g.boss.hp,g.boss_health()-1.075),"lance respects the Conductor guard")
	g=clean()
	g.weapon="saber"
	var carrier:=g.spawn(g.pos+Vector2(70,0),"shield")
	carrier.facing=Vector2.LEFT
	g.fire()
	check(carrier.hp==3,"a frontal sweep cannot cut through a shield")
	g=clean()
	g.weapon="saber"
	g.state="paused"
	g.fire()
	g.state="play"
	g.dash()
	g.fire()
	check(g.trails.is_empty(),"no attacks while paused or dashing")
	g=clean()
	g.build.append("auto")
	g.weapon="saber"
	g.focused=true
	g.held=true
	g.fire()
	advance(g,Sim.QUARTER/2+1)
	check(g.trails.size()==2 and g.trails[1].pattern.blade=="saber","Latch repeats the selected Saber even while braking")
	g.projectile_at(g.trails[0].origin+Vector2.RIGHT*40,Vector2.LEFT)
	g.strike(g.trails[0],true)
	check(g.bullets.size()==1,"repeats cannot parry")
	for key in ["saber","lance"]:
		g=clean()
		g.weapon=key
		g.modules.assign(["fork","rail","press"])
		g.build.append("stable")
		g.fire()
		var pattern:=g.trails[0].pattern
		var base:=Sim.Pulse.new([],false,key)
		check(pattern.reach==base.reach+24 and pattern.damage==base.damage+1,"Fork and Press affect "+key)
		check(pattern.piercing and pattern.width_bonus>=base.width_bonus+6,"Rail widens and pierces on "+key)
		check(is_equal_approx(g.recoil,base.delay*.95),"Anchor speeds melee recovery")
		g=clean()
		g.weapon=key
		g.modules.assign(["vinyl","buckshot","rattle"])
		var victim:=g.spawn(g.pos+Vector2.RIGHT*55,"tank")
		victim.hp=50.
		g.fire()
		var attack:=g.trails[0]
		check(is_equal_approx(victim.hp,50.-(base.damage+2.3)),"Buckshot adds close damage alongside the kick")
		advance(g,2*Sim.STEP)
		check(is_equal_approx(victim.hp,50.-(base.damage+3.8)),"two light Rattle strikes on "+key)
		var hp:=victim.hp
		g.strike(attack,true)
		check(is_equal_approx(victim.hp,hp-base.damage-3.3),"Vinyl boosts the repeating strike on "+key)

func weapon_rewards() -> void:
	for mode in ["standard","classic","rush"]:
		var g:=Sim.new()
		if mode=="rush": g.start_rush(0,["vinyl","rail","fork"],6,126,"lance")
		else: g.start(mode,19) # Rolls Saber, then Lance, then Pulse.
		g.sound_modules[0]="Slide"
		for level in range(1,7):
			if not g.mode.rush:
				g.wave=g.set_count()
				g.start_room()
			var original:=g.weapon
			g.skip_stage()
			if level==6: break
			while g.state=="draft":
				advance(g,Sim.PICK_DELAY)
				g.choose(0)
			if level%2==0:
				check(g.state=="play" and g.weapon==original,"no swap after an even boss")
				continue
			var replacement: String={1:"saber",3:"lance",5:"pulse"}[level]
			var chips:=g.modules.duplicate()
			var cards:=g.build.duplicate()
			var pick:=g.offers.find(replacement)
			check(pick>=0 and original not in g.offers and g.offers.size()==(2 if g.mode.rush else 3),"only alternate weapons, even when sockets are full")
			g.choose(pick)
			check(g.state=="module" and g.weapon==original,"weapon replacement respects input delay")
			advance(g,Sim.PICK_DELAY)
			g.choose(pick)
			g.choose(0)
			check(g.level==level+1 and g.weapon==replacement and g.state=="play","weapon replaces the old weapon and spends the deal")
			check(g.modules==chips and g.build==cards and g.sound_modules[0]=="Slide","swap preserves chips, relics and sounds")
			if g.mode.rush: g.retry_boss()
			g.aim=g.pos+Vector2.UP*80
			g.fire()
			check(g.weapon==replacement and g.trails[0].pattern.blade==("" if replacement=="pulse" else replacement),"next attack and retry use the replacement")
		check(g.state=="win","weapon route finishes "+mode)
		g.start_rush(2,[],3,1,"saber")
		g.start(mode if mode!="rush" else "standard",126)
		check(g.weapon=="pulse","campaign starts fresh after melee practice")

func weapon_pool() -> void:
	var g:=Sim.new()
	for weapon in Sim.Pulse.WEAPONS:
		var positions: Dictionary={}
		var counts: Dictionary={}
		for seed_id in 128:
			g.start_rush(0,["fork","vinyl"],6,seed_id,weapon)
			var before:=g.rng.state
			g.draft_modules()
			var cards:=g.offers.duplicate()
			g.draft_modules()
			check(g.offers==cards and g.rng.state==before,"repeatable deal independent of enemy and relic rolls")
			check(cards.size()==3 and weapon not in cards,"three choices excluding the equipped weapon")
			var swaps:=0
			for key in cards:
				check(cards.count(key)==1 and key not in g.modules,"no duplicates or installed chips")
				if key in Sim.Pulse.WEAPONS: swaps+=1
				else: check(key in g.catalog.modules,"only chips or weapons")
				positions.get_or_add(key,{})[cards.find(key)]=true
			counts[swaps]=true
		check(counts.size()==3,"zero, one or two swaps can appear")
		for key in g.catalog.modules.keys()+Sim.Pulse.WEAPONS:
			if key!=weapon and key not in g.modules:
				check(positions.get(key,{}).size()==3,key+" can appear in every card position")

func opening_drafts() -> void:
	var g:=Sim.new()
	for mode in ["standard","classic","rush"]:
		var positions: Dictionary={}
		for seed_id in 128:
			if mode=="rush": g.start_rush(0,[],3,seed_id)
			else: g.start(mode,seed_id)
			g.draft()
			positions[g.offers.find("auto")]=true
			check(g.offers.size()==3,"three opening upgrades in "+mode)
			for key in g.offers:
				check(g.offers.count(key)==1 and not g.catalog.mods[key].relic,"distinct basic upgrades in "+mode)
		check(positions.size()==4,"Latch can be absent or in any opening slot in "+mode)

func mechanics() -> void:
	var g:=Sim.new()
	g.start("standard",29)
	advance(g,Sim.ARRIVAL_TICKS)
	check(g.state=="play" and g.mobs.size()==1 and g.capacity==1,"live target after the opening cue")
	g.aim=g.mobs[0].pos
	g.fire()
	check(g.trails.size()==1 and g.kills==1,"live first shot")
	g.dash()
	advance(g,30)
	check(g.trails.is_empty() and g.capacity==1 and g.reclaims==1,"dash works immediately without rushing progression")
	g.invulnerable=40
	advance(g,14*Sim.HZ-g.frame)
	check(g.on_beat(g.nearest_beat()) and g.capacity==1,"beat scoring independent of music density")
	g.hp=3
	clear_with_orbs(g)
	check(g.state=="play" and g.wave==1 and g.capacity==1 and g.hp==4,"first clear repairs hull and keeps one round")
	check(g.build.is_empty() and g.modules.is_empty(),"no draft on first clear")
	g.invulnerable=40
	clear_with_orbs(g)
	check(g.state=="draft" and g.offers.size()==3 and g.capacity==1,"three choices in first draft")
	advance(g,Sim.PICK_DELAY-1)
	g.choose(0)
	check(g.build.is_empty(),"ignore early selection")
	advance(g,1)
	g.choose(0)
	check(g.wave==2 and g.capacity==1 and g.state=="play","upgrade goes straight to set three")
	g.invulnerable=40
	clear_with_orbs(g)
	check(g.state=="play" and g.capacity==1 and g.modules.is_empty(),"one chamber through Redline")
	check(g.wave==3 and g.build.size()==1,"no second upgrade yet")
	g.invulnerable=40
	clear_with_orbs(g)
	advance(g,Sim.PICK_DELAY)
	check(g.state=="draft" and not g.relic and g.next_name()=="THE CONDUCTOR","second upgrade before boss")
	g.choose(0)
	check(g.boss!=null and g.boss.hp==24 and g.capacity==1 and g.build.size()==2,"one round at the boss")
	g.invulnerable=40
	g.aim=g.pos+Vector2.DOWN
	g.fire()
	g.held=true
	advance(g,2*Sim.HZ)
	g.held=false
	check(g.trails.size()==1,"one loaded round sustains one loop")
	g.dash()
	advance(g,30*Sim.HZ)
	check(g.capacity==1 and g.trails.is_empty() and g.state=="play","reclaim without gaining chambers during the boss")
	# Give Pulse a clear shot past the reinforcements for the reward test.
	g.mobs.assign([g.boss])
	g.boss.hp=1
	g.aim=g.boss.pos
	g.fire()
	advance(g,130)
	check(g.track_complete(),"last shot clears the track")
	g.resolve_completion()
	check(g.state=="draft" and g.relic and g.offers.size()==3,"boss defeat awards a relic")
	for key in g.offers: check(g.catalog.mods[key].relic,"only relics after boss")
	g.choose(1)
	check(g.build.size()==2 and g.state=="draft","relic input guard")
	advance(g,Sim.PICK_DELAY)
	var picked:=g.offers[1]
	var points:=g.score
	g.choose(1)
	check(g.state=="module" and picked in g.build and not g.relic and g.offers.size()==3,"relic granted before separate module pick")
	var chip:=g.offers.find_custom(func(key): return key in g.catalog.modules)
	var chosen:=g.offers[chip]
	g.choose(chip)
	g.pass_module()
	check(g.state=="module" and g.modules.is_empty(),"module input guard")
	advance(g,Sim.PICK_DELAY)
	g.choose(3)
	check(g.state=="module" and g.modules.is_empty(),"unlisted module key ignored")
	g.choose(chip)
	check(g.level==2 and g.wave==0 and g.capacity==2 and g.score==points,"Trance adds the second chamber and keeps score")
	check(g.state=="play" and g.boss==null and picked in g.build,"relic active in level two")
	g.fire()
	check(g.modules==[chosen] and chosen not in g.build and g.trails[0].pattern.angles==Sim.Pulse.directions([chosen],false),"installed module stays separate from the relic")
	g.start("standard",923)
	g.hp=1
	g.injure()
	g.tick()
	check(g.state=="lost","defeat")
	g=clean()
	advance(g,54)
	var tank:=g.spawn(Vector2(210,200),"tank")
	tank.hp=4
	g.fire()
	check(g.perfects==1 and is_equal_approx(tank.hp,.4) and g.trails[0].beat==4,"on-beat damage")
	advance(g,Sim.BAR+5)
	check(is_equal_approx(tank.hp,.4),"no duplicate repeat on nearest kick")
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
	g.modules.assign(["buckshot"])
	advance(g,30)
	var wing:=g.spawn(Vector2(245,236),"bug")
	tank=g.spawn(Vector2(234,200),"tank")
	wing.speed=0
	tank.speed=0
	g.fire()
	check(wing.hp==0 and tank.hp==2,"offbeat Buckshot deals full damage to both targets")
	advance(g,Sim.BAR)
	check(tank.hp==1 and g.loops==0,"overlapping pellets only hit once on repeat")
	for fork in [false,true]:
		g=clean()
		g.modules.assign(["buckshot","fork"] if fork else ["buckshot"])
		for y in range(-84,85,28): g.spawn(g.pos+Vector2(140,y),"bug")
		g.fire()
		check(g.kills==(6 if fork else 3),"on-beat Buckshot clears three per fan")
		check((g.mobs[3].hp>0)==fork,"unfocused split leaves a gap between fans")
	g=clean()
	g.wave=2
	g.modules.assign(["press"])
	advance(g,30)
	var far:=g.spawn(Vector2(265,200),"tank")
	tank=g.spawn(Vector2(202,200),"tank")
	g.fire()
	check(tank.hp==.5 and far.hp==3,"offbeat Press leaves half a hit on the nearest tank")
	g.strike(g.trails[0],true)
	check(tank.hp<=0 and far.hp==3,"repeat finishes the injured tank")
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
	g.level=Sim.DARK_BREAKBEAT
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
			g.focused=ticks%240<45
			g.aim=g.world_size*.5+Vector2.from_angle(ticks*.05)*180
			if ticks%49==0: g.fire()
			if ticks%170==0: g.dash()
			g.tick()
			g.events.clear()
			ticks+=1
		var visual:=g.old.lerp(g.pos,float(partial)/fps)
		if visual!=g.pos and visual!=g.old: smooth+=1
	check(ticks==1440 and g.seconds==12.0,"fixed rate %d"%fps)
	if fps>120: check(smooth>0,"intermediate snapshots at %d"%fps)
	return [g.frame,g.pos,g.velocity,g.charged_until,g.score,g.mobs.size(),g.trails.size(),g.loops,g.reclaims,g.perfects,g.xp,g.orbs.size()]

func full_run(mode: String) -> void:
	var g:=Sim.new()
	g.start(mode,198)
	var sequence: Array[String]=[]
	var installed: Array[String]=[]
	for level in [1,2,3,4,5,6]:
		check(g.level==level and g.wave==0,"level begins at first set")
		var rounds: int=6 if g.mode.quick else level
		check(g.capacity==rounds,"opening rack for "+g.genre())
		check(g.track_chamber()==(not g.mode.quick and level>1),"track entry reward "+g.genre())
		if g.track_chamber():
			check(g.events.any(func(event): return event.get("audio")=="collect%d"%(rounds-1)),"new chamber plays its pitch")
		for i in g.set_count():
			check(g.modules==installed and g.capacity==rounds,"modules and ammo carry through sets")
			if level==Sim.SYNTH:
				check(g.xp_goal()==([6,24] if g.mode.quick else [8,20,24,28])[i],"opening XP progression "+mode)
			if level>Sim.SYNTH or i>0:
				for j in 19: g.hit(g.spawn(g.pos,"bug"),3,false)
				advance(g,1)
				check(g.state=="play" and g.xp==19,"19 defeats cannot clear a post-tutorial set "+mode)
			clear_with_orbs(g)
			if g.state=="play":
				check(g.wave==i+1 and g.capacity==rounds,"advance without adding a chamber")
				sequence.append("next")
			elif g.state=="intro":
				sequence.append("intro")
				advance(g,Sim.REWARD_TICKS)
			else:
				check(not g.relic and g.offers.size()==3,"available basic choices")
				if level>1: check((i+1)*2==g.set_count(),"midpoint upgrade")
				for key in g.offers:
					check(not g.catalog.mods[key].relic and g.tier(key)<Sim.MAX_TIER and g.offers.count(key)==1,"distinct eligible basic cards")
				sequence.append("upgrade")
				advance(g,Sim.PICK_DELAY)
				g.choose(0)
		check(g.boss!=null and g.modules==installed and g.capacity==rounds,"boss modules and rounds")
		sequence.append("boss")
		g.hit(g.boss,g.boss_health(),true)
		advance(g,1)
		check(g.state=="burst","boss collapse precedes splash")
		for i in Sim.HZ+1:
			if g.state!="burst": break
			advance(g,1)
		check(g.track_complete() and g.reward_left==0,"untimed track complete splash")
		check(g.completion_title()=="TRACK COMPLETE","boss defeat clears the track")
		g.choose(0)
		var frozen:=g.frame
		advance(g,9*Sim.BAR)
		check(g.track_complete() and g.level==level and g.frame==frozen,"wait indefinitely on the cleared track")
		g.resolve_completion()
		if level<6:
			check(g.state=="draft" and g.pick_delay==Sim.PICK_DELAY and g.relic and g.offers.size()==3,"post-boss draft")
			sequence.append("relic")
			advance(g,Sim.PICK_DELAY)
			g.choose(0)
			if level in [1,3,5]:
				check(g.state=="module" and g.choice_count()==3 and g.capacity==rounds,"weapon deal before next chamber")
				sequence.append("module")
				var clock:=g.song_frame
				advance(g,Sim.BAR)
				check(g.song_frame==clock+Sim.BAR and g.state=="module","synth continues during module choice")
				check(g.next_name()=="TRACK %02d"%(level+1),"weapon choice previews the next track number")
				var chip:=g.offers.find_custom(func(key): return key in g.catalog.modules)
				check(chip>=0 and g.offers[chip] not in installed,"at least one new chip")
				installed.append(g.offers[chip])
				g.choose(chip)
			check(g.state=="play" and g.level==level+1,"next level after rewards")
	var expected:=["upgrade","upgrade","boss"] if g.mode.quick else ["next","upgrade","next","upgrade","boss"]
	for level in range(2,7):
		expected.append("relic")
		if level in [2,4,6]: expected.append("module")
		if not g.mode.quick and level==2:
			expected.append_array(["next","upgrade","next","intro","boss"])
		else:
			expected.append_array(["upgrade","intro","boss"])
	check(g.build.size()==12 and g.max_hp==5+g.tier("armor"),"seven upgrades and five relics")
	check(sequence==expected and g.state=="win","complete reward sequence "+mode)
	g.modules.assign(["press"])
	g.start(mode,199)
	check(g.modules.is_empty() and g.level==1 and g.wave==0 and g.build.is_empty() and g.capacity==(6 if g.mode.quick else 1),"fresh restart")

func bot_runs(mode:="standard",measure:=false,pick:="pulse") -> void:
	var wins:=0
	var times: Array[Array]=[]
	var opening: Dictionary[String,Array]={}
	for level in Sim.GENRES: times.append([])
	# Each survival pilot gets the same ten runs with both blades in the first deal.
	var seeds:=range(5) if measure else [4,5,18,30,58,64,71,77,78,107]
	var runs:=seeds.size()
	for seed_id in runs:
		var g:=Sim.new()
		g.start(mode,seeds[seed_id])
		var opening_sets:=g.set_count()
		if measure: g.toggle_god_mode()
		var entered:=0
		var current_level:=1
		for tick in 300000:
			if g.track_complete():
				g.resolve_completion()
			elif g.state=="draft":
				var choice:=seed_id%g.offers.size()
				# Survival pilots favour health, dash uptime and damage. Keep
				# the pacing pilot's fixed card positions for comparisons.
				if not measure and not g.relic:
					for key in ["armor","tap","reset","heavy","lead"]:
						if key in g.offers:
							choice=g.offers.find(key)
							break
				g.choose(choice)
			elif g.state=="module" and g.pick_delay==0:
				if measure: g.choose(seed_id%3)
				elif pick!="pulse" and g.level==Sim.SYNTH: g.choose(g.offers.find(pick))
				else:
					var chips:=g.offers.filter(func(key): return key in g.catalog.modules)
					g.choose(g.offers.find(chips[seed_id%chips.size()]))
			# Include the boss and all transitions, picking cards as soon as allowed.
			if measure and (g.level!=current_level or g.state=="win"):
				times[current_level-1].append(float(tick-entered)/Sim.HZ)
				entered=tick
				current_level=g.level
			if g.state=="win" or g.state=="lost": break
			# The longer dash cooldown makes a blind rotation unsafe. Dodge
			# approaching bullets and keep shooting while the dash recharges.
			if g.cooldown<=0:
				for shot in g.bullets:
					if (shot.pos+shot.vel*.12).distance_to(g.pos+g.velocity*.12)<26:
						var dodge:=shot.vel.orthogonal().normalized()
						if dodge.dot(g.world_size*.5-g.pos)<0.: dodge=-dodge
						g.dash(g.pos+dodge*140.)
						break
			# Fire on eighth notes so the bot can earn beat bonuses.
			if g.song_frame%(Sim.QUARTER/2)==0:
				var near:=INF
				var reach:=Sim.Pulse.SABER_REACH if g.weapon=="saber" else Sim.Pulse.LANCE_REACH
				for m in g.mobs:
					if g.pos.distance_to(m.pos)<near:
						near=g.pos.distance_to(m.pos)
						g.aim=m.pos
				if g.boss and near>55: g.aim=g.boss.pos
				if g.trails.size()==g.capacity or (near<38 and g.cooldown<=0):
					var best:=INF
					for l in g.trails:
						var q:=l.nearest(g.pos)
						var d:=q.distance_to(g.pos)
						if d>1 and d<best:
							best=d
							g.aim=q
					g.dash()
				elif g.weapon!="pulse":
					if near<INF and g.aim.distance_to(g.pos)<=reach+(40. if g.boss else 12.): g.fire()
				elif near<INF:
					if "vinyl" in g.modules: g.aim+=g.pos.direction_to(g.aim)*20.
					elif "fork" in g.modules:
						var angle:=8. if "buckshot" in g.modules else 9.
						g.aim=g.pos+(g.aim-g.pos).rotated(deg_to_rad(angle))
					g.fire()
			var destination:=g.world_size*.5+Vector2.from_angle(tick/120.0*1.4)*Vector2(180,128)
			if g.boss: destination=Vector2(Sim.CENTER.x+265*sin(g.seconds*1.1),320+sin(g.seconds*2.5)*65)
			if g.boss and ("press" in g.modules or "buckshot" in g.modules):
				destination=g.boss.pos+Vector2(145*sin(g.seconds*2.),98.)
			if g.weapon!="pulse" and not g.mobs.is_empty():
				if g.boss:
					var reach:=84. if g.weapon=="saber" else 118.
					destination=g.boss.pos+Vector2(reach*sin(g.seconds*2.),reach)
				elif g.orbs.is_empty():
					var nearest:=g.mobs[0].pos
					for m in g.mobs:
						if g.pos.distance_squared_to(m.pos)<g.pos.distance_squared_to(nearest): nearest=m.pos
					destination=nearest+nearest.direction_to(g.pos)*66.
			var distance:=INF
			for orb in g.orbs:
				var d:=g.pos.distance_squared_to(orb.pos)
				if d<distance:
					distance=d
					destination=orb.pos
			# Steer out of contact while the dash is recharging. Factor in
			# closing speed so faster tracks get the same reaction window.
			if not measure and g.invulnerable<.10 and g.dash_left<=0.:
				for m in g.mobs:
					var gap:=g.pos-m.pos
					if gap.length()<m.radius+35. and gap.dot(g.velocity-m.vel)<0.:
						destination=g.pos+gap
						break
				for shot in g.bullets:
					var ahead:=shot.pos+shot.vel*.18
					if (g.pos+g.velocity*.18).distance_to(ahead)<24.:
						var sidestep:=shot.vel.orthogonal().normalized()
						if sidestep.dot(g.pos-shot.pos)<0.: sidestep=-sidestep
						destination=g.pos+sidestep*60.
						break
			# Read the same sweep and lane warnings as the player.
			if g.warning>=0. and absf(g.pos.y-g.warning)<50.:
				destination=g.pos+(Vector2.DOWN if g.warning<Sim.CENTER.y else Vector2.UP)
			for lane in g.encounter.lanes:
				if not lane.grow(10.).has_point(g.pos): continue
				var away:=g.pos-lane.get_center()
				if lane.size.x<lane.size.y:
					destination=g.pos+(Vector2.RIGHT if away.x>0 else Vector2.LEFT)
				else:
					destination=g.pos+(Vector2.DOWN if away.y>0 else Vector2.UP)
			# Evade the locked charge and the expanding ring in survival trials.
			# Keep the existing pacing route unchanged for timing comparisons.
			var e:=g.encounter
			if not measure and e.launch>=0 and not e.tracking(g):
				var path:=Geometry2D.get_closest_point_to_segment(g.pos,e.charge_start,e.charge_end)
				if g.pos.distance_to(path)<68.:
					var dodge:=e.charge_start.direction_to(e.charge_end).orthogonal()
					if dodge.dot(g.pos-path)<0.: dodge=-dodge
					if not Rect2(Vector2.ZERO,Sim.SIZE).grow(-18.).has_point(g.pos+dodge*72.): dodge=-dodge
					destination=g.pos+dodge*72.
			if not measure and e.wave_at>=0 and g.frame>=e.wave_at and g.cooldown<=0.:
				var gap:=g.pos.distance_to(e.wave_center)-e.wave_radius
				if absf(gap)<42.: g.dash(e.wave_center)
			g.moving=g.pos.direction_to(destination)
			advance(g,1)
			# The room clock stops at the final pickup. Sample once as the splash starts.
			if measure and g.level==Sim.SYNTH and not g.boss and g.state=="complete" and g.reward_left==Sim.SET_CLEAR_TICKS:
				var label:="Set %d (%d XP)"%[g.wave+1,g.xp_goal()]
				opening.get_or_add(label,[]).append(g.seconds)
		if measure: check(opening.size()==opening_sets,"timed every opening set")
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
			if level>0: check(seconds>=120 and seconds<=270,"level duration "+Sim.GENRES[level])
		var name:="Quick Start" if mode=="classic" else "Standard"
		print(name," median track seconds ",medians)
		for label in opening:
			var samples:=opening[label]
			check(samples.size()==runs,"one timing per run for "+label)
			if samples.size()!=runs: continue
			samples.sort()
			print("  %s median %.2f s"%[label,samples[runs/2]])
		return
	print(pick, " seeded runs: %d won out of 10"%wins)
	check(wins>0,"bot can win")

func rush_modes() -> void:
	var g:=Sim.new()
	for track in range(1,7):
		g.start_rush(track,["press"],4,82)
		check(g.boss!=null and g.level==track and g.test_run and g.mode.practice,"direct practice entry")
		check(g.modules==["press"] and g.capacity==4 and g.build.is_empty(),"custom practice loadout")
		g.hit(g.boss,g.boss_health(),false)
		advance(g,3*Sim.HZ)
		check(g.track_complete(),"practice waits for input")
		g.resolve_completion()
		check(g.state=="win","one boss ends practice")
		g.retry_boss()
		check(g.score==0 and g.kills==0 and g.boss.hp==g.boss_health(),"retry clears victory")
	for count in range(1,Sim.Pulse.LIMIT+1):
		var initial:=["vinyl","fork","rattle"].slice(0,count)
		g.start_rush(0,initial,6,83)
		check(g.modules==initial and g.capacity==3,"Full Rush equips chosen modules and keeps its starting ammo")
		for track in range(1,7):
			g.retry_boss()
			check(g.modules.slice(0,count)==initial and g.level==track,"starting modules survive each retry")
			g.skip_stage()
			if track==6: break
			advance(g,Sim.PICK_DELAY)
			g.choose(0)
			var offer:=track in Sim.MODULE_STOPS
			check(g.relic and (g.next_name()=="WEAPON CHOICE")==offer,"relic preview shows weapon choice")
			advance(g,Sim.PICK_DELAY)
			g.choose(0)
			check((g.state=="module")==offer,"Full Rush offers weapons when full")
			if offer:
				for key in g.offers: check(key not in g.modules,"no duplicate starting modules")
				advance(g,Sim.PICK_DELAY)
				var chip:=g.offers.find_custom(func(key): return key in g.catalog.modules)
				g.choose(maxi(0,chip))
		check(g.state=="win" and g.modules.size()==Sim.Pulse.LIMIT and g.build.size()==10,"custom Full Rush finishes within the socket limit")
	g.start_rush(0,[],1,83)
	check(g.mode.rush and not g.mode.practice and g.modules.is_empty() and g.test_run,"full rush defaults")
	for track in range(1,7):
		check(g.boss!=null and g.level==track and g.hp==g.max_hp,"boss to boss with full health")
		check(g.capacity==mini(6,track+2) and g.build.size()==(track-1)*2,"rush progression")
		var score_before:=g.score
		g.hit(g.spawn(Vector2(200,100),"bug"),5,true)
		g.hp=0
		advance(g,1)
		check(g.state=="lost","rush defeat")
		g.retry_boss()
		check(g.score==score_before and g.mobs.size()==1 and g.hp==g.max_hp and g.level==track,"retry restores checkpoint")
		g.hit(g.boss,g.boss_health(),true)
		advance(g,3*Sim.HZ)
		check(g.track_complete(),"rush waits for input")
		g.resolve_completion()
		if track==6: break
		for relic in [false,true]:
			check(g.state=="draft" and g.relic==relic,"rush draft order")
			check(g.offers.size()==3 and "pickup" not in g.offers and "sustain" not in g.offers,"rush cards have a use")
			advance(g,Sim.PICK_DELAY)
			g.choose(0)
		if track in Sim.MODULE_STOPS:
			check(g.state=="module","rush module choice")
			advance(g,Sim.PICK_DELAY)
			g.choose(1)
	check(g.state=="win" and g.kills==6 and g.build.size()==10,"full rush victory")
	g.start("standard",7)
	check(not g.mode.rush and not g.test_run and not g.boss and g.capacity==1,"back to campaign")

func opening_pattern(g: Sim) -> Array:
	var streams:=[g.rng.state,g.heal_rng.state,g.sound_rng.state]
	g.spawn_in=99.
	g.invulnerable=10.
	advance(g,Sim.BAR)
	check(streams==[g.rng.state,g.heal_rng.state,g.sound_rng.state],"boss decisions leave other random streams alone")
	var shots: Array[Vector2]=[]
	for shot in g.bullets: shots.append(shot.vel)
	return [g.boss.pos,shots]

func boss_variations() -> void:
	var g:=Sim.new()
	var health:=[64,88,104,120,135,151]
	for mode in ["standard","classic"]:
		g.start(mode,82)
		for level in range(1,7):
			g.level=level
			g.wave=g.set_count()
			g.start_room()
			var expected: int=([24,60,104,120,135,151] if mode=="standard" else health)[level-1]
			check(g.boss.hp==expected and g.boss_health()==expected,"campaign health "+g.headliner())
	for level in range(1,7):
		g.start_rush(level,[],6,82)
		check(g.boss.hp==health[level-1],"practice health "+g.headliner())
		var first:=opening_pattern(g)
		g.retry_boss()
		var retry:=opening_pattern(g)
		check(first!=retry,"retry varies the pattern "+g.headliner())
		g.start_rush(level,[],6,82)
		check(first==opening_pattern(g),"same seed replays opening "+g.headliner())
		g.retry_boss()
		check(retry==opening_pattern(g),"same seed replays retry "+g.headliner())
		g.start_rush(level,[],6,83)
		var other:=opening_pattern(g)
		check(first[0]!=other[0] and first[1]!=other[1],"path and shots vary by seed "+g.headliner())

func conductor_guard() -> void:
	var g:=Sim.new()
	g.start_rush(Sim.SYNTH,["buckshot"],6,12)
	var boss:=g.boss
	var hp:=boss.hp
	var origin:=boss.pos+Vector2.DOWN*80
	var fan:=Sim.Trail.new(origin,Vector2.UP,0,0,g.modules,true,true)
	g.strike(fan,false)
	g.strike(fan,true)
	check(is_equal_approx(boss.hp,hp-4.6) and not g.core_guarded(),"overlapping on-beat pellets hit once per shot and repeat")
	var press:=Sim.Trail.new(origin,Vector2.UP,1,0,["press"])
	g.strike(press,false)
	check(is_equal_approx(boss.hp,hp-6.275) and g.core_guarded(),"only the part of Press past six damage is reduced")
	g.strike(fan,true)
	check(is_equal_approx(boss.hp,hp-6.85),"repeats share the boss guard across rounds")
	check(g.events.count({"audio":"boss_guard"})==1,"one chord when the guard goes up, even across repeated hits")
	var bug:=g.spawn(origin+Vector2.RIGHT*60,"bug")
	g.strike(Sim.Trail.new(origin,Vector2.RIGHT,2,0,g.modules),false)
	check(bug.hp==0,"guard does not protect reinforcements")
	# Simulate a mid-bar campaign entry. The guard must be down before
	# the first repeat on the song downbeat, even during room second one.
	g.song_offset=Sim.BAR-2
	advance(g,1)
	check(g.core_guarded(),"guard lasts until the song bar ends")
	fan=Sim.Trail.new(boss.pos+Vector2.DOWN*80,Vector2.UP,0,0,g.modules,true,true)
	g.trails.append(fan)
	advance(g,1)
	check(not g.core_guarded() and is_equal_approx(boss.hp,hp-9.15),"downbeat repeat deals full damage")
	g.strike(fan,false)
	g.strike(fan,true)
	check(g.core_guarded(),"new bar counts downbeat damage")
	g.retry_boss()
	check(not g.core_guarded() and g.encounter.full_damage_left==6.,"retry restores a fresh boss")
	g.start_rush(Sim.TRANCE,[],6,12)
	for i in 8: g.strike(Sim.Trail.new(g.pos,g.boss.pos-g.pos,0,0),false)
	check(g.boss.hp==g.boss_health()-8 and not g.core_guarded(),"other bosses retain their damage rules")

func boss_phrases() -> void:
	# The attacks add no sounds of their own. The backing carries the first
	# five bosses, and The Maestro has only the rising warning.
	var g:=Sim.new()
	for level in range(1,7):
		g.start_rush(level,[],6,7)
		g.spawn_in=30.
		g.invulnerable=30.
		if level in [Sim.DUBSTEP,Sim.ORCHESTRA]: g.boss.hp=1
		var warnings:=0
		# Listen through Prism's first reunion and three full Conductor sweeps.
		for tick in 7*Sim.BAR+Sim.STEP:
			g.tick()
			if level==Sim.SYNTH:
				var warm:=g.frame%(2*Sim.BAR)>=2*Sim.BAR-Sim.WARNING_TICKS
				check((g.warning>=0)==warm,"red band matches the two beats of Warm")
			elif level==Sim.DARK_BREAKBEAT:
				var glow:=g.frame%Sim.BAR>=Sim.BAR-Sim.WARNING_TICKS
				check((g.encounter.lane_hit>g.frame)==glow,"lane warning matches the two beats of Glow")
			for event in g.events:
				var key: String=event.get("audio","")
				warnings+=int(key=="warn")
				check(not key.begins_with("boss_") or key=="boss_accent","no extra attack sound from "+g.headliner()+" "+key)
			g.events.clear()
		check((warnings>0)==(level==Sim.ORCHESTRA),"only The Maestro uses the rising warning")

func prism_cycle() -> void:
	var g:=Sim.new()
	for offset in [0,37]:
		g.start_rush(Sim.TRANCE,[],6,7)
		if offset:
			advance(g,offset)
			g.start_room(true)
		g.invulnerable=30.
		g.spawn_in=99.
		var e:=g.encounter
		var intro:=2*Sim.BAR+posmod(-offset,Sim.BAR)
		advance(g,intro-1)
		check(e.reflections.is_empty() and g.mobs.size()==1,"Prism starts alone")
		var hp:=g.boss.hp
		g.strike(Sim.Trail.new(g.pos,g.boss.pos-g.pos,0,0),false)
		check(g.boss.hp==hp-1 and g.boss.flash==Sim.PRISM_HIT_TIME,"solo hit starts the damage pulse")
		advance(g,1)
		check(g.song_frame%Sim.BAR==0 and e.separation==0.,"split begins together on a downbeat")
		var continuous:=true
		for tick in 5*Sim.BAR:
			continuous=continuous and g.boss.pos.distance_to(g.boss.old)<6. and e.reflections.size()==2
			if tick==Sim.BAR:
				check(e.separation==1. and g.mobs.size()==1,"only the real Prism can collide")
				g.boss.hp=g.boss_health()/2
				var decoy:=e.reflections[0]
				g.strike(Sim.Trail.new(decoy+Vector2.DOWN*80,Vector2.UP,0,0),false)
				check(g.boss.hp==g.boss_health()/2 and g.boss.flash<=0. and g.events.size()==1 and g.events[0].kind=="muzzle","reflections take no damage and give no hit feedback")
			if tick%Sim.QUARTER==0:
				hp=g.boss.hp
				g.strike(Sim.Trail.new(g.pos,g.boss.pos-g.pos,0,0),true)
				check(g.boss.hp==hp-1,"core takes loop hits through split, rage and merge")
				check(g.boss.flash==Sim.PRISM_HIT_TIME,"a loop hit retriggers the damage pulse")
			advance(g,1)
		check(continuous and e.reflections.is_empty() and e.separation==0.,"ten-second split merges without switching targets")
		advance(g,2*Sim.BAR-1)
		check(e.reflections.is_empty(),"solo interval after fusion")
		advance(g,1)
		check(e.reflections.size()==2,"split repeats on schedule")
		g.retry_boss()
		check(g.encounter.reflections.is_empty(),"retry clears reflections")

func signatures() -> void:
	var g:=Sim.new()
	g.start_rush(Sim.DARK_BREAKBEAT,[],6,7)
	advance(g,2*Sim.QUARTER)
	var e:=g.encounter
	check(not e.lanes.is_empty() and e.lane_hit==Sim.BAR,"two-beat grid warning")
	g.pos=e.lanes[0].get_center()
	g.pos.y=340
	advance(g,2*Sim.QUARTER-1)
	check(g.hp==5,"lanes safe during warning")
	advance(g,1)
	check(g.hp==4,"lane hits on beat")
	g.boss.hp=1
	advance(g,2*Sim.QUARTER)
	check(e.lanes[0].size.x==Sim.SIZE.x,"rage rotates lanes")
	g.start_rush(Sim.DUB_TECHNO,[],6,7)
	advance(g,2*Sim.QUARTER)
	e=g.encounter
	var first:=e.charge_end
	check(e.tracking(g) and e.teeth.is_empty(),"Shredder tracks before locking")
	g.pos=Vector2(610,330)
	advance(g,Sim.QUARTER)
	var target:=e.charge_end
	var teeth:=e.teeth.duplicate()
	check(not e.tracking(g) and target!=first and teeth.size()>=2,"lock on the final warning beat")
	g.pos=Vector2(80,330)
	advance(g,Sim.QUARTER+Sim.QUARTER/2)
	check(g.boss.pos.is_equal_approx(target) and e.launch==Sim.BAR and g.hp==5,"half-beat lunge respects the lock and can be dodged")
	g.pos=e.charge_start.lerp(target,.5)
	advance(g,1)
	check(g.hp==4,"burning trail damages after charge")
	g.pos=Vector2(80,330)
	advance(g,e.launch+Sim.SHRED_TICK-g.frame-1)
	check(e.teeth==teeth,"shot markers stay put until the riff")
	g.bullets.clear()
	advance(g,1)
	check(e.teeth.is_empty() and g.bullets.size()==2*teeth.size(),"each tooth fires a pair on the riff")
	for i in teeth.size():
		var a:=g.bullets[i*2]
		var b:=g.bullets[i*2+1]
		check(a.old==teeth[i] and b.old==teeth[i] and a.vel==-b.vel,"shots originate at their markers")
		check(absf(a.vel.normalized().dot(e.charge_start.direction_to(target)))<.001,"shots cross the charge path")
	g.boss.hp=1
	advance(g,2*Sim.QUARTER-Sim.SHRED_TICK)
	check(e.launch==2*Sim.BAR,"second charge in rage")
	advance(g,Sim.QUARTER)
	check(e.teeth.size()>=2 and is_equal_approx(e.teeth[0].distance_to(e.teeth[1]),64.),"tighter trail spacing in rage")
	g.retry_boss()
	check(g.encounter.teeth.is_empty() and g.encounter.launch<0,"retry clears pending crossfire")
	g.start_rush(Sim.DUBSTEP,[],6,7)
	g.boss.hp=1
	g.invulnerable=10.
	advance(g,10*Sim.QUARTER)
	e=g.encounter
	var pull:=e.pulling
	var distance:=g.pos.distance_to(e.wave_center)
	advance(g,42)
	check(e.wave_radius<e.RING_GAP,"no second ring before Murk's echo")
	advance(g,1)
	check(e.wave_radius>=e.RING_GAP,"second ring on tick 43 of the wave")
	advance(g,Sim.QUARTER-43)
	var change:=g.pos.distance_to(e.wave_center)-distance
	check(e.double_wave and e.wave_radius>0. and (change<0 if pull else change>0),"paired rings follow the warning")
	advance(g,5*Sim.QUARTER)
	check(e.pulling!=pull and e.wave_at==18*Sim.QUARTER,"next wave reverses direction")

func maestro_layers() -> void:
	var g:=Sim.new()
	g.start_rush(Sim.ORCHESTRA,[],6,7)
	g.invulnerable=15.
	g.spawn_in=99.
	var e:=g.encounter
	advance(g,2*Sim.QUARTER)
	check(e.reflections.size()==2 and not e.lanes.is_empty() and g.mobs.size()==1,"Maestro splits over the lanes with one vulnerable core")
	advance(g,Sim.QUARTER+Sim.QUARTER/2-1)
	g.bullets.clear()
	advance(g,1)
	check(g.bullets.size()==3 and g.bullets[1].old==e.reflections[0] and g.bullets[2].old==e.reflections[1],"reflections share the offbeat fan")
	advance(g,Sim.QUARTER/2)
	check(e.launch<0 and e.wave_at<0 and e.lane_hit==g.frame,"opening leaves room after the lane strike")
	advance(g,2*Sim.QUARTER)
	check(e.reflections.is_empty() and g.warning==g.pos.y,"Conductor sweep follows the split")
	g.boss.hp=g.boss_health()/2
	advance(g,6*Sim.QUARTER)
	check(e.lanes[0].size.x==Sim.SIZE.x and e.tracking(g) and e.wave_at<0,"rotated lanes lead into the second movement charge")
	advance(g,Sim.QUARTER)
	var locked:=e.charge_end
	g.pos=Vector2(90,300)
	advance(g,Sim.QUARTER)
	check(e.charge_end==locked and e.launch==g.frame and g.warning==g.pos.y,"charge stays locked as the sweep takes aim")
	var count:=e.teeth.size()
	advance(g,Sim.SHRED_TICK-1)
	g.bullets.clear()
	advance(g,1)
	check(count>0 and g.bullets.size()==2*count and e.teeth.is_empty() and g.warning>=0,"trail crossfire precedes the sweep")
	advance(g,2*Sim.QUARTER-Sim.SHRED_TICK)
	check(g.warning<0 and e.launch<0,"trail and sweep clear together")
	g.boss.hp=1
	advance(g,2*Sim.QUARTER)
	var pull:=e.pulling
	check(e.wave_at>g.frame and e.reflections.size()==2 and not e.lanes.is_empty(),"final movement layers wave, split and lanes")
	advance(g,2*Sim.QUARTER)
	check(e.wave_radius>0. and e.lane_hit==g.frame and e.tracking(g),"wave crosses the lane strike and dash warning")
	advance(g,5*Sim.QUARTER)
	check(e.pulling!=pull and e.wave_at==g.frame+Sim.WARNING_TICKS,"next phrase reverses the wave")
	g.retry_boss()
	check(g.encounter.wave_at<0 and g.encounter.reflections.is_empty() and g.warning<0 and g.bullets.is_empty(),"retry clears pending attacks")

func specialists() -> void:
	var health:=[[1,1,2,3],[1,1,2,3],[1,1,2,4],[1,1,3,4],[1,2,3,5],[2,2,4,6]]
	for mode in ["standard","classic"]:
		var g:=Sim.new()
		g.start(mode,7)
		for track in range(1,7):
			g.level=track
			g.start_room()
			var actual: Array[int]=[]
			for kind in ["bug","dart","gun","tank"]:
				var m:=g.spawn(Vector2(400,50),kind)
				actual.append(m.hp)
				g.hit(m,m.hp-1,false)
				check(m.hp==1 and g.orbs.is_empty(),"armour absorbs damage before the final hit")
				g.hit(m,1,true)
				check(g.orbs.size()==1,"one XP drop regardless of armour")
				g.orbs.clear()
			check(actual==health[track-1],"enemy health "+mode+" "+g.genre())
		for track in Sim.DEBUT:
			g.level=track
			g.start_room()
			advance(g,Sim.ARRIVAL_TICKS)
			check(g.mobs.size()==1 and g.mobs[0].kind==Sim.DEBUT[track],"solo debut "+g.genre())
			g.hit(g.mobs[0],10,false)
			check(g.orbs.size()==1,"specialist drops one note")
			for i in 60: g.spawn_random()
			advance(g,Sim.ARRIVAL_TICKS)
			var roles: Array[String]=[]
			for m in g.mobs:
				if m.hp>0 and m.kind not in Sim.HEALTH:
					check(m.kind not in roles and Sim.DEBUT.find_key(m.kind)<=track,"only unlocked, unique specialists")
					roles.append(m.kind)
			check(roles.size()<=2,"cap special roles")
	var g:=clean()
	var f:=g.spawn(Vector2(245,200),"flanker")
	advance(g,2*Sim.QUARTER)
	check(f.fire_at==Sim.BAR and f.pos.y!=200,"flanker circles and signals")
	var lock:=f.pos
	g.pos=Vector2(200,390)
	advance(g,2*Sim.QUARTER-1)
	check(f.pos==lock,"hold telegraph")
	advance(g,1)
	check(f.pos!=lock and f.vel.is_equal_approx(f.facing*630.),"launch on downbeat")
	for kit in [[],["rail"],["press"]]:
		g=clean()
		var guard:=g.spawn(Vector2(245,200),"shield")
		var ally:=g.spawn(Vector2(304,200),"bug")
		var trail:=Sim.Trail.new(g.pos,Vector2.RIGHT,0,0,kit)
		g.strike(trail,false)
		check(guard.hp==3 and ally.hp==1 and trail.impacts[0].x<trail.ends[0].x,"front shield protects both")
		g.strike(Sim.Trail.new(Vector2(245,40),Vector2.DOWN,0,0,kit),true)
		check(guard.hp<3,"flanking repeat bypasses shield")
		g.frame=3*Sim.QUARTER
		var hp:=guard.hp
		g.strike(trail,true)
		check(hp==0 or guard.hp<hp,"repeat sees open shield")
		if kit.is_empty():
			check(ally.hp==1 and trail.impacts[0].x==guard.pos.x,"Pulse stops at the exposed shield carrier")
		elif "press" in kit:
			check(hp==.5 and guard.hp<=0,"second Press finishes the exposed shield carrier")
			g.strike(trail,true)
			check(ally.hp==1 and trail.impacts==trail.ends and trail.ends[0].x==280,"Press stops short of a distant target")
		else: check(trail.impacts==trail.ends,"piercing beam continues to the edge")
	g=clean()
	var amp:=g.spawn(Vector2(530,240),"amp")
	var runner:=g.spawn(Vector2(610,200),"bug")
	var control:=g.spawn(Vector2(310,200),"bug")
	advance(g,1)
	check(g.boosted(runner) and not g.boosted(control) and runner.vel.length()>control.vel.length()*1.4,"local movement boost")
	g.hit(amp,2,false)
	check(not g.boosted(runner),"destroying amplifier interrupts boost")

func pattern_result(kit: Array, focus: bool) -> Array:
	var g:=clean()
	g.modules.assign(kit)
	g.focused=focus
	advance(g,30)
	var paths:=2 if "fork" in kit else 1
	var base:=2.5 if "press" in kit else 1.
	var width:=Sim.OFFBEAT_WIDTH+(3. if "rail" in kit else 0.)
	if "buckshot" in kit: paths*=3
	if "vinyl" in kit:
		g.aim=g.pos+Vector2.RIGHT*160.
		var center:=g.pos+Vector2.RIGHT*150. if "buckshot" in kit else g.aim
		# A stationary boss covers the spindle and the rim for the entire cycle.
		var target:=g.spawn(center,"boss")
		target.hp=100
		target.speed=0
		g.fire()
		var trail:=g.trails[0]
		var orbit:=trail.orbit
		var count:=paths*(3 if "rattle" in kit else 1)
		check(orbit.points.size()==count and g.trails.size()==1,"one groove per round "+str(kit))
		g.focused=not focus
		advance(g,200)
		var damage:=base+mini(count,4)-1
		var radius:=10. if "buckshot" in kit else (18. if "press" in kit else 14.)
		check(trail.radius==radius+width,"record size includes Rail "+str(kit))
		check(target.hp==100-damage,"disc damage budget per enemy "+str(kit))
		check(orbit.center==center and orbit.radius==(30. if focus else 40.),"orbit locks range and focus "+str(kit))
		advance(g,Sim.BAR)
		check(target.hp==100-2*damage,"repeated cuts on a centred boss "+str(kit))
		check(trail.orbit==orbit and orbit.points.size()==count,"repeats do not multiply records "+str(kit))
		return [orbit.points.duplicate(),trail.radius,g.velocity,g.recoil,target.hp]
	var close:=g.spawn(g.pos+Vector2(86,0),"tank")
	var far:=g.spawn(g.pos+Vector2(154,0),"tank")
	for target in [close,far]:
		target.hp=100
		target.speed=0
	g.fire()
	var l:=g.trails[0]
	var expected:=base+(1.5 if "rattle" in kit else 0.)
	check(l.radius==6.+width,"beam size includes Rail "+str(kit))
	check(l.ends.size()==paths and g.trails.size()==1,"one round with expected paths "+str(kit))
	var length:=150. if "buckshot" in kit else (180. if "press" in kit else 0.)
	if length>0.:
		for tip in l.ends: check(is_equal_approx(tip.distance_to(l.origin),length),"shortest limit "+str(kit))
	var result: Array=[l.ends.duplicate(),g.velocity,g.recoil]
	g.focused=not focus
	advance(g,200)
	check(l.bursts.is_empty() and close.hp==100-expected,"one hit per target per wave "+str(kit))
	if "rail" not in kit: check(far.hp==100,"front target shields rear target "+str(kit))
	elif "fork" not in kit or focus or "buckshot" in kit:
		check(far.hp<100,"rail reaches rear target "+str(kit))
	result.append([close.hp,far.hp])
	advance(g,Sim.BAR)
	check(close.hp==100-2*expected and l.ends==result[0],"repeat replays pattern "+str(kit))
	result.append([close.hp,far.hp])
	return result

func module_combinations() -> void:
	var g:=clean()
	var keys: Array=g.catalog.modules.keys()
	var counts:=[0,0,0,0]
	for bits in (1<<keys.size()):
		var kit: Array=[]
		for i in keys.size():
			if bits & (1<<i): kit.append(keys[i])
		if kit.size()>3: continue
		counts[kit.size()]+=1
		for focus in [false,true]:
			var result:=pattern_result(kit,focus)
			kit.reverse()
			check(pattern_result(kit,focus)==result,"order-independent modules "+str(kit))
	check(counts==[1,6,15,20],"all Pulse builds covered")
	print("Pulse combinations (base, singles, pairs, triples): ",counts)

# With a round loaded, every other pitch must still be able to take a module.
func aim_module() -> void:
	var g:=clean()
	g.capacity=4
	for i in 3:
		g.fire()
		advance(g,30)
	check(g.next_slot()==3 and g.sound_slot()==3,"a loaded round is the default sound target")
	g.select_chamber(1)
	check(g.sound_slot()==1 and g.next_slot()==3,"aim a module at a looping pitch without changing the next shot")
	g.fire()
	g.trails.remove_at(0)
	check(g.sound_slot()==1 and g.next_slot()==0,"the target survives a shot and a reclaim")
	g.sound_drops.append(Sim.SoundDrop.new(g.pos,g.frame,"Swell"))
	g.tick()
	check(g.sound_modules=={1:"Swell"} and g.sound_slot()==0,"one pickup spends the target")
	g.select_chamber(2)
	g.select_chamber(0)
	check(g.sound_slot()==0,"a loaded pitch replaces a looping target")
	g.select_chamber(2)
	g.sound_drops.append(Sim.SoundDrop.new(g.pos+Vector2(300,0),g.frame-Sim.SOUND_LIFETIME,"Slide"))
	g.tick()
	check(g.sound_drops.is_empty() and g.sound_slot()==0,"an expired diamond clears the target")
	g.select_chamber(2)
	g.start_room()
	check(g.sound_slot()==g.next_slot(),"a new set clears the target")

func chamber_play() -> void:
	var g:=clean("standard")
	check(g.period()==16 and g.capacity==1 and g.xp_goal()==8,"one round, four beats and a short first set")
	g.select_chamber(2)
	check(g.next_slot()==0,"locked pitches cannot be selected")
	var chips:=["fork","buckshot","rattle"]
	for i in chips.size():
		var key: String=chips[i]
		g.level=Sim.MODULE_STOPS[i]
		g.capacity=g.level
		check(g.has_module_reward(),"weapon deal after each eligible boss")
		g.draft_modules()
		for chip in g.modules: check(chip not in g.offers,"no duplicate chip offered")
		g.offers[0]=key
		var count:=g.modules.size()
		g.choose(0)
		check(g.modules.size()==count and g.state=="module","choice delay protects current stack")
		advance(g,Sim.PICK_DELAY)
		g.choose(0)
		check(g.modules.size()==count+1 and g.modules.back()==key,"a new chip joins the weapon")
		g.select_chamber(g.capacity-1)
		g.aim=g.pos+Vector2.RIGHT*200
		g.fire()
		var trail:=g.trails[0]
		check(trail.ends.size()==(2 if count==0 else 6) and trail.pattern.waves==(3 if count==2 else 1),"newest chamber inherits all modules")
	g.level=Sim.DUBSTEP
	g.draft_modules()
	check(g.offers==["saber","lance"],"full sockets allow only replacement weapons")
	g=clean()
	g.modules.assign(["fork","buckshot","rattle"])
	g.select_chamber(2)
	g.fire()
	g.select_chamber(2)
	check(g.next_slot()==3,"deployed pitch is unavailable")
	g.select_chamber(1)
	g.fire()
	check(g.trails.size()==1 and g.next_slot()==1,"changing pitch preserves the cooldown")
	for i in 5:
		advance(g,30)
		g.fire()
	check(g.trails.size()==6 and g.next_slot()==-1,"all six pitches can be deployed")
	for i in g.trails.size():
		var trail:=g.trails[i]
		check(trail.slot==[2,1,3,4,5,0][i],"automatic rotation skips deployed pitches")
		check(trail.ends.size()==6 and trail.pattern.waves==3,"each pitch has both fans and all waves")
	advance(g,Sim.BAR+30)
	for i in g.trails.size():
		check(g.trails[i].last_strike==Sim.BAR+30*i,"each pitch repeats on its own timing")
	g.pos=g.trails[0].origin
	g.dash_contact()
	g.select_chamber(2)
	check(g.charged() and g.next_slot()==2,"reclaimed pitch can be selected on beat")
	g.aim=g.pos+Vector2.LEFT*200
	g.fire()
	check(g.trails.back().ends.size()==6 and g.trails.back().pattern.waves==3 and not g.charged(),"reclaim preserves the stack and uses one charge")
	g.start_rush(1,["fork","vinyl","buckshot"],1,21)
	g.fire()
	check(g.trails[0].orbit.points.size()==6 and g.trails[0].pattern.counter,"a single practice round combines all three chips")

func offbeat_shots() -> void:
	var g:=clean()
	g.build.assign(["drop"])
	var nearby:=g.spawn(g.pos+Vector2.UP*116.,"tank")
	g.projectile_at(g.pos+Vector2.DOWN*123.,Vector2.ZERO)
	g.projectile_at(g.pos+Vector2.DOWN*124.,Vector2.ZERO)
	g.fire()
	check(is_equal_approx(nearby.hp,1.7) and g.bullets.size()==1,"Bass Drop deals 1.3 damage and clears bullets out to 123.5 units")
	g=clean()
	g.build.assign(["drop"])
	advance(g,24)
	var edge:=g.spawn(g.pos+Vector2(200,22),"bug")
	edge.speed=0
	g.fire()
	var trail:=g.trails[0]
	check(trail.offbeat and trail.beat==2 and g.offbeats==1 and g.perfects==0,"early offbeat snaps to the eighth")
	check(g.events.has({"audio":"offbeat"}) and not g.events.has({"audio":"drop"}),"offbeat has its own cue without Bass Drop")
	check(edge.hp==0 and trail.radius==Sim.BASE_RADIUS+Sim.OFFBEAT_WIDTH,"offbeat catches the edge immediately")
	edge=g.spawn(edge.pos,"bug")
	edge.speed=0
	g.recoil=0.
	g.aim=g.pos+Vector2.UP*100
	g.fire()
	check(not g.trails[1].offbeat and g.offbeats==1,"one bonus per eighth")
	advance(g,Sim.BAR+5)
	check(edge.hp==1 and trail.last_strike==24,"no early repeat")
	g.tick()
	check(edge.hp==0 and trail.radius==Sim.BASE_RADIUS+Sim.OFFBEAT_WIDTH,"wider repeat catches the edge on the next bar")
	for offset in [-100,0,100]:
		g=clean()
		g.offset_ms=offset
		advance(g,30+roundi(offset*Sim.HZ*.001)+7)
		g.fire()
		check(g.offbeats==1 and g.trails[0].beat==2,"late offbeat respects calibration")
	g=clean()
	advance(g,22)
	check(g.offbeat_tick()==-1,"outside the sixty millisecond offbeat window")
	advance(g,8)
	g.fire(false)
	check(g.offbeats==0 and not g.trails[0].offbeat and g.attempts==0,"Latch cannot earn an offbeat")
	g=clean("standard")
	advance(g,30)
	g.fire()
	check(g.offbeats==1,"Standard scores offbeats from the first bar")

func rhythm_inputs() -> void:
	# Manual taps at every possible start phase still empty the rack immediately.
	for phase in Sim.QUARTER:
		var g:=clean("loop4")
		advance(g,Sim.BAR+phase)
		for i in 6:
			if i: advance(g,14)
			g.fire()
		check(g.attempts==6 and g.perfects+g.offbeats<=1,"rapid Pulse only accents the first shot")
	var g:=clean()
	for i in 6:
		if i: advance(g,Sim.QUARTER/2)
		g.fire()
	check(g.perfects==3 and g.offbeats==3,"a deliberate eighth-note phrase accents every shot")
	for i in 4:
		g=clean("standard")
		advance(g,i*Sim.QUARTER)
		var tank:=g.spawn(g.pos+Vector2(130,0),"tank")
		g.fire()
		check(is_equal_approx(tank.hp,.7-1.3*(i%2)),"only kicks two and four expose the tank")
	# Use the same eighth for a shot and a reversal. Both bonuses are independent.
	g=clean()
	g.moving=Vector2.UP
	advance(g,30)
	g.fire()
	g.moving=Vector2.DOWN
	g.tick()
	check(g.offbeats==1 and g.reverse_until==31+Sim.STEP,"offbeat reversal and wide shot coexist")
	advance(g,3) # Let recoil settle.
	check(is_equal_approx(g.velocity.y,g.run_speed()*1.20),"offbeat reversal raises speed by 20 percent")
	advance(g,25)
	g.moving=Vector2.RIGHT
	g.tick()
	check(g.velocity==Vector2.RIGHT*g.run_speed() and g.snap_until==0,"a regular kick redirects without downbeat boost")
	g.dash()
	check(g.cooldown==.75,"turn spends the movement bonus on this kick")
	g=clean()
	g.moving=Vector2.UP
	advance(g,29)
	g.moving=Vector2.DOWN
	g.tick()
	check(g.movement_beat==30 and g.reverse_until==30+Sim.STEP,"a reversal claims the eighth")
	advance(g,29)
	g.moving=Vector2.LEFT
	g.tick()
	check(g.movement_beat==60 and g.velocity==Vector2.LEFT*g.run_speed(),"the next kick still grants a turn")
	g=clean()
	advance(g,Sim.QUARTER)
	g.dash()
	check(g.cooldown==.3 and not g.breakbeat,"any kick shortens recovery")
	advance(g,36)
	g.dash()
	check(g.cooldown==.75,"mashing on recovery misses the next kick")
	g=clean()
	equip(g,"reset",5)
	advance(g,15)
	g.dash()
	check(is_equal_approx(g.cooldown,.45),"Rewind still reduces an ordinary dash")

func pluck_trails() -> void:
	# The first thing to try with one round. Include actual recoil and turn timing.
	for kit in [[],["press"],["fork"],["fork","buckshot"]]:
		var g:=clean("standard")
		g.modules.assign(kit)
		g.fire()
		var l:=g.trails[0]
		var tank:=g.spawn(l.origin+Vector2(94,0),"tank")
		tank.speed=0.
		g.moving=Vector2.UP
		advance(g,30)
		check(l.cleared and g.plucks==0,"leave a lit trail before playing it")
		g.moving=Vector2.DOWN
		for i in 40:
			g.tick()
			if g.plucks: break
		check(g.plucks==1 and l.plucked and g.reclaims==0 and g.next_slot()==-1,"steer back through "+str(kit))
		check(g.loops==1 and tank.hp<=0,"pluck on two breaks the tank core")
		if kit.is_empty(): check(is_equal_approx(tank.hp,-.9),"a plucked kick deals 2.6 plus 1.3 for the open core")
		var notes:=g.events.filter(func(e): return e.get("kind")=="muzzle")
		check(notes.size()==1 and notes[0].data.pluck and notes[0].data.slot==l.slot and notes[0].data.echo,"original pitch and echo")
		check(l.last_strike==0 and not g.pluck_available(l,120),"one extra strike per lap")
		g.moving=Vector2.ZERO
		advance(g,Sim.BAR-g.frame)
		check(l.last_strike==Sim.BAR and not l.plucked,"scheduled repeat stays put and rearms")
		check(not g.pluck_available(l,Sim.BAR) and g.pluck_available(l,Sim.BAR+Sim.QUARTER),"no doubling the scheduled note")

	var g:=clean()
	g.offset_ms=100
	advance(g,12)
	g.fire()
	var l:=g.trails[0]
	advance(g,45)
	g.moving=Vector2.DOWN
	g.pos=l.origin+Vector2(80,-21)
	advance(g,10)
	check(g.plucks==1 and g.last_pluck==60,"calibrated crossing")
	g=clean()
	g.fire(false)
	g.moving=Vector2.UP
	advance(g,30)
	g.moving=Vector2.DOWN
	advance(g,40)
	check(g.plucks==0,"Latch does not light a trail")

	g=clean()
	for slot in 2:
		g.trails.append(Sim.Trail.new(g.pos+Vector2(-40,30),Vector2.RIGHT,slot,0,[],true))
	g.moving=Vector2.DOWN
	advance(g,22)
	check(g.plucks==0,"a crossing between notes leaves the pattern alone")
	advance(g,8)
	g.moving=Vector2.UP
	advance(g,5)
	# Reapproach both trails on the same kick.
	g.pos=Vector2(100,270)
	advance(g,30)
	check(g.plucks==1 and g.trails[0].plucked and not g.trails[1].plucked,"one crossing per kick, oldest first")
	g.dash(Vector2(100,310))
	advance(g,8)
	check(g.plucks==1 and g.reclaims==2,"dash retrieves both notes without replaying either")

	# An early return to an offbeat Rattle must not eat its last wave or shift the loop.
	g=clean()
	g.modules.assign(["rattle"])
	advance(g,30)
	var dummy:=g.spawn(g.pos+Vector2.RIGHT*170,"gun")
	dummy.speed=0.
	dummy.hp=20.
	g.fire()
	l=g.trails[0]
	g.pos=l.origin+Vector2(50,-48)
	g.moving=Vector2.DOWN
	advance(g,25)
	check(g.plucks==1 and l.bursts.size()==2,"overlapping Rattle strikes")
	advance(g,5)
	check(l.bursts.size()==1 and l.bursts[0].echo,"original tail completes before pluck tail")
	advance(g,30)
	check(is_equal_approx(dummy.hp,20.-2.5-3.25),"only the plucked burst gains 30 percent across all three waves")
	advance(g,Sim.BAR-60)
	check(l.last_strike==Sim.BAR+30 and l.bursts.size()==1,"regular offbeat repeat after pluck")

	for blade in ["saber","lance"]:
		g=clean()
		g.weapon=blade
		g.fire()
		g.moving=Vector2.UP
		advance(g,30)
		g.projectile_at(g.trails[0].origin+Vector2(65,0),Vector2.ZERO)
		g.moving=Vector2.DOWN
		advance(g,30)
		check(g.plucks==1 and g.bullets.size()==1,"plucking a blade cannot parry "+blade)

	g=clean()
	g.modules.assign(["vinyl","fork"])
	g.aim=g.pos+Vector2(147,0)
	g.fire()
	l=g.trails[0]
	g.moving=Vector2.RIGHT
	advance(g,65)
	check(g.plucks==1 and l.record_strike.echo and l.orbit.elapsed==65 and l.orbit.points.size()==2,"cross the groove without restarting or adding records")
	g.start_rush(1,[],1,12)
	g.plucks=1
	g.last_pluck=0
	g.retry_boss()
	check(g.plucks==0 and g.last_pluck==-1,"retry restores the counter and clears the previous beat")

func repeat_timing(opening:="classic", beats:=4) -> void:
	for doubled in [false,true]:
		var g:=clean(opening)
		if doubled: g.build.append("double")
		# A calibrated early click must not double-fire on its own kick.
		g.offset_ms=-100
		advance(g,38)
		g.fire()
		var trail:=g.trails[0]
		var interval:=beats*Sim.QUARTER/(2 if doubled else 1)
		check(trail.synced and trail.beat==4,"early input on first kick")
		advance(g,22+interval-1)
		check(trail.last_strike==38,"no duplicate on the nearest kick")
		for n in range(1,5):
			g.tick()
			check(trail.last_strike==Sim.QUARTER+n*interval,"repeat stays locked to its beat")
			var muzzles:=g.events.filter(func(e): return e.get("kind")=="muzzle")
			check(muzzles.size()==1 and muzzles[0].data.extra==(doubled and n%2==1),"alternate Double Time accent")
			advance(g,interval-1)

func loop_playtests() -> void:
	repeat_timing("loop2",2)
	repeat_timing("loop4",4)
	# Place six chamber pitches on distinct sixteenths, then listen for
	# exactly one copy of the phrase in the next bar.
	var g:=clean("loop4")
	var notes:=[0,3,4,8,10,12]
	var heard: Array[int]=[]
	for tick in 2*Sim.BAR:
		if tick%Sim.STEP==0 and tick/Sim.STEP in notes: g.fire()
		for event in g.events:
			if event.get("kind")!="muzzle" or not event.data.echo: continue
			heard.append(event.data.slot)
			check(tick==Sim.BAR+notes[event.data.slot]*Sim.STEP,"four-beat repeat preserves placement")
		g.events.clear()
		g.tick()
	check(heard==[0,1,2,3,4,5],"six independent pitches repeat once per bar")
	check(g.perfects==3 and g.trails.size()==6,"a sixteenth before beat two preserves the pattern but spends its accent")
	check(g.empty_rack_ticks==300 and g.combat_ticks==480,"time empty counts only fully deployed ticks")
	g.state="paused"
	advance(g,Sim.BAR)
	check(g.empty_rack_ticks==300 and g.combat_ticks==480,"pause excludes time and freezes loops")
	g.state="play"
	g.pos=g.trails[0].origin
	g.dash_contact()
	check(g.reclaims>0 and g.charged(),"full-bar reclaim still charges on the kick")
	advance(g,Sim.BAR)
	check(g.empty_rack_ticks==300,"reclaim ends empty time")
	clear_with_orbs(g)
	check(g.combat_ticks==721,"set splash excluded from combat time")
	advance(g,Sim.PICK_DELAY)
	g.choose(0)
	check(g.wave==1 and g.period()==16 and g.test_run,"loop length survives set rewards")
	g.start("classic",21)
	check(g.period()==16 and g.trails.size()==2 and not g.test_run and g.combat_ticks==0,"Quick Start returns to its normal opening")

	g=clean("loop4")
	g.modules.assign(["vinyl"])
	g.fire()
	var orbit:=g.trails[0].orbit
	advance(g,orbit.arrival+Sim.BAR/4)
	check(orbit.points[0].is_equal_approx(orbit.center+Vector2.UP*40.),"Vinyl takes a full bar per lap")

func vinyl_orbits() -> void:
	var g:=clean()
	g.modules.assign(["vinyl"])
	g.aim=Vector2(400,200)
	var lane:=g.spawn(Vector2(210,200),"tank")
	var rim:=g.spawn(g.aim+Vector2.RIGHT*40,"tank")
	for m in [lane,rim]:
		m.hp=20
		m.speed=0
	g.fire()
	var l:=g.trails[0]
	var o:=l.orbit
	advance(g,o.arrival+Sim.QUARTER)
	check(lane.hp==20 and rim.hp==20,"only the moving rim cuts, not the launch line or empty groove")
	check(o.points[0].is_equal_approx(o.center+Vector2.UP*40.),"quarter turn after one beat")
	advance(g,Sim.QUARTER)
	check(is_equal_approx(rim.hp,17.7),"synced disc hits a target on the far rim once")
	var saved:=o.points.duplicate()
	g.state="paused"
	advance(g,Sim.BAR)
	check(o.points==saved,"pause freezes the orbit")
	g.state="play"
	advance(g,Sim.BAR)
	check(o.points[0].is_equal_approx(saved[0]) and is_equal_approx(rim.hp,15.4),"four beats per revolution and one hit per cycle")
	g.pos=lane.pos
	g.dash_contact()
	check(g.reclaims==0,"empty launch path cannot recall a record")
	g.pos=o.center
	g.dash(o.center+Vector2.UP*100)
	advance(g,12)
	check(g.trails.is_empty() and g.reclaims==1,"dash across the groove returns one round")
	advance(g,Sim.BAR)
	check(is_equal_approx(rim.hp,15.4),"reclaim cancels future orbital damage")

	for module in ["fork","buckshot"]:
		g=clean()
		g.modules.assign(["vinyl",module])
		g.aim=Vector2(250,200)
		rim=g.spawn(g.aim+Vector2.RIGHT*40,"tank")
		rim.hp=20
		rim.speed=0
		g.fire()
		var cuts:=0
		var last:=-Sim.QUARTER
		for tick in Sim.BAR:
			var before:=rim.hp
			advance(g,1)
			if rim.hp==before: continue
			check(tick-last>=Sim.QUARTER,"space cuts on the rim "+module)
			check(is_equal_approx(before-rim.hp,2.3 if cuts==0 else 1.),"only first cut earns beat damage "+module)
			last=tick
			cuts+=1
		check(cuts==(2 if module=="fork" else 3),"distinct records cut on each pass "+module)

	g=clean()
	g.modules.assign(["vinyl","fork","rattle"])
	g.aim=Vector2(400,200)
	g.fire()
	o=g.trails[0].orbit
	advance(g,o.arrival+15)
	check(o.points.size()==6 and o.signs[0]==-o.signs[1],"Fork counter-rotates two groups of three")
	check(is_equal_approx(o.points[0].distance_to(o.points[2]),sqrt(3.)*o.radius),"Rattle records stay equally spaced")
	advance(g,Sim.QUARTER-g.frame)
	g.pos=o.center+Vector2.UP*o.radius
	g.dash_contact()
	check(g.charged() and g.trails.is_empty() and g.reclaims==1,"one timed groove crossing recalls all six discs")

	g=clean()
	g.modules.assign(["vinyl","press"])
	g.fire()
	l=g.trails[0]
	check(l.orbit.center==Vector2(280,200) and l.radius==18.,"Press limits placement and enlarges the record")
	advance(g,l.orbit.arrival+120)
	check(l.orbit.points[0].is_equal_approx(l.orbit.center+Vector2.UP*40.),"Press halves orbit speed")
	g=clean()
	g.aim=Vector2(-20,0)
	g.modules.assign(["vinyl"])
	g.fire()
	check(g.trails[0].orbit.center==Vector2(45,45),"keep the groove inside arena walls")

	for rail in [false,true]:
		g=clean()
		g.modules.assign(["vinyl","rail"] if rail else ["vinyl"])
		g.aim=Vector2(400,200)
		var upper:=g.spawn(g.aim+Vector2.UP*21.,"tank")
		var lower:=g.spawn(g.aim+Vector2.DOWN*21.,"tank")
		upper.speed=0
		lower.speed=0
		g.fire()
		advance(g,g.trails[0].orbit.arrival)
		check(is_equal_approx(upper.hp,.7) and is_equal_approx(lower.hp,.7 if rail else 3.),"Rail cuts all simultaneous contacts")

	# A late calibrated shot still refreshes on the grid without resetting motion.
	g=clean()
	g.world_size=Sim.OPEN_SIZE
	g.offset_ms=100
	g.build.append("double")
	equip(g,"heavy",4)
	g.modules.assign(["rattle","vinyl","rail"])
	advance(g,82)
	g.aim=Vector2(1080,200)
	var tank:=g.spawn(g.aim,"boss")
	tank.speed=0
	tank.hp=20
	g.fire()
	l=g.trails[0]
	advance(g,27)
	check(tank.hp==20,"record travels before it opens")
	advance(g,1)
	check(is_equal_approx(tank.hp,17.7),"overlapping records spend the beat bonus once on arrival")
	advance(g,70)
	check(l.last_strike==180 and l.orbit.elapsed==98,"Double Time refresh keeps the orbit moving")
	check(l.radius==25.,"Overdrive adds eight units to a Rail disc")
	advance(g,19)
	check(is_equal_approx(tank.hp,15.7),"a repeat cannot bypass the spacing between cuts")
	advance(g,1)
	check(is_equal_approx(tank.hp,12.4),"first cut of a repeat carries Overdrive and the beat bonus")
	advance(g,60)
	check(is_equal_approx(tank.hp,10.4),"Double Time spaces the two follow-up cuts an eighth apart")
	advance(g,90)
	check(l.orbit.points[0].is_equal_approx(g.aim+Vector2.LEFT*40.),"Double Time completes a lap every two beats")

	g=clean()
	g.modules.assign(["vinyl","rail"])
	g.build.assign(["cross","gravity"])
	g.aim=Vector2(400,200)
	g.fire()
	g.aim=Vector2(474,200)
	g.recoil=0
	g.fire(false)
	var pulled:=g.spawn(Vector2(400,128),"tank")
	pulled.speed=0
	pulled.hp=100
	g.attract(pulled,g.pulling_trails())
	check(pulled.pos.y>128,"Gravity pulls toward the nearest groove")
	advance(g,Sim.BAR)
	var blasts:=0
	for i in Sim.BAR:
		g.tick()
		blasts+=g.events.count({"audio":"cross"})
		g.events.clear()
	check(blasts==2,"Crossfire triggers once per repeating round at intersecting grooves")

func module_timing() -> void:
	# A one-tick overrun here used to drop every other eighth-note shot.
	for kit in [[],["buckshot"],["press"],["rattle"],["press","rattle","buckshot"]]:
		var sim:=clean()
		sim.modules.assign(kit)
		var ticks:=14 if kit.is_empty() else (18 if kit==["buckshot"] else 30)
		sim.fire()
		advance(sim,ticks-1)
		sim.fire()
		check(sim.trails.size()==1,"respect trigger delay "+str(kit))
		advance(sim,1)
		sim.fire()
		check(sim.trails.size()==2,"fire at exact delay "+str(kit))
	var g:=clean()
	g.modules.assign(["press","buckshot","rattle"])
	g.build.append("double")
	equip(g,"lead",4)
	equip(g,"heavy",4)
	g.charged_until=1.
	var tank:=g.spawn(Vector2(180,200),"tank")
	tank.hp=40
	tank.speed=0
	g.fire()
	check(is_equal_approx(tank.hp,33.9) and not g.charged(),"Buckshot preserves Press, beat, Lead In and charge")
	advance(g,Sim.STEP-1)
	check(is_equal_approx(tank.hp,33.9),"wait one sixteenth")
	advance(g,1)
	check(is_equal_approx(tank.hp,33.15),"second wave is unboosted")
	advance(g,Sim.STEP)
	check(is_equal_approx(tank.hp,32.4),"last wave is unboosted")
	advance(g,2*Sim.QUARTER-2*Sim.STEP)
	check(is_equal_approx(tank.hp,27.6),"Double Time inherits beat and Overdrive once")
	advance(g,2*Sim.STEP)
	check(is_equal_approx(tank.hp,26.1),"Double Time replays both follow-ups")
	g=clean()
	g.modules.assign(["vinyl","rail","rattle"])
	equip(g,"heavy",4)
	g.aim=Vector2(155,200)
	var guard:=g.spawn(Vector2(230,200),"shield")
	guard.speed=0
	g.fire()
	g.strike(g.trails[0],true)
	advance(g,60)
	check(guard.hp==3,"shield blocks wide piercing discs and their follow-ups")
	g.shield=null
	advance(g,60)
	check(guard.hp<3,"same groove reaches an unguarded target")
	g=clean()
	g.modules.assign(["rattle","vinyl","rail"])
	g.build.assign(["arc","tap"])
	g.hp=1
	var victim:=g.spawn(Vector2(190,200),"tank")
	var neighbour:=g.spawn(Vector2(190,310),"tank")
	victim.hp=30
	neighbour.hp=30
	for m in g.mobs: m.speed=0
	var rolls:=RandomNumberGenerator.new()
	rolls.state=g.heal_rng.state
	for slot in 2:
		var disc:=Sim.Trail.new(g.pos,victim.pos-g.pos,slot,0,g.modules,false,true)
		g.trails.append(disc)
		g.strike(disc,false)
		rolls.randi_range(1,1000)
	advance(g,g.trails[0].orbit.arrival+2*Sim.QUARTER)
	check(victim.hp==24 and neighbour.hp==28 and g.heal_rng.state==rolls.state,"interleaved waves share Tap and Relay per strike")
	g=clean()
	g.build.assign(["cross","spread"])
	g.modules.assign(["fork","buckshot","rattle"])
	var other:=Sim.Trail.new(Vector2(195,85),Vector2.DOWN,1,7,g.modules)
	var burst:=Sim.Trail.new(g.pos,Vector2.RIGHT,0,0,g.modules)
	g.trails.assign([burst,other])
	g.strike(burst,true)
	for i in 30: g.tick()
	var crossings:=0
	var beams:=0
	for event in g.events:
		if event.get("audio")=="cross": crossings+=1
		if event.get("kind")=="beam": beams+=1
	check(crossings==1 and beams==2,"one Crossfire per pair and one Fracture per repeat")

func odd_time() -> void:
	var g:=Sim.new()
	g.start("odd",17)
	g.spawn_in=99
	g.god_mode=true
	check(g.bar_length==Sim.SEVEN and g.test_run and g.capacity==6,"odd set opens in 7/8")
	var kicks: Array[int]=[]
	var accents: Array[int]=[]
	for i in 360:
		g.tick()
		for event in g.events:
			var key: String=event.get("audio","")
			if key=="kick" or (key.begins_with("beat") and int(key.get_slice("_",2))%4==0):
				kicks.append(g.frame)
			if key=="one": accents.append(g.frame)
		g.events.clear()
		if g.frame==Sim.ARRIVAL_TICKS:
			check(g.shifter!=null and g.next_bar_length()==Sim.FIVE and g.bar_length==Sim.SEVEN,"shifter queues 5/8")
		if g.frame==180:
			check(not g.on_beat(g.nearest_beat()),"no fourth kick in 2+2+3")
		if g.frame==204:
			g.aim=g.pos+Vector2.RIGHT
			g.fire()
			check(g.perfects==1 and g.last_perfect==210 and g.trails[0].beat==14,"early downbeat shot targets actual boundary")
		if g.frame==210:
			check(g.bar_tick()==0 and g.bar_length==Sim.FIVE and g.on_downbeat(),"switch on bar line")
		if g.frame==224:
			g.hit(g.shifter,10,false)
			check(g.bar_length==Sim.FIVE and g.next_bar_length()==Sim.SEVEN,"shifter kill leaves current bar intact")
		if g.frame==330:
			check(g.trails[0].last_strike==204 and not g.on_beat(g.nearest_beat()),"no early repeat on a long group")
	check(kicks==[1,60,120,210,270,360] and accents==[1,210,360],"synth and bar accents follow 2+2+3 then 2+3")
	check(g.bar_length==Sim.SEVEN and g.bar_tick()==0,"7/8 restored after one short bar")
	g.pos+=Vector2.DOWN*55 # Dash away from the lane so we can check its next repeat.
	g.dash(g.pos+Vector2.DOWN*90)
	check(g.movement_beat==360 and g.breakbeat,"Breakbeat on the one after 5/8")
	g.state="paused"
	advance(g,100)
	check(g.frame==360 and g.bar_tick()==0,"pause freezes odd bar")
	g.state="play"
	advance(g,90)
	check(g.trails[0].last_strike==450,"two-second loop crosses odd bars")
	advance(g,30)
	g.trails.clear()
	g.trails.append(Sim.Trail.new(g.pos,Vector2.UP,0,0))
	g.dash_contact()
	check(is_equal_approx(g.charged_until,570.*Sim.DT+Sim.BEAT_WINDOW),"crossing on the long group charges through next downbeat")
	g.offset_ms=100
	advance(g,90)
	check(not g.on_downbeat(),"beat calibration delays feedback")
	advance(g,12)
	check(g.on_downbeat(),"calibrated window on odd bar")
	g.trails.append(Sim.Trail.new(g.pos,Vector2.UP,0,0))
	g.dash_contact()
	check(g.charged() and g.events.has({"audio":"accent"}),"crossing on one sounds the charge")
	clear_with_orbs(g)
	check(g.state=="win","one set completes odd time")
	g.start("classic",22)
	check(not g.mode.odd_time and g.bar_length==Sim.BAR and g.shifter==null,"new run restores common time")
	g=clean()
	advance(g,Sim.QUARTER)
	g.fire()
	check(g.perfects==1 and g.events.has({"audio":"accent"}),"ordinary kick confirms the shot bonus")
	advance(g,3*Sim.QUARTER)
	g.fire()
	check(g.last_perfect==Sim.BAR and g.events.has({"audio":"accent"}),"4/4 downbeat feedback")

func core() -> void:
	rhythm_inputs()
	pluck_trails()
	chamber_play()
	offbeat_shots()
	odd_time()
	loop_playtests()
	module_combinations()
	module_timing()
	vinyl_orbits()
	repeat_timing()
	arrivals()
	enemy_audio()
	rush_modes()
	boss_variations()
	conductor_guard()
	boss_phrases()
	prism_cycle()
	signatures()
	maestro_layers()
	specialists()
	pickups()
	sound_pickups()
	sound_modules()
	spawn_rates()
	synth_ramp()
	pacing()
	god_mode()
	music()
	intermission_music()
	pursuit()
	gun_rhythm()
	tracks()
	tiered_rewards()
	late_draft()
	upgrades()
	cursor_dash()
	skip_stage()
	movement()
	downbeat_movement()
	knockback()
	beat_reclaim()
	pulse_hits()
	melee()
	weapon_rewards()
	weapon_pool()
	opening_drafts()
	mechanics()
	var expected:=schedule(60)
	for fps in [24,30,75,90,120,144,165,200,240,360,500,1000]:
		check(schedule(fps)==expected,"schedule %d"%fps)
	print("Frame-pacing comparison 24–1000 Hz: ",expected)
	full_run("standard")
	full_run("classic")

# Each part stands alone, so tools/linux.py can run them side by side:
#   godot --headless --script tests/run.gd -- --part=saber
# With no arguments, run everything except the pacing measurements.
func _initialize() -> void:
	var parts:={
		"core":core,
		"pulse":bot_runs,
		"saber":bot_runs.bind("standard",false,"saber"),
		"lance":bot_runs.bind("standard",false,"lance"),
		"pace-standard":bot_runs.bind("standard",true),
		"pace-classic":bot_runs.bind("classic",true)
	}
	var chosen: Array=[]
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--part="): chosen.append(arg.trim_prefix("--part="))
	if chosen.is_empty(): chosen=["core","pulse","saber","lance"]
	for part in chosen:
		check(parts.has(part),"unknown part "+part)
		if parts.has(part): parts[part].call()
	finish("Combat")
