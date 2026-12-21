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

func wait_for_mix(capture: AudioEffectCapture, seconds:=.35) -> void:
	# Loading the scene or synthesizing a loadout can use up a scene timer
	# before the audio thread has rendered the first block.
	var deadline:=Time.get_ticks_msec()+2000
	while capture.get_frames_available()<seconds*AudioServer.get_mix_rate() and Time.get_ticks_msec()<deadline:
		await process_frame

func check_menu(scene: Main, capture: AudioEffectCapture) -> void:
	scene.action("home") # The headless driver never draws the first title frame.
	var menu:=scene.score.menu
	capture.clear_buffer()
	await wait_for_mix(capture)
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

func decoded_energy(stream: AudioStream) -> float:
	var playback:=stream.instantiate_playback()
	playback.start()
	var energy:=0.
	for frame in playback.mix_audio(1.,roundi(.32*AudioServer.get_mix_rate())):
		energy+=frame.length_squared()
	return energy

func check_synth_bass(scene: Main) -> void:
	# Compare the isolated note with the same note under a hat.
	for phrase in 4:
		var key:="beat0_%d_15"%phrase
		var dry:=decoded_energy(scene.music[key])
		var boosted:=decoded_energy(scene.score.synth_hits[key])
		check(absf(linear_to_db(sqrt(boosted/dry))-5.)<.1,"five dB lift across the Synth phrase")
		var hat: AudioStreamSynchronized=scene.score.synth_hits["beat2_%d_2"%phrase]
		check(hat.get_sync_stream(1)==scene.music[key],"only double the clean bass beneath the hat")
	for key in ["kick","beat0_0_14","beat2_0_0","beat2_0_4","beat2_0_8","beat2_0_12"]:
		check(not scene.score.synth_hits.has(key),"leave Synth percussion alone "+key)

func check_synth_grid(scene: Main) -> void:
	# Decode the real kit through the loop seam. The shared samples have
	# six milliseconds of lead-in, identical on kicks and offbeat hats.
	var stream:=scene.score.parts[0].stream
	check(stream.resource_path.ends_with("synth_drums.ogg"),"Synth drums share one clock")
	var playback:=stream.instantiate_playback()
	var rate:=AudioServer.get_mix_rate()
	playback.start()
	var samples:=playback.mix_audio(1.,roundi(16.5*rate))
	for eighth in 66:
		var start:=roundi(eighth*.25*rate)
		var onset:=-1
		for i in range(start+1,start+roundi(.02*rate)):
			if absf(samples[i].x-samples[i-1].x)>.025:
				onset=i-start
				break
		check(absf(float(onset)/rate-.006)<.002,"Synth eighth stays on grid %d"%eighth)

func check_synth_texture(scene: Main, capture: AudioEffectCapture) -> void:
	var score:=scene.score
	var texture:=score.parts[2]
	check(texture.playing and texture.stream.resource_path.ends_with("synth_texture.ogg"),"Synth has its own chord pad")
	check(texture.stream.loop and absf(texture.stream.get_length()-16.)<.002,"Synth texture loops for eight bars")
	# The backing samples are mono. A stereo difference at the master output
	# verifies that the pad is audible, even over the kick and hats.
	for mix in [2,3,4,2]:
		scene.action("mix%d"%mix)
		await create_timer(.10).timeout
		var expected:=score.GAIN if mix>=3 else 0.
		check(is_equal_approx(texture.volume_linear,expected),"Synth texture level at mix %d"%mix)
		for i in score.LAYERS:
			var part:=score.parts[i]
			check(is_equal_approx(part.volume_linear,score.GAIN if i<mix else 0.),"Synth layer gain")
			check(absf(part.get_playback_position()-texture.get_playback_position())<.04,"Synth layers stay in sync")
		# Let the dummy driver finish any block queued before the fade.
		await create_timer(.12).timeout
		capture.clear_buffer()
		await create_timer(.46).timeout
		var frames:=capture.get_buffer(capture.get_frames_available())
		var energy:=0.
		for frame in frames: energy+=pow(frame.x-frame.y,2)
		var width:=sqrt(energy/maxi(1,frames.size()))
		print("Synth mix %d stereo difference %.5f"%[mix,width])
		check(width>.0005 if mix>=3 else width<.0001,"Synth texture heard only in Pad and Full Mix")
		check(absf(texture.get_playback_position()-scene.game.song_seconds)<.12,"changing layers keeps the Synth phrase")

func check_bite(stream: AudioStream) -> void:
	# Bite's bright attack alternates right and left on successive offbeats.
	# Check the whole stem since the split can start on any bar, including the seam.
	var rate:=AudioServer.get_mix_rate()
	var playback:=stream.instantiate_playback()
	playback.start()
	var samples:=playback.mix_audio(1.,roundi(17.*rate))
	playback.stop()
	for beat in 34:
		var start:=roundi((beat*.5+.25)*rate)
		var energy:=Vector2.ZERO
		for i in range(start,start+roundi(.08*rate)):
			energy+=samples[i]*samples[i]
		var loud:=energy.y if beat%2==0 else energy.x
		var quiet:=energy.x if beat%2==0 else energy.y
		check(loud>1.2*quiet,"Bite trades sides on offbeat %d"%(beat+1))

