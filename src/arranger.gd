extends RefCounted
## Decides how much of each track plays and cues the live sequencer. One
## instance per room. It reads the simulation, then writes only the current
## arrangement and sound events. src/score.gd plays the result.
const Sim=preload("res://src/simulation.gd")
# Track 6 plays the first arrangement. The rest are Soundcheck auditions.
const FINALES:=["riot","orchestra","overdrive","pressure","rivet","furnace"]
var finale_index:=0
var threats:=0. # Averaged over the current bar.
var kills_before:=0
var quiet_bars:=0
var boss_downbeat:=0

func begin(g: Sim, continue_song: bool) -> void:
	kills_before=g.kills
	if g.boss:
		if not waiting_for_boss(g): boss_beat(g)
	elif not continue_song or g.wave==0:
		g.arrangement=mini(room_mix(g),mix_limit(g))
	# A mid-bar pick holds the previous set's mix until the next downbeat.
	elif g.song_frame%Sim.BAR==0:
		advance(g)

func next_finale() -> void:
	finale_index=(finale_index+1)%FINALES.size()

## Building the mix

# The least a room plays, even when the player clears the arena.
func room_mix(g: Sim) -> int:
	# Riot's lead carries its tune, so The Maestro never holds it back.
	if g.boss: return Sim.Mix.FULL if g.level in [Sim.SYNTH,Sim.ORCHESTRA] or g.raging() else Sim.Mix.TEXTURE
	if g.mode.odd_time: return mini(Sim.Mix.FULL,Sim.Mix.DRUMS+g.bar_number/4)
	if g.wave>=2: return Sim.Mix.FULL
	if g.wave==1 and g.set_count()==2:
		if g.level!=Sim.SYNTH or 4*g.xp>=3*g.xp_goal(): return Sim.Mix.FULL
	return Sim.Mix.DRUMS+g.wave+int(2*g.xp>=g.xp_goal())

# The most a room plays, however busy it gets.
func mix_limit(g: Sim) -> int:
	if g.mode.odd_time or g.wave>=2: return Sim.Mix.FULL
	if g.level==Sim.SYNTH:
		# A fast Quick Start clear can cross into set two during the intro.
		# Count the opening drums on the song clock and the next phrases
		# in combat time so a long draft can't rush the pad or melody.
		if g.song_frame<4*Sim.BAR: return Sim.Mix.DRUMS
		if g.wave==0 or g.frame<3*Sim.BAR: return Sim.Mix.BASS
		if not g.mode.quick or g.frame<6*Sim.BAR: return Sim.Mix.TEXTURE
		return Sim.Mix.FULL
	if g.wave==0:
		var bars:=g.frame/Sim.BAR
		return Sim.Mix.DRUMS+int(bars>=2)+int(bars>=5)+int(bars>=10)
	return Sim.Mix.FULL

# Average the threats over the actual bar, including shortened bars.
# A volley can add pressure without a single burst dominating the mix.
func listen(g: Sim) -> void:
	if g.state!="play" or g.boss or g.step<=0: return
	var present:=g.mobs.size()+g.incoming.size()+.5*mini(8,g.bullets.size())
	threats+=present*Sim.STEP/(g.bar_length if g.mode.odd_time else Sim.BAR)

# Add or drop at most one layer at the start of each bar.
func advance(g: Sim) -> void:
	# A kill still counts for this bar, even if the screen is empty on beat one.
	var intensity:=threats+(g.kills-kills_before)
	# A normal crowd grows with the track. Scale kills and projectiles with
	# it, including the lower thresholds used to release a layer.
	if g.level>Sim.SYNTH:
		intensity/=1.+.2*(g.level-1)+(.25 if g.mode.quick else 0.)
	threats=0.
	kills_before=g.kills
	var base:=Sim.Mix.DRUMS+g.wave
	var rise:=base+int(intensity>=2)+int(intensity>=5)+int(intensity>=9)
	# Lower thresholds on the way down prevent oscillation at the boundary.
	var hold:=base+int(intensity>=1)+int(intensity>=3)+int(intensity>=6)
	var minimum:=room_mix(g)
	# Neither XP nor a burst of kills should bypass the opening phrases.
	var target:=mini(mix_limit(g),maxi(minimum,rise))
	if g.wave>=2:
		g.arrangement=Sim.Mix.FULL
	elif g.arrangement<target:
		# Even a fast first clear gets a bar of bass before the next layer.
		g.arrangement=mini(Sim.Mix.FULL,g.arrangement+1)
	if g.arrangement>maxi(minimum,hold):
		quiet_bars+=1
		if quiet_bars>=2:
			g.arrangement-=1
			quiet_bars=0
	else:
		quiet_bars=0

## Bosses

func waiting_for_boss(g: Sim) -> bool:
	return g.boss!=null and g.song_frame<boss_downbeat

func boss_beat(g: Sim) -> void:
	g.arrangement=room_mix(g)
	var elapsed:=g.song_frame-boss_downbeat
	if elapsed==0: g.enemy_sound(g.boss,true)
	# Anchor later accents to the entrance, even on an odd-numbered bar.
	if g.level not in Sim.BOSS_LOOPS and elapsed%(2*Sim.BAR)==0: g.sound("boss_accent")

# Soundcheck displays a boss but always plays the normal track.
func finale_mix(g: Sim) -> String:
	if g.level!=Sim.ORCHESTRA: return ""
	return FINALES[finale_index if g.state=="soundcheck" else 0]

## Live sequencer

# The pulse loops also carry the scoring kick across choices and victory.
func baked_beat(g: Sim) -> bool:
	# Synth keeps its live sequencer for variable-length bars and solo kick.
	if g.level==Sim.SYNTH: return not g.mode.odd_time and g.arrangement!=Sim.Mix.KICK
	if finale_mix(g)=="orchestra": return false # The old backing has no drums.
	return g.level in Sim.PULSE_LOOPS or (g.state=="play" and g.boss!=null and not waiting_for_boss(g) and g.level in Sim.BOSS_LOOPS)

# Runs on every sixteenth.
func step(g: Sim) -> void:
	if g.mode.odd_time:
		odd_step(g)
		return
	if g.state=="play":
		if g.boss and g.step%4==0 and not waiting_for_boss(g):
			boss_beat(g)
		elif not g.boss and g.step%16==0:
			advance(g)
	if not baked_beat(g): synth_step(g,g.step,g.arrangement)

func odd_step(g: Sim) -> void:
	var subdivision:=g.bar_tick()/Sim.STEP
	var length:=g.bar_length/Sim.STEP
	if subdivision==0: g.sound("one")
	# Use the synth's pickup instead of an extra kick in the long group.
	if subdivision>=length-2: subdivision+=16-length
	synth_step(g,g.bar_number*16+subdivision,g.arrangement)

func synth_step(g: Sim, index: int, mix: int) -> void:
	var subdivision:=index%16
	if mix==Sim.Mix.KICK:
		if subdivision%4==0: g.sound("kick")
		return
	if mix==Sim.Mix.DRUMS:
		# The quarter hits include the backbeat on two and four. Only the
		# last offbeat hat is free of the pitched bass sample.
		if subdivision%4==0: g.sound("beat0_0_%d"%subdivision)
		elif subdivision%4==2: g.sound("beat0_0_14")
		return
	var phrase:=(index>>5)%4
	if subdivision in [1,9]: return
	if subdivision==5 and mix<Sim.Mix.TEXTURE: return
	if subdivision in [3,7,11] and mix<Sim.Mix.FULL: return
	g.sound("beat%d_%d_%d"%[mix-Sim.Mix.BASS,phrase,subdivision])
