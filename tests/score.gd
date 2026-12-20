extends SceneTree
## Exercise the actual mixer with the Dummy driver and a temporary save folder.
const Main=preload("res://src/main.gd")
var failures:=0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures+=1
		printerr("FAIL: ",label)

func _initialize() -> void:
	call_deferred("verify")

func check_menu(scene: Main, capture: AudioEffectCapture) -> void:
	scene.action("home") # The headless driver never draws the first title frame.
	var menu:=scene.score.menu
	# Wait for mixer time. Scene loading can consume the entire first game timer.
	capture.clear_buffer()
	var deadline:=Time.get_ticks_msec()+2000
	while capture.get_frames_available()<.35*AudioServer.get_mix_rate() and Time.get_ticks_msec()<deadline:
		await process_frame
	check(menu.playing and menu.stream.loop,"title starts its own loop")
	var peak:=0.
	for sample in capture.get_buffer(capture.get_frames_available()):
		peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
	print("Title mixer peak %.4f"%peak)
	check(peak>.01 and peak<.2,"audible menu music with headroom")
	var position:=menu.get_playback_position()
	for key in ["guide","home","rush_menu","home","playtests","home"]:
		scene.action(key)
		check(menu.playing and menu.get_playback_position()>=position,"continue the menu phrase in "+key)
	scene.action("mute")
	check(not menu.playing,"mute stops the title")
	scene.action("mute")
	check(menu.playing,"unmute restores the title")
	scene.action("start")
	check(not menu.playing,"starting play leaves the menu loop behind")

func check_boss(scene: Main, capture: AudioEffectCapture) -> void:
	var g:=scene.game
	var score:=scene.score
	scene.action("boss1")
	# Simulate a mid-bar pick in the second half of the song.
	g.frame=4*g.BAR+3*g.STEP
	g.start_room(true)
	await create_timer(.12).timeout
	var mix:=score.parts[0]
	check(mix.playing and mix.stream.resource_path.ends_with("conductor.ogg"),"Conductor plays the combined Synth and bass loop")
	check(mix.stream.loop and absf(mix.stream.get_length()-16.)<.002,"mix follows the eight-bar cycle")
	check(is_equal_approx(mix.volume_db,-3.) and not score.cue.playing,"match the normal Synth playback level")
	for part in score.parts.slice(1): check(not part.playing,"only one stream plays the Conductor music")
	check(absf(mix.get_playback_position()-g.song_seconds)<.15,"loop picks up the ongoing phrase")
	scene.action("pause")
	check(mix.stream_paused,"pause holds the Conductor mix")
	scene.action("pause")
	scene.action("retry")
	await create_timer(.2).timeout
	check(mix.playing and not mix.stream_paused and mix.get_playback_position()<.4,"retry restarts the whole mix")
	scene.action("mute")
	check(mix.volume_linear<.001,"mute silences the entire loop")
	scene.action("mute")
	g.boss.hp=1
	await create_timer(.65).timeout
	check(is_equal_approx(mix.volume_db,-3.) and not score.cue.playing,"keep the same balance at low health")
	g.hit(g.boss,1,true)
	await create_timer(.1).timeout
	check(g.state=="burst" and not mix.playing and score.cue.stream.resource_path.ends_with("boss_out.ogg"),"the record stop cuts the mix")
	scene.action("boss5")
	var accent:=score.cue.stream
	check(not score.menu.playing and score.cue.playing and accent.resource_path.ends_with("boss_accent.ogg"),"later bosses keep the low accent")
	g.invulnerable=10.
	await create_timer(3.75).timeout
	g.boss.hp=1
	capture.clear_buffer()
	await create_timer(.55).timeout
	var peak:=0.
	for sample in capture.get_buffer(capture.get_frames_available()):
		peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
	print("Boss mixer peak %.4f"%peak)
	check(peak>.01 and peak<1. and score.cue.playing and score.cue.stream==accent and score.cue.volume_db==0.,"rage lifts the same note without clipping")
	for phrase in 4:
		g.song_offset=phrase*2*g.BAR-g.frame
		score.boss_cue("boss_accent",g)
		check(is_equal_approx(score.cue.pitch_scale,pow(2.,[0,0,3,-2][phrase]/12.)),"accent follows the eight-bar harmony")
	g.hit(g.boss,1,true)
	await create_timer(.23).timeout
	check(g.state=="burst" and score.cue.playing and score.cue.stream.resource_path.ends_with("boss_out.ogg"),"play the brake on defeat")
	check(score.cue.pitch_scale==1.,"victory phrase resets the accent pitch")
	for part in score.parts: check(part.volume_linear<.001,"drop combat layers for the break")
	await create_timer(1.15).timeout
	check(g.track_complete() and score.level==g.DUBSTEP,"completion keeps the current track")
	check(score.parts[0].volume_linear>.3 and score.parts[0].volume_linear<.4,"quiet bass returns")
	for part in score.parts.slice(1): check(part.volume_linear<.001,"strip the higher parts")
	scene.action("mute")
	check(not score.cue.playing and score.parts[0].volume_linear<.001,"mute stops the release and bass")
	scene.action("mute")
	await create_timer(.5).timeout
	check(score.parts[0].volume_linear>.3,"unmute restores the bass while combat is frozen")
	scene.key_press(KEY_ENTER)
	check(g.state=="win" and score.level==g.DUBSTEP,"preserve the outro through practice results")
	scene.action("home")
	check(score.menu.playing and score.level==0,"return to the title loop")