func check_prism(scene: Main) -> void:
	var g:=scene.game
	var score:=scene.score
	scene.set_physics_process(false)
	scene.action("track2")
	var core:=score.parts[0]
	var reflections:=score.parts[1]
	check(core.stream.resource_path.ends_with("2_1.ogg"),"Soundcheck keeps normal Trance layers")
	g.start_rush(g.TRANCE,[],6,82)
	g.spawn_in=30.
	g.invulnerable=30.
	# Advance across both the seven-bar encounter and eight-bar music loops.
	var widths:={1:0.,8:0.,9:.5,10:1.,26:1.,27:.5,28:0.,32:0.,36:0.,37:.5,38:1.}
	for beat in widths:
		while g.frame<beat*g.QUARTER:
			g.tick()
			g.events.clear()
		score.follow(g,false)
		check(is_equal_approx(reflections.volume_linear,widths[beat]*db_to_linear(-3.)),"Bite follows Prism's separation at beat %d"%beat)
	check(core.stream.resource_path.ends_with("prism.ogg") and reflections.stream.resource_path.ends_with("prism_reflections.ogg"),"Prism replaces the normal backing")
	for part in [core,reflections]:
		check(part.playing and part.stream.loop and absf(part.stream.get_length()-16.)<.002,"Prism loops share an eight-bar clock")
	check_bite(reflections.stream)
	check(not score.parts[2].playing and not score.parts[3].playing and not score.cue.playing,"no extra Trance layers or boss accent")
	scene.action("pause")
	check(core.stream_paused and reflections.stream_paused,"pause holds both Prism loops")
	scene.action("pause")
	scene.action("mute")
	check(core.volume_linear<.001 and reflections.volume_linear<.001,"mute silences both Prism loops")
	scene.action("mute")
	g.hit(g.boss,g.boss.hp,true)
	g.tick()
	score.follow(g,false)
	check(core.stream.resource_path.ends_with("2_1.ogg") and reflections.stream.resource_path.ends_with("2_0.ogg"),"Prism defeat restores the normal Trance parts")
	for part in score.parts: check(part.volume_linear<.001,"leave space for the record stop")
	for i in g.HZ+1:
		g.tick()
		score.follow(g,false)
	check(g.track_complete() and is_equal_approx(core.volume_db,linear_to_db(score.GAIN)-4.),"return to the quiet Trance drums")
	for part in score.parts.slice(1): check(part.volume_linear<.001,"no Bite after victory")
	# Enter Prism from the last campaign set with one beat left in the bar.
	g.start("standard",82)
	g.level=g.TRANCE
	g.wave=g.set_count()-1
	g.start_room()
	g.frame=5*g.BAR-g.QUARTER
	g.advance_room()
	scene.set_physics_process(true)
	await physics_frame
	await create_timer(.2).timeout
	check(core.stream.resource_path.ends_with("2_1.ogg") and not score.boss_mix,"Trance fills the end of the outgoing bar")
	check(is_equal_approx(core.volume_db,linear_to_db(score.GAIN)-4.),"the outgoing bar stays at intro volume")
	await create_timer(.48).timeout
	check(core.stream.resource_path.ends_with("prism.ogg") and score.boss_mix,"Prism replaces Trance on beat one")
	check(absf(core.get_playback_position()-g.song_seconds)<.15,"Prism enters on the ongoing beat")
	check(absf(core.get_playback_position()-reflections.get_playback_position())<.04,"silent reflections stay in time")

func check_attacks(stream: AudioStream, ticks: Array, reply: Array=[], window_ms:=12.5) -> void:
	# Decode through the loop point. Measure changes between adjacent samples
	# so sustained bass and delay tails don't mask the next drum attack.
	var rate:=int(AudioServer.get_mix_rate())
	var window:=roundi(rate*window_ms/1000.)
	var playback:=stream.instantiate_playback()
	playback.start()
	var samples:=playback.mix_audio(1.,16*rate+rate/4)
	check(playback.get_loop_count()==1,"one wrap after eight bars")
	playback.stop()
	if samples.size()<=16*rate+window:
		check(false,"short loop "+stream.resource_path)
		return
	for bar in 9:
		var pattern:=reply if bar%2 and not reply.is_empty() else ticks
		for tick: int in pattern:
			if bar==8 and tick!=0: continue
			var at:=roundi(rate*float(bar*Main.Sim.BAR+tick)/Main.Sim.HZ)
			var before:=0.
			var attack:=0.
			var peak:=0.
			for i in window:
				if at>0:
					var j:=at-i-1-roundi(rate*.003)
					before+=samples[j].distance_squared_to(samples[j-1])
				attack+=samples[at+i].distance_squared_to(samples[at+i+1])
				peak=maxf(peak,samples[at+i].length())
			check(peak>.012 and attack>2.25*before,"%s attack at bar %d tick %d"%[stream.resource_path,bar,tick])

func check_groove(scene: Main, level: int, boss: String) -> void:
	var g:=scene.game
	var score:=scene.score
	scene.set_physics_process(false)
	scene.action("track%d"%level)
	scene.action("mix0")
	var pulse:=score.parts[score.LAYERS]
	for i in 6:
		g.tick()
		score.follow(g,false)
	check(pulse.stream.resource_path.ends_with("%d_pulse.ogg"%level) and is_equal_approx(pulse.volume_linear,score.GAIN),"scoring kick survives the empty mix")
	for i in score.LAYERS:
		check(score.parts[i].volume_linear<.001,"pulse leaves the upper voices silent")
	check_attacks(pulse.stream,[0,60,120,180])
	check_attacks(score.parts[0].stream,[30,60,90,150,180,210])
	if level==g.DARK_BREAKBEAT:
		check_attacks(score.parts[1].stream,[0,90,165],[0,45,105,210])
		check_attacks(score.parts[2].stream,[90],[150])
	else:
		# The pluck under the sustained Synth bass takes a full cycle to emerge.
		check_attacks(score.parts[1].stream,[18,78,138,198],[],20.)
		check_attacks(score.parts[2].stream,[30,165],[90])
	scene.action("boss%d"%level)
	g.invulnerable=10.
	g.spawn_in=30.
	g.tick()
	score.follow(g,false)
	var core:=score.parts[0]
	var answer:=score.parts[1]
	check(core.stream.resource_path.ends_with(boss+".ogg") and answer.stream.resource_path.ends_with(boss+"_rage.ogg"),"dedicated boss mix for "+boss)
	check(not score.cue.playing,"no extra boss accent")
	var count:=3 if level==g.DUB_TECHNO else 2
	for part in score.parts.slice(count): check(not part.playing,"no regular voices under "+boss)
	for part in score.parts.slice(0,count):
		check(part.playing and part.stream.loop and absf(part.stream.get_length()-16.)<.002,"all boss parts share the eight-bar clock")
	check_attacks(core.stream,g.VOLLEY_TICKS[level-1])
	check_attacks(answer.stream,[40,140,200] if level==g.DARK_BREAKBEAT else [0,45])
	g.arrangement=4
	score.follow(g,false)
	check(answer.volume_linear<.001,"a crowded room cannot start the low-health part")
	g.boss.hp=1
	for i in g.QUARTER:
		g.tick()
		score.follow(g,false)
		if i+1==g.QUARTER/2:
			check(absf(answer.volume_linear-core.volume_linear*.5)<.002,"halfway through the one-beat fade")
	check(is_equal_approx(answer.volume_db,score.BOSS_DB),"low-health part reaches full volume")
	scene.action("pause")
	for part in score.parts.slice(0,count): check(part.stream_paused,"pause holds all boss parts")
	scene.action("pause")
	g.hit(g.boss,1,true)
	g.tick()
	score.follow(g,false)
	check(core.stream.resource_path.ends_with("%d_1.ogg"%level) and pulse.playing,"restart the drums and scoring kick together")
	for part in score.parts: check(part.volume_linear<.001,"stop the boss mix for the brake")
	for i in g.HZ+1:
		g.tick()
		score.follow(g,false)
	for part in [core,pulse]:
		check(is_equal_approx(part.volume_db,linear_to_db(score.GAIN)-4.),"quiet drum kit after the brake")
	check(answer.volume_linear<.001,"leave bass out of the outro")
	scene.set_physics_process(true)

