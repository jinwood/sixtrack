extends Node
## Stage the scenes for --capture=FOLDER and save each as a PNG. Drives the real
## controller, so the screenshots use the same input, effects and drawing code.
const Controller=preload("res://src/controller.gd")
const Sim=preload("res://src/simulation.gd")
var view: Controller
var game: Sim
var folder:=""

func moment(key: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder+"/"+key+".png")

func set_clear(splash: String="") -> void:
	game.xp=game.xp_goal()-1
	game.orbs.append(Sim.XPOrb.new(game.pos,game.frame))
	game.tick()
	view.consume()
	if splash!="":
		for i in Sim.QUARTER: game.tick()
		await moment(splash)
	for i in game.reward_left: game.tick()
	view.consume()

func run(controller: Controller, path: String) -> void:
	view=controller
	game=view.game
	folder=path
	view.muted=true
	await moment("reference")
	view.view_rng.seed=67
	view.rig.rand.seed=79
	game.mobs.clear()
	game.events.clear()
	for pair in [[110,115],[213,185],[275,320],[671,318],[690,100],[537,204],[585,330],[57,298],[245,82],[445,87],[303,183]]:
		game.spawn(Vector2(pair[0],pair[1]),"bug")
	game.spawn(Vector2(181,271),"gun")
	game.spawn(Vector2(634,187),"tank")
	game.spawn(Vector2(476,289),"dart")
	game.trails.clear()
	game.trails.append(Sim.Trail.new(Vector2(99,317),Vector2(1,-.38),0,2,[],true))
	game.trails.append(Sim.Trail.new(Vector2(362,86),Vector2(.32,1),1,5))
	game.trails.append(Sim.Trail.new(Vector2(701,303),Vector2(-.62,-1),2,10))
	game.trails.append(Sim.Trail.new(Vector2(117,92),Vector2(1,.44),3,11))
	game.aim=Vector2(575,200)
	game.modules.clear()
	game.frame=1198
	game.step=79
	game.strike(game.trails[0],true)
	game.fire()
	view.consume()
	for i in 8: game.tick()
	view.consume()
	view.now+=.092
	await moment("impact")
	view.rig.simple=true
	await moment("reduced")
	view.rig.simple=false
	for i in 16: game.tick()
	view.consume()
	view.now+=.118
	await moment("after")
	game.xp=2
	game.orbs.append(Sim.XPOrb.new(Vector2(184,231),game.frame-5*Sim.HZ))
	game.orbs.append(Sim.XPOrb.new(Vector2(531,116),game.frame-2*Sim.HZ))
	await moment("xp")
	game.xp=0
	game.dash()
	for i in 13:
		game.tick()
		view.consume()
		view.now+=Sim.DT
	await moment("rush")
	view.reset_effects()
	game.trails.clear()
	game.mobs.clear()
	game.orbs.clear()
	game.pos=Vector2(255,231)
	game.old=game.pos
	game.aim=Vector2(530,231)
	game.level=Sim.TRANCE
	game.modules.assign(["vinyl","fork","rail"])
	game.select_chamber(0)
	game.recoil=0.
	game.dash_left=0.
	for pair in [[389,273],[534,300],[588,163],[507,119],[356,131]]:
		game.spawn(Vector2(pair[0],pair[1]),"bug")
	game.fire()
	view.consume()
	for i in 60:
		game.tick()
		view.consume()
		view.now+=Sim.DT
	await moment("vinyl")
	view.reset_effects()
	game.start("standard",7)
	game.build.assign(["heavy","stride"])
	game.wave=game.set_count()
	game.start_room()
	for i in 410:
		game.tick()
		game.events.clear()
	await moment("boss")
	game.boss.hp=game.boss_health()/2-1
	for i in 61:
		game.tick()
		game.events.clear()
	await moment("rage")
	game.hit(game.boss,game.boss.hp,true)
	game.tick()
	view.consume()
	for i in 28: game.tick()
	view.now+=28.*Sim.DT
	await moment("collapse")
	while game.state=="burst": game.tick()
	view.consume()
	for i in Sim.QUARTER: game.tick()
	await moment("complete")
	view.action("continue")
	for i in Sim.PICK_DELAY: game.tick()
	await moment("relic")
	view.action("pick0")
	for i in Sim.PICK_DELAY: game.tick()
	await moment("module_1")
	view.action("pick1")
	await moment("next_level")
	for i in Sim.QUARTER: game.tick()
	await moment("chamber")
	for level in range(Sim.SYNTH,Sim.ORCHESTRA+1):
		view.reset_effects()
		game.level=level
		game.modules.assign(["fork","rail","vinyl"].slice(0,level/2))
		game.wave=game.set_count()
		game.start_room()
		game.invulnerable=5.
		for i in 328:
			game.tick()
			game.events.clear()
		for j in 4:
			game.spawn(Vector2(121+j*182,240+j%2*42),["bug","tank","gun","dart"][j])
		game.aim=Vector2(641,134)
		await moment("track_%d"%level)
		if level in [Sim.DARK_BREAKBEAT,Sim.DUBSTEP]:
			game.hit(game.boss,game.boss_health(),true)
			game.tick()
			while game.state=="burst": game.tick()
			view.action("continue")
			for i in Sim.PICK_DELAY: game.tick()
			view.consume()
			view.action("pick0")
			for i in Sim.PICK_DELAY: game.tick()
			await moment("module_%d"%level)
			view.action("pick2")
	game.hit(game.boss,game.boss_health(),true)
	for i in Sim.HZ+Sim.QUARTER: game.tick()
	view.consume()
	await moment("complete_final")
	view.reset_effects()
	game.start("standard",9)
	for i in Sim.ARRIVAL_TICKS: game.tick()
	await moment("opening")
	await set_clear("xp_complete")
	view.reset_effects()
	view.consume()
	await set_clear("xp_complete_upgrade")
	await moment("locked")
	for i in Sim.PICK_DELAY: game.tick()
	await moment("draft")
	view.reset_effects()
	game.level=Sim.ORCHESTRA
	game.wave=0
	game.capacity=Sim.MAX_ROUNDS
	game.build.assign(["auto","armor","arc","heavy","magnet","double","stride","cut","gravity","nova","drop"])
	game.max_hp=7
	game.hp=7
	game.start_room()
	await set_clear()
	for i in Sim.PICK_DELAY: game.tick()
	await moment("final_draft")
	view.action("pick0")
	game.toggle_god_mode()
	await moment("god_mode")
	game.toggle_god_mode()
	await moment("crescendo")
	game.xp=game.xp_goal()-12
	for i in 40:
		game.moving=Vector2.RIGHT if i<30 else Vector2.UP
		game.tick()
		view.track_motion()
		view.consume()
	await moment("corner")
	await set_clear("xp_complete_intro")
	await moment("intro")
	view.reset_effects()
	game.start("classic",7)
	game.trails[0].flash=.125
	for screen in ["play","home","paused","guide"]:
		if screen=="paused":
			game.start("classic",7)
			game.build.assign(["heavy","stride","double","auto","drop","armor","cut","gravity","nova","arc","reach","magnet"])
			game.modules.assign(["fork","vinyl","rail"])
			game.sound_modules.assign({0:"Swell",1:"Ratchet",3:"Slide",5:"Chord"})
			game.state="paused"
		else: game.state=screen
		await moment(screen)
	for screen in ["lost","win"]:
		game.state=screen
		await moment(screen)
	view.preview_track(Sim.DARK_BREAKBEAT)
	for i in 90: game.tick()
	await moment("soundcheck")
	game.start("classic",7)
	for cards in [["bore","stable","lead"],["reach","reset","pickup"],["sustain","tap","slow"],["heavy","battery","auto"],["stride","cut","armor"],["drop","arc","nova"],["cross","gravity","double"],["spread","arc","gravity"]]:
		game.wave=game.set_count() if game.catalog.mods[cards[0]].relic else 0
		game.start_room()
		game.state="draft"
		game.offers.assign(cards)
		game.relic=game.catalog.mods[cards[0]].relic
		view.pointer=Vector2(430,260)
		view.now+=.18
		await moment("draft_"+cards[0])
	game.start("classic",7)
	game.build.assign(["heavy","spread","double","battery","stable","bore","lead"])
	game.modules.assign(["fork","buckshot","rattle"])
	game.trails.clear()
	game.aim=game.pos+Vector2.RIGHT*260
	for i in 6:
		var origin:=Vector2(120+103*i,90+240*(i%2))
		var trail:=Sim.Trail.new(origin,origin.direction_to(game.pos),i,i*2,game.modules)
		game.trails.append(trail)
		game.projectile_at(origin.lerp(game.pos,.65),Vector2.DOWN*100.)
	game.sound_modules.assign({0:"Swell",2:"Slide",4:"Chord"})
	game.sound_drops.append(Sim.SoundDrop.new(Vector2(470,205),game.frame,"Ratchet"))
	game.strike(game.trails[2],true)
	view.consume()
	await moment("stacked")
	view.rig.simple=true
	await moment("stacked_reduced")
	view.rig.simple=false
	view.reset_effects()
	game.start("classic",7)
	game.trails.clear()
	game.modules.clear()
	game.sound_modules.assign({0:"Swell",1:"Ratchet",2:"Slide",3:"Chord"})
	for i in 5:
		var blade:=Sim.Trail.new(Vector2(130+155*i,200),Vector2.RIGHT,i,i*2,[],false,false,game.world_size,"saber")
		blade.repeats=2
		game.trails.append(blade)
	for trail in game.trails: game.strike(trail,true)
	view.consume()
	await moment("saber_modules")
	view.reset_effects()
	view.action("rush_menu")
	await moment("rush_menu")
	for track in range(Sim.TRANCE,Sim.ORCHESTRA+1):
		game.start_rush(track,[],6,7)
		game.invulnerable=12.
		game.boss.hp=game.boss_health()/4
		for tick in [0,3*Sim.BAR,205,270,560,1010][track-1]:
			game.tick()
			game.events.clear()
		await moment("rush_%d"%track)
	game.start("standard",7)
	game.level=Sim.DUB_TECHNO
	game.start_room()
	game.spawn_in=99.
	game.spawn(Vector2(572,98),"tank")
	game.spawn(Vector2(725,173),"bug")
	for i in 40: game.tick()
	await moment("amplifier")
	game.level=Sim.DARK_BREAKBEAT
	game.start_room()
	game.spawn(Vector2(155,132),"flanker")
	game.spawn(Vector2(732,210),"tank")
	for i in 145: game.tick()
	await moment("specialists")
	view.rig.simple=true
	await moment("specialists_reduced")
	# A single round, its playable crossing and the exposed tank core.
	view.reset_effects()
	game.start("standard",7)
	game.incoming.clear()
	game.aim=game.pos+Vector2.RIGHT*230.
	game.fire()
	game.spawn(game.pos+Vector2.RIGHT*160.,"tank")
	for i in 68:
		game.moving=Vector2.UP if i<36 else Vector2.DOWN
		game.tick()
		view.track_motion()
		view.consume()
		view.now+=Sim.DT
		if i==6: await moment("kick_reduced")
		if i==49: await moment("pluck_ready_reduced")
	view.rig.simple=false
	await moment("pluck")
	view.shutdown()