func check_weapons(scene: Main, capture: AudioEffectCapture) -> void:
	var bank:=scene.timbre
	var g:=scene.game
	scene.set_process(false)
	scene.set_physics_process(false)
	g.start("classic",41)
	scene.score.follow(g,false)
	g.trails.clear()
	g.mobs.clear()
	g.incoming.clear()
	g.events.clear()
	g.build.assign(["spread","heavy","double","arc","cross","bore","stable","battery","lead","auto"])
	bank.prepare(g.build)
	var layer:=bank.layer(0,g.build,true,true,false,false)
	check(layer.stereo and layer==bank.layer(0,g.build,true,true,false,false),"reuse stacked stereo repeat")
	check(layer.data!=bank.layer(0,g.build,true,false,false,false).data,"Double Time alternates")
	check(layer.data!=bank.layer(1,g.build,true,true,false,false).data,"preserve chamber pitch")
	check(bank.layer(0,["heavy","spread"],false,false,false,false)==null,"repeat effects leave initial shot alone")
	for key in ["stable","auto","battery","bore","lead"]:
		check(bank.layer(0,[key],false,false,key=="lead",key=="battery")!=null,key+" adds a firing layer")
	for key in bank.CUES:
		var pcm: PackedByteArray=bank.cache[key].data
		check(pcm.count(0)<pcm.size() and pcm.decode_s16(0)==0 and pcm.decode_s16(pcm.size()-2)==0,"audible cue with clean endpoints "+key)
	var count:=bank.cache.size()
	capture.clear_buffer()
	g.step=8
	for slot in 6:
		var trail:=scene.Sim.Trail.new(g.pos,Vector2.RIGHT,slot,0,["fork","buckshot","rattle"],false,false,g.world_size)
		g.trails.append(trail)
		g.strike(trail,true)
	scene.consume()
	await create_timer(.35).timeout
	var peak:=0.
	for sample in capture.get_buffer(capture.get_frames_available()):
		peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
	print("Six stacked repeats mixer peak %.4f"%peak)
	check(peak>.01 and peak<1.,"unclipped six chamber mix")
	for stack in [{"Delay":1},{"Chorus":1},{"Reverb":1},{"Delay":1000,"Chorus":1000,"Reverb":1000}]:
		bank.stop()
		capture.clear_buffer()
		for trail in g.trails:
			g.sound_modules[trail.slot]=stack
			g.strike(trail,true)
		scene.consume()
		await create_timer(.52).timeout
		peak=0.
		for sample in capture.get_buffer(capture.get_frames_available()):
			peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
		print("Six stacked repeats with %s mixer peak %.4f"%[stack,peak])
		check(peak>.01 and peak<1.,"unclipped six chamber mix with "+str(stack))
	check(bank.cache.size()==count,"cached voices remain available")
	# Hovering must never audition a reward or consume simulation state.
	scene.reset_effects()
	g.build.clear()
	g.draft(true)
	g.offers.assign(["double","spread","arc"])
	g.pick_delay=0
	var seed_before:=g.rng.state
	var clock:=g.song_frame
	scene.buttons.assign([{"key":"pick0","rect":Rect2(0,0,10,10)},{"key":"pick1","rect":Rect2(10,0,10,10)}])
	var start:=bank.cursor
	for point in [Vector2(5,5),Vector2(15,5)]:
		scene.pointer=point
		for i in 60: scene._process(.1)
	check(bank.cursor==start,"hover leaves weapon audio silent")
	check(g.build.is_empty() and g.song_frame==clock and g.rng.state==seed_before and g.trails.size()==6,"hover leaves run untouched")
	scene.action("home")
	scene.set_process(true)
	scene.set_physics_process(true)
	await create_timer(.3).timeout