func check_warm(scene: Main) -> void:
	var g:=scene.game
	var score:=scene.score
	var mix:=score.parts[0]
	# Compare the first bass sixteenth after the kick on beat three of
	# successive bars. Only the second bar of each pair has the red band.
	var stream: AudioStream=score.BOSS_STREAMS[g.SYNTH][0]
	var playback:=stream.instantiate_playback()
	var rate:=AudioServer.get_mix_rate()
	playback.start()
	var samples:=playback.mix_audio(1.,roundi(16.*rate))
	var dry:=0.
	for bar in 8:
		var start:=roundi((bar*2.+1.125)*rate)
		var energy:=0.
		for i in range(start,start+roundi(.125*rate)): energy+=samples[i].length_squared()
		if bar%2==0: dry=energy
		else: check(energy>2.*dry,"Warm drives the bass under the red band in bar %d"%(bar+1))

	# A campaign pick just before the warning must catch it at intro
	# volume. A pick just after it must not play a warning without a band.
	for offset in [-1,1]:
		scene.action("boss1")
		g.frame=2*g.BAR-g.WARNING_TICKS+offset
		g.start_room(true)
		score.follow(g,false)
		check(not score.boss_mix,"mid-bar Conductor entry keeps the outgoing groove")
		g.tick()
		score.follow(g,false)
		check((g.warning>=0)==(offset<0) and score.boss_mix==(offset<0),"Warm starts only with a live band")
		if offset<0:
			check(mix.stream==stream and is_equal_approx(mix.volume_db,-7.),"early Warm uses intro volume")
		while g.waiting_for_boss_music(): g.tick()
		score.follow(g,false)
		check(g.warning<0 and score.boss_mix and is_equal_approx(mix.volume_db,-3.),"full Conductor mix on beat one")

func side_power(samples: PackedVector2Array, start: float, end: float) -> float:
	var rate:=AudioServer.get_mix_rate()
	var first:=roundi(start*rate)
	var last:=roundi(end*rate)
	var power:=0.
	for i in range(first,last):
		var side:=samples[i].x-samples[i].y
		power+=side*side
	return power/(last-first)

func check_glow(scene: Main) -> void:
	var g:=scene.game
	var score:=scene.score
	var stream: AudioStream=score.BOSS_STREAMS[g.DARK_BREAKBEAT][0]
	var playback:=stream.instantiate_playback()
	playback.start()
	var samples:=playback.mix_audio(1.,roundi(16.*AudioServer.get_mix_rate()))
	playback.stop()
	# The stereo difference isolates the pulses from the centred kick and bass.
	for bar in 8:
		for pulse in 6:
			var at:=2.*bar+1.+pulse/6.
			var attack:=side_power(samples,at+.020,at+.090)
			var tail:=side_power(samples,at+.138,at+.164)
			check(attack>1.25*tail,"Glow pulse %d in bar %d"%[pulse+1,bar+1])

func check_serrate(scene: Main) -> void:
	var g:=scene.game
	var score:=scene.score
	var part:=score.parts[2]
	scene.action("boss4")
	g.invulnerable=12.
	g.spawn_in=12.
	# Drop below half just after the chance for a second charge. Wait for
	# the next real mark, then keep Serrate on for back-to-back charges.
	for i in 4*g.BAR:
		g.tick()
		if g.frame==3*g.HZ+1: g.boss.hp=1
		score.follow(g,false)
		var active: bool=(g.frame>=g.HZ and g.frame<3*g.HZ) or g.frame>=5*g.HZ
		check((g.encounter.launch>=0)==active,"Serrate charge timing")
		check(is_equal_approx(part.volume_linear,score.parts[0].volume_linear if active else 0.),"Serrate follows the live charge")
	check(part.stream.resource_path.ends_with("shredder_serrate.ogg"),"dedicated Serrate part")
	# Decode through the wrap. Compare bright attacks against the gaps
	# between the four lock pulses, the dash and the final sideways shots.
	var rate:=AudioServer.get_mix_rate()
	var playback:=part.stream.instantiate_playback()
	playback.start()
	var samples:=playback.mix_audio(1.,roundi(17.*rate))
	playback.stop()
	for bar in 8:
		for tick: int in [60,75,90,105,120,135,120+g.SHRED_TICK]:
			var at:=roundi((bar*2.+1.+float(tick)/g.HZ)*rate)
			var attack:=0.
			var tail:=0.
			for j in range(roundi(.008*rate),roundi(.042*rate)):
				var a:=at+j
				var b:=a+roundi(.072*rate)
				attack+=samples[a].distance_squared_to(samples[a-1])
				tail+=samples[b].distance_squared_to(samples[b-1])
			check(attack>2.*tail,"Serrate attack in bar %d at tick %d"%[bar+1,tick])
	scene.action("retry")
	g.tick()
	score.follow(g,false)
	check(part.playing and part.volume_linear<.001,"retry clears Serrate until the next mark")

func murk_power(samples: PackedVector2Array, at: float) -> float:
	var rate:=AudioServer.get_mix_rate()
	var first:=roundi(at*rate)
	var count:=roundi(rate/32.)
	var power:=0.
	for i in range(first,first+count): power+=samples[i].length_squared()
	return power/count

func check_murk(scene: Main) -> void:
	var g:=scene.game
	var score:=scene.score
	var waves:=score.parts.slice(score.LAYERS)
	scene.set_physics_process(false)
	# These Practice seeds start with opposite directions. Cross half health
	# after the first mark, then listen through the eight-bar wrap.
	for seed_value in [75,76]:
		g.start_rush(g.DUBSTEP,[],6,seed_value)
		g.spawn_in=25.
		g.invulnerable=25.
		for tick in 8*g.BAR+1:
			g.tick()
			if g.frame==2*g.BAR+1: g.boss.hp=1
			if g.frame==2*g.BAR: check(g.encounter.pulling==(seed_value==75),"both wave orders")
			# Sample just after each beat. Jumping a whole bar on an audio
			# buffer boundary would force a seek every two simulated seconds.
			if g.frame%g.QUARTER!=1: continue
			score.follow(g,false)
			var marked: bool=g.frame>=2*g.BAR and g.frame%(2*g.BAR)<g.BAR
			var direction:=int(g.encounter.pulling)
			for i in waves.size():
				var audible: bool=marked and (i==direction or (i==direction+2 and g.frame>=4*g.BAR))
				var gain:=score.GAIN*db_to_linear(score.DUBSTEP_DB) if audible else 0.
				check(is_equal_approx(waves[i].volume_linear,gain),"Murk matches the marked direction and ring count")
		scene.action("pause")
		for part in waves: check(part.stream_paused,"pause holds every Murk part")
		scene.action("pause")
		score.follow(g,true)
		for part in waves: check(part.volume_linear<.001,"mute silences Murk")
		scene.action("retry")
		g.tick()
		score.follow(g,false)
		for part in waves: check(part.playing and part.volume_linear<.001,"retry waits for fresh arrows")

	for i in waves.size():
		var stream: AudioStream=waves[i].stream
		var name: String=["push","pull","push_ring","pull_ring"][i]
		check(stream.resource_path.ends_with("aftershock_%s.ogg"%name),"Murk part "+name)
		check(stream.loop and absf(stream.get_length()-16.)<.002,"Murk follows the eight-bar song")
		var playback:=stream.instantiate_playback()
		playback.start()
		var samples:=playback.mix_audio(1.,roundi(16.*AudioServer.get_mix_rate()))
		playback.stop()
		for phrase in 4:
			var start:=phrase*4.
			if i>=2:
				var echo:=start+1.+43./g.HZ
				check(murk_power(samples,echo-.04)<.000001 and murk_power(samples,echo+.01)>.0001,"echo enters with the second ring")
				continue
			# At sixteenth-note speed the filter closes twice as often.
			# Only that beat has a gap just before the second sixteenth.
			for beat in 2:
				var at:=start+beat*.5
				var attack:=murk_power(samples,at+.03125)
				var gap:=murk_power(samples,at+.09375)
				check((attack>2.*gap)==(i==beat),"push slows down and pull speeds up")
	scene.set_physics_process(true)

func check_early_warning(scene: Main, level: int) -> void:
	var g:=scene.game
	var score:=scene.score
	var index:=2 if level==g.DUB_TECHNO else 0
	var part:=score.parts[index]
	# Both warnings require one full beat in the room. Enter one tick
	# later and the first mark and its musical cue must both be skipped.
	for offset in [0,1]:
		scene.action("boss%d"%level)
		g.frame=g.QUARTER+offset
		g.start_room(true)
		score.follow(g,false)
		check(not score.boss_mix,"mid-bar entry keeps the outgoing groove")
		while g.song_frame<g.BAR-g.WARNING_TICKS: g.tick()
		score.follow(g,false)
		var marked:=g.encounter.launch>=0 if level==g.DUB_TECHNO else g.encounter.lane_hit>g.frame
		check(marked==(offset==0) and score.boss_mix==marked,"only live markings start the warning in "+g.headliner())
		if offset==0:
			check(part.stream==score.BOSS_STREAMS[level][index] and is_equal_approx(part.volume_db,-7.),"early warning uses intro volume")
		while g.waiting_for_boss_music(): g.tick()
		score.follow(g,false)
		check(score.boss_mix and is_equal_approx(score.parts[0].volume_db,score.BOSS_DB),"full boss mix on beat one")
		if level==g.DUB_TECHNO: check((part.volume_linear>.001)==marked,"no dash sound without a lock")

func check_boss(scene: Main, capture: AudioEffectCapture) -> void:
	var g:=scene.game
	var score:=scene.score
	scene.action("boss1")
	# Simulate a mid-bar pick in the second half of the song.
	g.frame=5*g.BAR-g.QUARTER
	g.start_room(true)
	await create_timer(.12).timeout
	var mix:=score.parts[0]
	check(mix.stream.resource_path.ends_with("synth_drums.ogg") and score.parts[2].playing and not score.boss_mix,"keep the kit and pad through the outgoing bar")
	await create_timer(.53).timeout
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
	check(is_equal_approx(score.cue.volume_db,1.),"Aftershock accent uses the Dubstep gain")
	g.invulnerable=10.
	await create_timer(3.75).timeout
	g.boss.hp=1
	capture.clear_buffer()
	await create_timer(.55).timeout
	var peak:=0.
	for sample in capture.get_buffer(capture.get_frames_available()):
		peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
	print("Boss mixer peak %.4f"%peak)
	check(peak>.01 and peak<1. and score.cue.playing and score.cue.stream==accent and is_equal_approx(score.cue.volume_db,3.),"rage lifts the same note without clipping")
	for phrase in 4:
		g.song_offset=phrase*2*g.BAR-g.frame
		score.boss_cue("boss_accent",g)
		check(is_equal_approx(score.cue.pitch_scale,pow(2.,[0,0,3,-2][phrase]/12.)),"accent follows the eight-bar harmony")
	g.hit(g.boss,1,true)
	await create_timer(.23).timeout
	check(g.state=="burst" and score.cue.playing and score.cue.stream.resource_path.ends_with("boss_out.ogg"),"play the brake on defeat")
	check(score.cue.pitch_scale==1. and score.cue.volume_db==0.,"victory phrase resets the accent pitch and gain")
	for part in score.parts: check(part.volume_linear<.001,"drop combat layers for the break")
	await create_timer(1.15).timeout
	check(g.track_complete() and score.level==g.DUBSTEP,"completion keeps the current track")
	check(is_equal_approx(score.parts[0].volume_db,linear_to_db(score.GAIN)+3.-4.),"Dubstep drums return 4 dB below combat")
	for part in score.parts.slice(1): check(part.volume_linear<.001,"strip the higher parts")
	scene.action("mute")
	check(not score.cue.playing and score.parts[0].volume_linear<.001,"mute stops the release and drums")
	scene.action("mute")
	await create_timer(.5).timeout
	check(score.parts[0].volume_linear>.3,"unmute restores the drums while combat is frozen")
	scene.key_press(KEY_ENTER)
	check(g.state=="win" and score.level==g.DUBSTEP,"preserve the outro through practice results")
	scene.action("home")
	check(score.menu.playing and score.level==0,"return to the title loop")