func check_weapon_pitch(scene: Main) -> void:
	var g:=scene.game
	var bank:=scene.timbre
	scene.action("odd")
	g.events.clear()
	g.modules.assign(["rattle"])
	g.build.assign(["bore","heavy"])
	bank.prepare(g.build)
	g.xp=g.xp_goal()/2
	var start:=bank.cursor
	for slot in 6:
		var trail:=scene.Sim.Trail.new(g.pos,Vector2.RIGHT,slot,0,g.chamber_modules(slot))
		g.trails.append(trail)
		g.strike(trail,false)
	scene.consume()
	for slot in 6:
		var shot:=bank.players[(start+slot*2)%bank.VOICES]
		var layer:=bank.players[(start+slot*2+1)%bank.VOICES]
		check(shot.stream==scene.music["shot%d00"%slot],"retain original chamber sample %d"%slot)
		check(shot.pitch_scale==1. and layer.pitch_scale==1.,"XP leaves chamber and layer at their original pitches")
	g.xp=g.xp_goal()-1
	start=bank.cursor
	g.strike(g.trails[3],true)
	for i in g.STEP: g.advance_strike(g.trails[3])
	scene.consume()
	for i in 3:
		var voice:=bank.players[(start+i)%bank.VOICES]
		check(voice.pitch_scale==1.,"repeat, layer and Rattle keep their original pitches near full XP")
		if i!=1: check(voice.stream==scene.music.shot301,"repeat keeps chamber four")
	g.modules.assign(["fork","rail","vinyl"])
	g.build.clear()
	g.trails.clear()
	for slot in [0,2,5]:
		var trail:=scene.Sim.Trail.new(g.pos,Vector2.RIGHT,slot,0,g.chamber_modules(slot))
		g.trails.append(trail)
		for echo in [false,true]:
			start=bank.cursor
			g.strike(trail,echo)
			scene.consume()
			check(bank.players[start].stream==scene.music["shot%d0%d"%[slot,int(echo)]],"stack retains base pitch")
			for i in g.modules.size():
				var voice: AudioStreamWAV=bank.cache[g.modules[i]+str(slot)]
				check(bank.players[(start+i+1)%bank.VOICES].stream==voice,"all module voices follow the selected pitch")
	g.modules.assign(["buckshot","press"])
	start=bank.cursor
	g.strike(scene.Sim.Trail.new(g.pos,Vector2.UP,4,0,g.modules),true)
	scene.consume()
	check(bank.players[start].stream==scene.music.shot421 and bank.players[(start+1)%bank.VOICES].stream==scene.music.shot411,"Press and Buckshot keep both samples")
	scene.action("again")
	check(g.odd_time and g.xp==0,"replay restarts Odd Time")
	scene.action("home")
	scene.reset_effects()