func check_finale(scene: Main, capture: AudioEffectCapture) -> void:
	var g:=scene.game
	var score:=scene.score
	# An audition left on Orchestra must not follow the player into a run.
	scene.preview_track(g.ORCHESTRA)
	scene.action("finale")
	check(g.finale_mix()=="orchestra","audition the old finale")
	scene.action("boss6")
	g.invulnerable=30.
	await create_timer(.7).timeout
	check(g.finale_mix()=="riot" and score.part_count==5,"The Maestro plays Riot")
	for i in 5:
		var part:=score.parts[i]
		var key: String=["1","0","2","3","pulse"][i]
		check(part.playing and part.stream.resource_path.ends_with("riot_%s.ogg"%key),"Riot part "+key)
		check(is_equal_approx(part.volume_linear,score.GAIN),"every Riot part plays from the entrance")
	check(score.cue.stream.resource_path.ends_with("boss_accent.ogg"),"keep the entrance accent over Riot")
	g.boss.hp=1
	capture.clear_buffer()
	await create_timer(1.1).timeout
	for i in 5: check(is_equal_approx(score.parts[i].volume_linear,score.GAIN),"keep the full mix in the last phase")
	var peak:=0.
	for sample in capture.get_buffer(capture.get_frames_available()):
		peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
	print("Maestro mixer peak %.4f"%peak)
	check(peak>.01 and peak<1.,"no clipping in the last phase")
	var warning:=scene.voices[scene.voice_index]
	scene.play_voice("warn")
	check(is_equal_approx(warning.volume_db,8.),"the rising warning keeps its usual level")
	g.hit(g.boss,1,true)
	await create_timer(.23).timeout
	check(g.state=="burst","defeat The Maestro")
	for part in score.parts: check(part.volume_linear<.001,"clear every Riot part for the record stop")
	await create_timer(1.15).timeout
	for i in [0,4]: check(is_equal_approx(score.parts[i].volume_db,linear_to_db(score.GAIN)-4.),"kick and drums return for victory")
	for i in [1,2,3]: check(score.parts[i].volume_linear<.001,"no bass, choir or lead after victory")
	scene.action("home")

func check_abilities(scene: Main, capture: AudioEffectCapture) -> void:
	scene.set_physics_process(false)
	var g:=scene.game
	var score:=scene.score
	var guard:=score.guard
	for key in [0,3,-2]:
		var clip: AudioStreamWAV=guard.bank[key]
		var pcm:=clip.data
		check(clip.stereo and pcm.count(0)<pcm.size() and pcm.decode_s32(0)==0 and pcm.decode_s32(pcm.size()-4)==0,"clean stereo guard chord")
		check(clip.get_length()==guard.bank[0].get_length(),"transposition preserves the guard rhythm")

	check_warm(scene)
	check_glow(scene)
	check_serrate(scene)
	check_early_warning(scene,g.DARK_BREAKBEAT)
	check_early_warning(scene,g.DUB_TECHNO)
	# The Maestro still plays the separate warning. Check its chord, including
	# across the loop seam.
	scene.action("boss6")
	for phrase in range(1,5):
		g.song_offset=phrase*2*g.BAR-g.WARNING_TICKS-g.QUARTER
		g.frame=0
		g.start_room(true)
		g.invulnerable=3.
		for tick in g.QUARTER: g.tick()
		scene.consume()
		var warning:=scene.voices[scene.voice_index-1]
		var before: int=[0,0,3,-2][phrase-1]
		check(warning.stream==scene.music.warn and is_equal_approx(warning.pitch_scale,pow(2.,before/12.)),"warning uses the outgoing chord")
		for tick in g.WARNING_TICKS-1:
			g.tick()
			g.events.clear()
		g.tick()
		# The entrance chime shares the downbeat with the first volley.
		var volley:=scene.timbre.enemies[(scene.timbre.enemy_cursor+1)%scene.timbre.ENEMY_VOICES]
		scene.consume()
		var key: int=[0,3,-2,0][phrase-1]
		check(volley.stream==scene.timbre.cache.boss and is_equal_approx(volley.pitch_scale,pow(2.,key/12.)),"volley follows the downbeat chord")
		check(not guard.player.playing,"the sweep adds no sound of its own")

	scene.action("boss6")
	g.invulnerable=6.
	g.spawn_in=10.
	g.boss.hp=25
	for tick in 5*g.QUARTER-1:
		g.tick()
		g.events.clear()
	g.tick()
	scene.consume()
	check(not guard.player.playing,"no attack sounds under the lock and merge")
	scene.play_voice("boss_guard")
	var chord:=guard.player
	scene.action("pause")
	check(chord.stream_paused,"pause freezes the guard chord")
	scene.action("pause")
	check(chord.playing and score.cue.playing,"resume the guard chord and the low accent")
	scene.action("pause")
	scene.action("mute")
	scene.action("mute")
	scene.action("pause")
	check(not chord.playing and not score.cue.playing,"mute clears paused sounds")
	for tick in 3*g.QUARTER-1:
		g.tick()
		g.events.clear()
	g.tick()
	for slot in 6:
		g.strike(scene.Sim.Trail.new(Vector2(50,400),Vector2.DOWN,slot,0,["fork","buckshot","rattle"]),true)
	capture.clear_buffer()
	score.follow(g,false)
	scene.consume()
	check(score.cue.playing and not chord.playing,"only the bass accent on beat one of the sweep")
	await wait_for_mix(capture)
	var peak:=0.
	for frame in capture.get_buffer(capture.get_frames_available()):
		peak=maxf(peak,maxf(absf(frame.x),absf(frame.y)))
	print("Maestro and six repeats mixer peak %.4f"%peak)
	check(peak>.01 and peak<1.,"headroom for the final phase and six repeats")
	g.hit(g.boss,g.boss.hp,true)
	g.tick()
	score.follow(g,false)
	scene.consume()
	check(not chord.playing,"victory leaves no guard chord")
	scene.action("home")
	scene.set_physics_process(true)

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
	await wait_for_mix(capture)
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
		check(shot.volume_db==-6.5 and layer.volume_db==shot.volume_db,"weapon trim covers the shot and upgrade layer")
		check(shot.pitch_scale==1. and layer.pitch_scale==1.,"XP leaves chamber and layer at their original pitches")
	g.xp=g.xp_goal()-1
	start=bank.cursor
	g.strike(g.trails[3],true)
	for i in g.STEP: g.advance_bursts(g.trails[3])
	scene.consume()
	for i in 3:
		var voice:=bank.players[(start+i)%bank.VOICES]
		check(voice.pitch_scale==1.,"repeat, layer and Rattle keep their original pitches near full XP")
		if i!=1: check(voice.stream==scene.music.shot301,"repeat keeps chamber four")
	start=bank.cursor
	g.strike(g.trails[3],true,false,true)
	scene.consume()
	check(bank.players[start].stream==scene.music.shot301,"pluck repeats the original note")
	check(bank.players[(start+2)%bank.VOICES].stream==bank.cache.pluck3,"pluck adds the matching pick attack")
	check(bank.cache.pluck3.data!=bank.cache.pluck0.data,"pick attack follows the chamber pitch")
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
	g.modules.append("rattle")
	for key in ["saber","lance"]:
		var slot:=4
		g.sound_modules[slot]={"Delay":1}
		var blade:=scene.Sim.Trail.new(g.pos,Vector2.RIGHT,slot,0,g.modules,false,false,g.world_size,key)
		for echo in [false,true]:
			start=bank.cursor
			g.strike(blade,echo)
			for i in 2*g.STEP: g.advance_bursts(blade)
			scene.consume()
			check(bank.cursor==(start+3)%bank.VOICES,"Rattle follows the blade twice")
			for i in 3:
				var player:=bank.players[(start+i)%bank.VOICES]
				check(player.stream==bank.cache[key+"4"] and player.bus=="Pulse 5","melee keeps pitch and effects on follow-ups and repeats")
				check(player.volume_db==(-12. if i>0 else (-7. if echo else -5.)),"weapon trim covers melee, repeats and Rattle")
	scene.action("again")
	check(g.mode.odd_time and g.xp==0,"replay restarts Odd Time")
	scene.action("home")
	scene.reset_effects()

func check_duplicates(scene: Main, capture: AudioEffectCapture, key: String) -> void:
	# Compare time-aligned recordings of the same looping pitch. Late copies
	# must still change the signal after the intensity reaches its limit.
	var previous:=PackedVector2Array()
	var length:=roundi(.46*AudioServer.get_mix_rate())
	for copies in [0,1,2,3,4,5,6,10,11]:
		scene.timbre.stop()
		await create_timer(.07).timeout
		capture.clear_buffer()
		scene.game.sound_modules[3]={key:copies} if copies else {}
		scene.game.strike(scene.Sim.Trail.new(scene.game.pos,Vector2.RIGHT,3,0),true)
		scene.consume()
		await wait_for_mix(capture,.55)
		var frames:=capture.get_buffer(capture.get_frames_available())
		var start:=0
		while start<frames.size() and frames[start].length()<.0001: start+=1
		if frames.size()-start<length:
			check(false,"incomplete "+key+" recording")
			return
		var current:=frames.slice(start,start+length)
		if not previous.is_empty() and copies!=10:
			# A stereo pan can disappear on a phone. Require a strong new
			# part against the dry loop and changes in the mono signal too.
			var energy:=0.
			var change:=0.
			for i in length:
				var before:=previous[i].x+previous[i].y
				var after:=current[i].x+current[i].y
				energy+=before*before
				change+=(after-before)*(after-before)
			check(energy>0. and change>energy*(1. if copies==1 else .25),"%s copy %d changes the loop in mono"%[key,copies])
		previous=current
	scene.timbre.stop()

func check_sound_modules(scene: Main, capture: AudioEffectCapture) -> void:
	var g:=scene.game
	var bank:=scene.timbre
	scene.set_physics_process(false)
	g.start("loop4",31)
	scene.score.follow(g,false)
	g.events.clear()
	g.select_chamber(3)
	# Check the same musical part on pickup, attack and repeat.
	var bus:=AudioServer.get_bus_index("Pulse 4")
	for key in scene.Sim.SOUND_MODULES:
		g.sound_modules.clear()
		g.sound_drops.append(scene.Sim.SoundDrop.new(g.pos,g.frame,key))
		g.collect_sounds()
		var start:=bank.cursor
		scene.consume()
		check(bank.players[start].bus=="Pulse 4","installation chime previews "+key)
		var part: AudioStreamPlayer=bank.parts[key+"3"]
		var preview:=part.stream
		check(part.playing and preview!=null,"pickup previews the "+key+" part")
		check(part.volume_db==2.,"pickup preview keeps its original level")
		for i in 3:
			check(AudioServer.is_bus_effect_enabled(bus,i)==(scene.Sim.SOUND_MODULES.keys()[i]==key),"only the collected effect is enabled")
		bank.stop()
		check(not part.playing,"stop silences "+key)
		await create_timer(.08).timeout
		capture.clear_buffer()
		start=bank.cursor
		g.strike(scene.Sim.Trail.new(g.pos,Vector2.RIGHT,3,0),false)
		scene.consume()
		var player:=bank.players[start]
		check(part.playing and part.stream==preview,"shot plays the previewed "+key+" part")
		check(player.volume_db==-5. and part.volume_db==-2.,"weapon trim covers dry sound and accompaniment")
		check(player.stream==scene.music.shot300 and player.bus=="Pulse 4" and player.pitch_scale==1.,"process the original voice through "+key)
		await create_timer(.5).timeout
		var width:=0.
		for sample in capture.get_buffer(capture.get_frames_available()):
			width=maxf(width,absf(sample.x-sample.y))
		print("%s stereo difference %.4f"%[key,width])
		check(width>.002 and width<1.,"audible stereo effect from "+key)
		await check_duplicates(scene,capture,key)
	g.build.assign(["bore","heavy"])
	g.sound_modules.clear()
	for pass_index in 2:
		for key in scene.Sim.SOUND_MODULES:
			g.sound_drops.append(scene.Sim.SoundDrop.new(g.pos,g.frame,key))
		g.collect_sounds()
		var cursor:=bank.cursor
		scene.consume()
		check(bank.cursor==(cursor+1)%bank.VOICES,"the first pickup is audible immediately")
		await create_timer(.45).timeout
		check(bank.cursor==(cursor+3)%bank.VOICES,"all three pickups play in sequence")
		for i in 3:
			var note:=bank.players[(cursor+i)%bank.VOICES]
			check(note.bus=="Pulse 4" and note.stream==bank.cache["install3_%d"%((3*pass_index+i)%4)],"each pickup changes the answering note")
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
		for i in scene.Sim.STEP*2: g.advance_bursts(trail)
		scene.consume()
		for key in scene.Sim.SOUND_MODULES:
			var part: AudioStreamPlayer=bank.parts[key+"3"]
			check(part.playing and part.stream==bank.cache[key+"31"],"second "+key+" part plays alongside the other two on shots and repeats")
		check(bank.cursor==(start+5)%bank.VOICES,"sound modules preserve the entire stack")
		for i in 5:
			check(bank.players[(start+i)%bank.VOICES].bus=="Pulse 4","base, upgrade, Buckshot and both Rattle tails share processing")
		bank.cursor=start
		g.strike(scene.Sim.Trail.new(g.pos,Vector2.RIGHT,2,0),echo)
		scene.consume()
		check(bank.players[start].bus=="Shots","reused players leave the neighbouring chamber dry")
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