func check_sound_modules(scene: Main, capture: AudioEffectCapture) -> void:
	var g:=scene.game
	var bank:=scene.timbre
	scene.set_physics_process(false)
	g.start("loop4",31)
	scene.score.follow(g,false)
	g.events.clear()
	g.select_chamber(3)
	# A plain mono shot only gains stereo width from the selected processor.
	var bus:=AudioServer.get_bus_index("Pulse 4")
	for key in scene.Sim.SOUND_MODULES:
		g.sound_modules.clear()
		g.sound_drops.append(scene.Sim.SoundDrop.new(g.pos,g.frame,key))
		g.collect_sounds()
		var start:=bank.cursor
		scene.consume()
		check(bank.players[start].bus=="Pulse 4","installation chime previews "+key)
		for i in 3:
			check(AudioServer.is_bus_effect_enabled(bus,i)==(scene.Sim.SOUND_MODULES.keys()[i]==key),"only the collected effect is enabled")
		bank.stop()
		await create_timer(.08).timeout
		capture.clear_buffer()
		start=bank.cursor
		g.strike(scene.Sim.Trail.new(g.pos,Vector2.RIGHT,3,0),false)
		scene.consume()
		var player:=bank.players[start]
		check(player.stream==scene.music.shot300 and player.bus=="Pulse 4" and player.pitch_scale==1.,"process the original voice through "+key)
		await create_timer(.5).timeout
		var width:=0.
		for sample in capture.get_buffer(capture.get_frames_available()):
			width=maxf(width,absf(sample.x-sample.y))
		print("%s stereo difference %.4f"%[key,width])
		check(width>.002 and width<1.,"audible stereo effect from "+key)
		bank.stop()
	g.build.assign(["bore","heavy"])
	g.sound_modules.clear()
	for pass_index in 2:
		for key in scene.Sim.SOUND_MODULES:
			g.sound_drops.append(scene.Sim.SoundDrop.new(g.pos,g.frame,key))
		g.collect_sounds()
		var cursor:=bank.cursor
		scene.consume()
		check(bank.cursor==(cursor+1)%bank.VOICES,"overlapping pickups preview the new stack once")
		check(AudioServer.get_bus_effect_count(bus)==3,"duplicate pickups reuse processors")
		for i in 3: check(AudioServer.is_bus_effect_enabled(bus,i),"all three effects layer together")
		var delay: AudioEffectDelay=AudioServer.get_bus_effect(bus,0)
		var chorus: AudioEffectChorus=AudioServer.get_bus_effect(bus,1)
		var reverb: AudioEffectReverb=AudioServer.get_bus_effect(bus,2)
		check(delay.feedback_active==(pass_index==1),"extra Delay adds feedback")
		check((chorus.get_voice_depth_ms(0)>2.)==(pass_index==1),"extra Chorus deepens modulation")
		check((reverb.room_size>.68)==(pass_index==1),"extra Reverb lengthens the tail")
	g.sound_modules[0]={"Delay":1}
	g.strike(scene.Sim.Trail.new(g.pos,Vector2.RIGHT,0,0),true)
	scene.consume()
	var other:=AudioServer.get_bus_index("Pulse 1")
	check(not AudioServer.get_bus_effect(other,0).feedback_active and AudioServer.get_bus_effect(bus,0).feedback_active,"chambers keep independent Delay counts")
	check(not AudioServer.is_bus_effect_enabled(other,1) and AudioServer.is_bus_effect_enabled(bus,1),"Chorus stays on the selected pitch")
	for echo in [false,true]:
		var trail:=scene.Sim.Trail.new(g.pos,Vector2.RIGHT,3,0,["press","buckshot","rattle"])
		var start:=bank.cursor
		g.strike(trail,echo)
		for i in scene.Sim.STEP*2: g.advance_strike(trail)
		scene.consume()
		check(bank.cursor==(start+5)%bank.VOICES,"sound modules preserve the entire stack")
		for i in 5:
			check(bank.players[(start+i)%bank.VOICES].bus=="Pulse 4","base, upgrade, Buckshot and both Rattle tails share processing")
		bank.cursor=start
		g.strike(scene.Sim.Trail.new(g.pos,Vector2.RIGHT,2,0),echo)
		scene.consume()
		check(bank.players[start].bus=="Master","reused players leave the neighbouring chamber dry")
	await create_timer(.08).timeout
	scene.action("mute")
	capture.clear_buffer()
	await create_timer(.42).timeout
	# Allow the final fade buffer in mixer time, independent of the frame scheduler.
	var samples:=capture.get_buffer(capture.get_frames_available())
	check(samples.size()>.28*AudioServer.get_mix_rate(),"capture extends past both delay taps")
	check(AudioServer.is_bus_mute(bus) and AudioServer.is_bus_mute(other),"mute silences both active chains")
	var tail:=0.
	for i in range(roundi(.06*AudioServer.get_mix_rate()),samples.size()):
		tail=maxf(tail,samples[i].length())
	check(tail<.0001,"mute clears pending echoes")
	scene.action("mute")
	scene.action("home")
	scene.set_physics_process(true)