func tap_cycles(clip: AudioStreamWAV) -> int:
	# Measure 50 ms of the wooden tone after the initial strike.
	var pcm:=clip.data
	var cycles:=0
	for i in range(roundi(clip.mix_rate*.020),roundi(clip.mix_rate*.070)):
		if pcm.decode_s16(2*i-2)<=0 and pcm.decode_s16(2*i)>0: cycles+=1
	return cycles

func check_xp_pitch(scene: Main) -> void:
	var g:=scene.game
	var bank:=scene.timbre
	var taps: Array=bank.xp_sounds.xp
	check(taps.size()==193 and taps[0]==scene.music.xp,"16 XP pitch steps per semitone")
	check(tap_cycles(taps[-1])==2*tap_cycles(taps[0]) and tap_cycles(taps[0])>0,"full bar raises the tap one octave")
	# A full XP bar should sound higher without getting louder. Measure the
	# entire bank at playback gain, independently of the mixer's buffer timing.
	for tap in taps:
		var pcm: PackedByteArray=tap.data
		var energy:=0.
		for i in range(0,pcm.size(),2):
			var value:=pcm.decode_s16(i)/32768.
			energy+=value*value
		var rms:=sqrt(energy/(pcm.size()/2))*db_to_linear(scene.CUE_DB.xp)
		check(rms>.006 and rms<.007,"consistent soft XP level across the set")
	for key in bank.xp_sounds:
		var clips: Array=bank.xp_sounds[key]
		check(clips.size()==taps.size() and clips[0].data!=clips[-1].data,"distinct pitches for "+key)
		for clip in clips:
			check(is_equal_approx(clip.get_length(),.1),"fixed duration for "+key)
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
			var index:=roundi(float(g.xp-1)/(g.xp_goal()-1)*(taps.size()-1))
			check(scene.voice_index==(start+1)%scene.voices.size() and tap.stream==taps[index],"one XP pickup sound per sweep")
			check(index>previous and tap.pitch_scale==1.,"pitch follows XP at normal speed in "+mode)
			for i in 2:
				var key: String=["pickup","sustain"][i]
				var voice:=bank.players[(overlay+i)%bank.VOICES]
				check(voice.stream==bank.xp_sounds[key][index] and voice.pitch_scale==1.,key+" follows XP at normal speed")
			previous=index
			tap.stop()
		check(previous==taps.size()-1,"full bar reaches the octave")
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
	scene.timbre.finish()
	check(scene.music.has("xp"),"XP pickup sound imported")
	check(scene.music.has("trance_kick"),"trance kick imported")
	scene.muted=false
	await check_menu(scene,capture)
	# Measure a real pickup without any other voices or music.
	scene.set_physics_process(false)
	scene.reset_effects() # Stop the first enemy's arrival chime from check_menu.
	scene.game.start("standard",43)
	scene.game.events.clear()
	capture.clear_buffer()
	await wait_for_mix(capture)
	capture.clear_buffer()
	scene.game.orbs.append(scene.Sim.XPOrb.new(scene.game.pos,scene.game.frame))
	scene.game.collect_xp()
	scene.consume()
	await wait_for_mix(capture)
	var tap_peak:=0.
	for sample in capture.get_buffer(capture.get_frames_available()):
		tap_peak=maxf(tap_peak,absf(sample.x))
	print("XP pickup sound mixer peak %.4f"%tap_peak)
	check(scene.game.xp==1 and tap_peak>.022 and tap_peak<.045,"XP pickup sound audible below a single kill")
	# A quiet pickup should leave room for the next attack warning.
	var warning:=scene.voices[scene.voice_index]
	scene.play_voice("warn")
	await create_timer(.25).timeout
	var warning_peak:=0.
	for sample in capture.get_buffer(capture.get_frames_available()):
		warning_peak=maxf(warning_peak,absf(sample.x))
	check(warning_peak>.02 and warning_peak<.06,"warning cuts through without a loud transient")
	warning.stop()
	await check_enemy_mix(scene,capture)
	await check_shatter(scene,capture)
	check_xp_pitch(scene)
	check_weapon_pitch(scene)
	await check_weapons(scene,capture)
	await check_sound_modules(scene,capture)
	await check_prism(scene)
	await check_boss(scene,capture)
	await check_finale(scene,capture)
	await check_abilities(scene,capture)
	scene.action("soundcheck")
	check(not scene.score.menu.playing and not scene.score.cue.playing,"Soundcheck plays alone")
	for level in range(1,7):
		scene.key_press(KEY_1+level-1)
		await physics_frame
		await physics_frame
		check(scene.game.level==level and scene.game.arrangement==4,"preview selection")
		var note:=scene.voices[scene.voice_index]
		scene.play_voice("beat2_0_2")
		check(note.stream==(scene.score.synth_hits["beat2_0_2"] if level==1 else scene.music.beat2_0_2),"only Synth lifts the shared bass")
		note.stop()
		var count:=scene.score.LAYERS+int(level in scene.Sim.PULSE_LOOPS)
		for part in scene.score.parts.slice(0,count):
			check(part.playing and part.stream.loop and absf(part.stream.get_length()-16.)<.002,"loop length")
		capture.clear_buffer()
		await create_timer(.35).timeout
		var samples:=capture.get_buffer(capture.get_frames_available())
		var peak:=0.
		for frame in samples: peak=maxf(peak,absf(frame.x))
		print("Track %d  mixer peak %.3f"%[level,peak])
		check(peak>.01 and peak<1.,"audible track %d"%level)
		var trim:=3. if level==scene.Sim.DUBSTEP else 0.
		for part in scene.score.parts:
			if part.playing:
				check(is_equal_approx(part.volume_db,linear_to_db(scene.score.GAIN)+trim),"full mix level for track %d"%level)
		if level==scene.Sim.DUBSTEP:
			for step in [0,4,8,12]:
				var voice=scene.voices[scene.voice_index]
				var key:="beat2_0_%d"%step
				scene.play_voice(key)
				var light: bool=step in [4,12]
				check(voice.stream==scene.music["kick" if light else key],"Aftershock kick selection")
				check(is_equal_approx(voice.volume_db,-6. if light else 0.),"half-time kick balance at the Dubstep level")
				voice.stop()
			for key in ["kick","beat2_0_6","dash","warn"]:
				var voice=scene.voices[scene.voice_index]
				scene.play_voice(key)
				check(is_equal_approx(voice.volume_db,{"kick":0.,"beat2_0_6":-12.,"dash":-3.,"warn":8.}[key]),"Dubstep gain applies only to music "+key)
				voice.stop()
		scene.action("mix1")
		await create_timer(.09).timeout
		check(scene.game.arrangement==1,"preview density")
		if level==scene.Sim.SYNTH:
			check_synth_bass(scene)
			check_synth_grid(scene)
			check(scene.score.parts[0].volume_linear>.1 and scene.score.parts[2].volume_linear<.001,"drum intro leaves Synth pad silent")
			await check_synth_texture(scene,capture)
		else:
			var drums:=scene.score.parts[0]
			var bass:=scene.score.parts[1]
			var prefix:="riot" if level==scene.Sim.ORCHESTRA else str(level)
			check(drums.stream.resource_path.ends_with(prefix+"_1.ogg") and drums.volume_linear>.1,"percussion comes first")
			check(bass.stream.resource_path.ends_with(prefix+"_0.ogg") and bass.volume_linear<.001,"no bass under the drum intro")
			scene.action("mix2")
			await create_timer(.09).timeout
			check(bass.volume_linear>.1 and drums.volume_linear>.1 and scene.score.parts[2].volume_linear<.001,"bass joins the drums before texture")
	var cursor:=scene.game.song_frame
	scene.key_press(KEY_TAB)
	check(scene.game.song_frame==cursor and scene.game.arrangement==2,"retain phrase and density")
	check(not scene.game.baked_beat() and scene.score.part_count==4 and scene.score.parts[0].stream.resource_path.ends_with("6_1.ogg"),"Orchestra keeps its live hits")
	for name in ["overdrive","pressure","rivet","furnace","riot"]:
		scene.key_press(KEY_TAB)
		check(scene.game.song_frame==cursor and scene.game.arrangement==2,"retain phrase and density")
		check(scene.game.baked_beat() and scene.score.part_count==5,"solo pulse replaces live hits")
		for i in 5:
			var part:=scene.score.parts[i]
			check(part.stream.resource_path.contains("/"+name+"_") and part.stream.loop and absf(part.stream.get_length()-16.)<.002,"finale loops "+name)
			check((part.volume_linear>.1)==(i in [0,1,4]),"finale bass mix")
	scene.action("finale")
	scene.key_press(KEY_RIGHT)
	await physics_frame
	await physics_frame
	check(scene.game.level==1 and scene.score.level==1 and scene.score.parts[0].playing,"wrap to Synth with its pad")
	scene.key_press(KEY_ESCAPE)
	check(scene.game.state=="home","leave soundcheck")
	scene.action("start")
	scene.game.level=3
	scene.game.start_room()
	await create_timer(.08).timeout
	scene.action("pause")
	for part in scene.score.parts.slice(0,scene.score.part_count): check(part.stream_paused,"pause freezes the score")
	scene.action("pause")
	for part in scene.score.parts.slice(0,scene.score.part_count): check(not part.stream_paused,"resume score")
	# Advance exact ticks without the frame scheduler to measure gain ramps.
	scene.set_physics_process(false)
	var g:=scene.game
	g.arrangement=0
	var drums:=scene.score.parts[0]
	var full:=scene.score.GAIN
	for i in scene.Sim.QUARTER:
		g.frame+=1
		scene.score.follow(g,false)
	check(absf(drums.volume_linear-full*.5)<.002,"one beat into two-beat release")
	scene.action("pause")
	scene.score.follow(g,false)
	check(absf(drums.volume_linear-full*.5)<.002,"pause holds the current fade")
	scene.action("pause")
	for i in scene.Sim.QUARTER:
		g.frame+=1
		scene.score.follow(g,false)
	check(drums.volume_linear<.002,"two-beat release completes")
	g.arrangement=1
	for i in scene.Sim.QUARTER/2:
		g.frame+=1
		scene.score.follow(g,false)
	check(absf(drums.volume_linear-full*.5)<.002,"one-beat fade in")
	scene.score.follow(g,true)
	check(drums.volume_linear<.002,"mute cuts a fade immediately")
	# A card choice holds the set's groove at reduced gain.
	scene.set_physics_process(true)
	g.draft()
	await create_timer(1.2).timeout
	capture.clear_buffer()
	await create_timer(.55).timeout
	var menu_peak:=0.
	for sample in capture.get_buffer(capture.get_frames_available()):
		menu_peak=maxf(menu_peak,absf(sample.x))
	print("Upgrade menu mixer peak %.4f"%menu_peak)
	check(scene.score.level==g.level and menu_peak>.01,"the track continues through the draft")
	check(is_equal_approx(drums.volume_db,linear_to_db(full)-4.) and scene.score.parts[1].volume_linear<.001,"quiet drum mix holds through the draft")
	scene.action("mute")
	await create_timer(.2).timeout
	capture.clear_buffer()
	await create_timer(.55).timeout
	var silent:=true
	for sample in capture.get_buffer(capture.get_frames_available()):
		if absf(sample.x)>.0001: silent=false
	check(silent,"mute silences the draft backing")
	scene.action("mute")
	# Decode entire loops after the live checks so this work can't stall their timers.
	check_groove(scene,scene.Sim.DARK_BREAKBEAT,"blue_note")
	check_groove(scene,scene.Sim.DUB_TECHNO,"shredder")
	check_murk(scene)
	scene.action("home")
	check(scene.score.level==0,"stop score")
	AudioServer.remove_bus_effect(0,0)
	scene.free()
	# Give the audio thread real time to release stopped streams after decoding.
	var until:=Time.get_ticks_msec()+200
	while Time.get_ticks_msec()<until: await process_frame
	print("Score failures: ",failures)
	quit(int(failures>0))