func check_enemy_mix(scene: Main, capture: AudioEffectCapture) -> void:
	scene.set_physics_process(false)
	var g:=scene.game
	var bank:=scene.timbre
	for key in g.STATS:
		var pcm: PackedByteArray=bank.cache[key].data
		check(pcm.count(0)<pcm.size() and pcm.decode_s16(0)==0 and pcm.decode_s16(pcm.size()-2)==0,"enemy cue "+key)
	g.start("classic",42)
	for group in ["arrivals","solo","crowd","muted"]:
		if group!="arrivals":
			g.mobs.clear()
			g.incoming.clear()
			for i in (1 if group=="solo" else 44):
				g.spawn(g.pos+Vector2(90,0),"bug")
			g.enemy_beat()
		if group=="muted": scene.muted=true
		capture.clear_buffer()
		scene.consume()
		await create_timer(.38).timeout
		var channels:=Vector2.ZERO
		for sample in capture.get_buffer(capture.get_frames_available()):
			channels=channels.max(sample.abs())
		if group=="solo": check(channels.y>channels.x,"enemy on right pans right")
		var peak:=maxf(channels.x,channels.y)
		print("Enemy %s mixer peak %.4f"%[group,peak])
		if scene.muted: check(peak<.0001,"muted enemy voices")
		else: check(peak>.002 and peak<.14,"quiet enemy "+group)
	scene.muted=false
	g.state="home"
	scene.consume()
	scene.set_physics_process(true)

func check_shatter(scene: Main, capture: AudioEffectCapture) -> void:
	scene.set_physics_process(false)
	var g:=scene.game
	var bank:=scene.timbre
	g.start("standard",43)
	g.events.clear()
	var tank:=g.spawn(g.pos,"tank")
	var before:=bank.cursor
	g.hit(tank,1,false)
	scene.consume()
	check(bank.cursor==before,"surviving a hit does not trigger shatter")
	for group in ["single","volley","muted"]:
		scene.muted=group=="muted"
		if group=="volley":
			g.hit(tank,10,false)
			for i in 19: g.hit(g.spawn(g.pos,"bug"),1,false)
		else: g.hit(g.spawn(g.pos,"bug"),1,false)
		before=bank.cursor
		capture.clear_buffer()
		scene.consume()
		await create_timer(.5).timeout
		var peak:=0.
		var width:=0.
		for frame in capture.get_buffer(capture.get_frames_available()):
			peak=maxf(peak,maxf(absf(frame.x),absf(frame.y)))
			width=maxf(width,absf(frame.x-frame.y))
		print("Shatter %s mixer peak %.4f"%[group,peak])
		if scene.muted:
			check(peak<.0001 and bank.cursor==before,"muted kill stays silent")
		else:
			check(bank.cursor==(before+1)%bank.VOICES,"one impact per volley")
			check(peak>.06 and peak<.3 and width>.01,"audible stereo shatter with headroom")
			if group=="volley": check(bank.players[before].pitch_scale<1.,"heaviest enemy sets volley pitch")
	scene.muted=false
	scene.reset_effects()
	scene.set_physics_process(true)

func pop_cycles(clip: AudioStreamWAV) -> int:
	# The last 40 ms of the audible pop are clear of the intake noise.
	var pcm:=clip.data
	var cycles:=0
	for i in range(roundi(clip.mix_rate*.160),roundi(clip.mix_rate*.200)):
		if pcm.decode_s16(2*i-2)<=0 and pcm.decode_s16(2*i)>0: cycles+=1
	return cycles

func check_xp_pitch(scene: Main) -> void:
	var g:=scene.game
	var bank:=scene.timbre
	var pulls: Array=bank.xp_sounds.xp
	check(pulls.size()==193 and pulls[0]==scene.music.xp,"16 XP pitch steps per semitone")
	check(pop_cycles(pulls[-1])==2*pop_cycles(pulls[0]) and pop_cycles(pulls[0])>0,"full bar raises the pop one octave")
	for key in bank.xp_sounds:
		var clips: Array=bank.xp_sounds[key]
		check(clips.size()==pulls.size() and clips[0].data!=clips[-1].data,"distinct pitches for "+key)
		for clip in clips:
			check(is_equal_approx(clip.get_length(),.212 if key=="xp" else .22),"fixed duration for "+key)
	for mode in ["standard","classic"]:
		g.start(mode,43)
		g.events.clear()
		g.build.assign(["pickup","sustain"])
		var previous:=-1
		for count in [1,2,g.xp_goal()-3]:
			g.frame+=g.QUARTER/2
			scene.now+=.25
			for i in count: g.orbs.append(scene.Sim.XPOrb.new(g.pos,g.frame))
			var start:=scene.voice_index
			var tap:=scene.voices[start]
			var overlay:=bank.cursor
			g.collect_xp()
			scene.consume()
			var index:=roundi(float(g.xp-1)/(g.xp_goal()-1)*(pulls.size()-1))
			check(scene.voice_index==(start+1)%scene.voices.size() and tap.stream==pulls[index],"one XP pickup sound per sweep")
			check(index>previous and tap.pitch_scale==1.,"pitch follows XP at normal speed in "+mode)
			for i in 2:
				var key: String=["pickup","sustain"][i]
				var voice:=bank.players[(overlay+i)%bank.VOICES]
				check(voice.stream==bank.xp_sounds[key][index] and voice.pitch_scale==1.,key+" follows XP at normal speed")
			previous=index
			tap.stop()
		check(previous==pulls.size()-1,"full bar reaches the octave")
		var dash:=scene.voices[scene.voice_index]
		dash.pitch_scale=2.
		scene.play_voice("dash")
		check(dash.pitch_scale==1.,"reused dash voice stays at original pitch")
		dash.stop()
		scene.reset_effects()

func verify() -> void:
	if FileAccess.file_exists("user://sixtrack.cfg"):
		printerr("Use a fresh temporary XDG_DATA_HOME.")
		quit(2)
		return
	var capture:=AudioEffectCapture.new()
	capture.buffer_length=.6
	AudioServer.add_bus_effect(0,capture)
	var scene:=Main.new()
	root.add_child(scene)
	check(scene.music.has("xp"),"XP pickup sound imported")
	check(scene.music.has("trance_kick"),"trance kick imported")
	check(scene.music.has("chip_kick"),"8-bit kick imported")
	scene.muted=false
	await check_menu(scene,capture)
	# Measure a real pickup without any other voices or music.
	scene.set_physics_process(false)
	scene.game.start("standard",43)
	scene.game.events.clear()
	await create_timer(.25).timeout
	capture.clear_buffer()
	scene.game.orbs.append(scene.Sim.XPOrb.new(scene.game.pos,scene.game.frame))
	scene.game.collect_xp()
	scene.consume()
	await create_timer(.35).timeout
	var tap_peak:=0.
	for sample in capture.get_buffer(capture.get_frames_available()):
		tap_peak=maxf(tap_peak,absf(sample.x))
	print("XP pickup sound mixer peak %.4f"%tap_peak)
	check(scene.game.xp==1 and tap_peak>.05 and tap_peak<.07,"XP pickup sound audible below a single kill")
	await check_enemy_mix(scene,capture)
	await check_shatter(scene,capture)
	check_xp_pitch(scene)
	check_weapon_pitch(scene)
	await check_weapons(scene,capture)
	await check_sound_modules(scene,capture)
	await check_boss(scene,capture)
	scene.action("soundcheck")
	check(not scene.score.menu.playing and not scene.score.cue.playing,"Soundcheck plays alone")
	for level in range(1,7):
		scene.key_press(KEY_1+level-1)
		await physics_frame
		await physics_frame
		check(scene.game.level==level and scene.game.arrangement==4,"preview selection")
		if level>1:
			for part in scene.score.parts:
				check(part.playing and part.stream.loop and absf(part.stream.get_length()-16.)<.002,"loop length")
		capture.clear_buffer()
		await create_timer(.35).timeout
		var samples:=capture.get_buffer(capture.get_frames_available())
		var peak:=0.
		for frame in samples: peak=maxf(peak,absf(frame.x))
		print("Track %d  mixer peak %.3f"%[level,peak])
		check(peak>.01 and peak<1.,"audible track %d"%level)
		if level==scene.Sim.DUBSTEP:
			for step in [0,4,8,12]:
				var voice=scene.voices[scene.voice_index]
				var key:="beat2_0_%d"%step
				scene.play_voice(key)
				var light: bool=step in [4,12]
				check(voice.stream==scene.music["kick" if light else key],"Aftershock kick selection")
				check(is_equal_approx(voice.volume_db,-9. if light else -3.),"half-time kick balance")
				voice.stop()
		scene.action("mix1")
		await create_timer(.09).timeout
		check(scene.game.arrangement==1,"preview density")
		if level>1:
			check(scene.score.parts[0].volume_linear>.1 and scene.score.parts[1].volume_linear<.001,"layers fade")
	scene.key_press(KEY_RIGHT)
	check(scene.game.level==1 and scene.score.level==0,"wrap to original sequencer")
	scene.key_press(KEY_ESCAPE)
	check(scene.game.state=="home","leave soundcheck")
	scene.action("start")
	scene.game.level=3
	scene.game.start_room()
	await create_timer(.08).timeout
	scene.action("pause")
	for part in scene.score.parts: check(part.stream_paused,"pause freezes the score")
	scene.action("pause")
	for part in scene.score.parts: check(not part.stream_paused,"resume score")
	# Advance exact ticks without the frame scheduler to measure gain ramps.
	scene.set_physics_process(false)
	var g:=scene.game
	g.arrangement=0
	var bass:=scene.score.parts[0]
	var full:=scene.score.GAIN
	for i in scene.Sim.QUARTER:
		g.frame+=1
		scene.score.follow(g,false)
	check(absf(bass.volume_linear-full*.5)<.002,"one beat into two-beat release")
	scene.action("pause")
	scene.score.follow(g,false)
	check(absf(bass.volume_linear-full*.5)<.002,"pause holds the current fade")
	scene.action("pause")
	for i in scene.Sim.QUARTER:
		g.frame+=1
		scene.score.follow(g,false)
	check(bass.volume_linear<.002,"two-beat release completes")
	g.arrangement=1
	for i in scene.Sim.QUARTER/2:
		g.frame+=1
		scene.score.follow(g,false)
	check(absf(bass.volume_linear-full*.5)<.002,"one-beat fade in")
	scene.score.follow(g,true)
	check(bass.volume_linear<.002,"mute cuts a fade immediately")
	# Exercise the controller's draft path and hear the shared synth after
	# all combat streams and previous one-shots have stopped.
	scene.set_physics_process(true)
	g.draft(true)
	await create_timer(1.2).timeout
	capture.clear_buffer()
	await create_timer(.55).timeout
	var menu_peak:=0.
	for sample in capture.get_buffer(capture.get_frames_available()):
		menu_peak=maxf(menu_peak,absf(sample.x))
	print("Relic menu mixer peak %.4f"%menu_peak)
	check(scene.score.level==0 and menu_peak>.01,"basic synth continues through relics")
	scene.action("mute")
	await create_timer(.2).timeout
	capture.clear_buffer()
	await create_timer(.55).timeout
	var silent:=true
	for sample in capture.get_buffer(capture.get_frames_available()):
		if absf(sample.x)>.0001: silent=false
	check(silent,"mute silences the menu synth")
	scene.action("mute")
	scene.action("home")
	check(scene.score.level==0,"stop score")
	AudioServer.remove_bus_effect(0,0)
	scene.free()
	await create_timer(.2).timeout
	print("Score failures: ",failures)
	quit(int(failures>0))
