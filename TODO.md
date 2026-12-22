# Sixtrack work list

## Next playtest

- [x] Make four beats the default, add one chamber at the start of each new Standard track and reward manual offbeats with wider repeats.
- [x] Enable timing from the first bar, let players pluck timed trails, reward turns and dash launches, and expose tank cores on two and four.
- [ ] **Try the first pluck in Standard.** Fire across the stage, strafe away and reverse on the &. Can a player tell when to cross the trail and when to dash through it? Check whether they notice the extra note without losing the kick, including with reduced effects. Can a new player discover a pluck without a hint and reproduce it deliberately?
- [ ] **Compare timing with rapid input.** Try Override, a six-round Quick Start crowd and a moving boss without God Mode. Check whether firing on two and four feels worthwhile against tanks, and whether dashing on each kick makes it too easy to avoid damage. Try Focus, Saber and a Vinyl build. Check whether the shorter dash recovery and stronger parries make Saber too safe.
- [ ] Listen for a four-kick pattern with two extra offbeats. Check whether players notice the mint cue and can reclaim one pitch deliberately.
- [ ] **Check the opening with a new player.** Watch whether they discover how to reclaim shots, collect expiring notes and use Shift without opening Controls. Note where they get stuck.
- [x] **Measure each XP bar separately.** The [pacing check](README.md#verify-and-export) reports opening set medians for Standard and Quick Start. The minimum after the first bar is 20 XP.
- [ ] **Check later pacing with God Mode off.** Record set times, missed orbs and boss times for both modes. Use roughly 2–4 minutes per track as a starting point. Flag long stretches spent collecting the last few notes. The [run log](README.md#replay-a-reported-run) records these for every attempt.
- [ ] **Compare Pulse builds.** Pass on all three module offers in one run. In another, install a chip after each of bosses 1, 3 and 5. Check that each pickup changes the full rack, including rounds unlocked later. Compare automatic cycling with choosing the next round by number.
- [ ] **Tune movement from playtest feedback.** Check short taps, tight turns, wall slides and dash exits. Pay particular attention to Press recoil and focused Buckshot.
- [x] **Clarify progression labels.** Filling the XP bar shows “Set Complete” and defeating a boss shows “Track Complete.”

## Next content phase

- [x] Implement [Pulse modules](WEAPON_MODULES.md) with a dedicated pool, one shared weapon, a three-chip limit and a separate reward screen. Test passing and persistence in the campaign and Full Rush.
- [x] Cover all 42 loadouts in combat tests, including focus and reversed install order for the four-beat campaign.
- [ ] Playtest whether players can predict a repeat after hearing one bar of a layered weapon. Check if the last module comes early enough to enjoy it.
- [x] **Expand basic upgrades.** All [16 basic upgrades](README.md#reward-cards) have five tiers. Each draft offers a higher tier when possible. Boss relics stay unique.
- [ ] **Expand relics.** Five rewards draw from seven relics. Test new combinations with Double Time, Fracture and Crossfire in a six-round build.
- [x] Give each reward a name and a one-line effect. Check that both fit on the sleeve and in Pause.

### Basic upgrade playtests

- [x] Move the dash bonuses from Glide and Razor to Stretch and Rewind. Test both dash modes and check XP pickup along a dash.
- [x] Exclude XP cards from Full Rush. Test XP pickup radius, expiry, pauses and set completion.
- [x] Check Tap with overlapping Buckshot pellets, Double Time and Fracture. Count each target once per strike and keep healing rolls independent of spawn and draft randomness.
- [ ] Track healing per set with Tap. Compare the new base dash range and cooldown with an upgraded build against The Conductor.

### Pulse and reward presentation

- [x] Draw idle weapon attachments, including a split muzzle for Fracture, a second emitter for Double Time and a coil that lights before an Overdrive repeat.
- [x] Give Pulse a bright core, Fork moving barrel tips and Press a first-hit ring. Draw the reclaimable portion beyond a blocked hit as a faint line.
- [x] Keep reward hover silent and remove the before-and-after diagrams.
- [ ] Ask players what changed after trying their new reward. Look for rewards that still feel indistinguishable after a full set.
- [x] Check the stress scene with 36 paths across six Fork + Buckshot + Rattle rounds with stacked upgrades and enemy bullets in full and reduced effects. Capture both scenes with the game's screenshot tool.
- [x] Synthesize chamber-specific weapon sounds and check the mixer peak with six simultaneous upgraded repeats.
- [ ] Ask playtesters to identify the repeat, the kick and danger cues by ear when several upgrades are active.

### Module balance

- [x] Compare all 42 loadouts against stationary crowds with tanks and the moving Conductor in [Weapon Lab](README.md#weapon-lab). Record clear times, hits taken, rounds reclaimed and time spent empty.
- [ ] Check whether Fork rewards careful aim, Rail keeps a niche against crowds and Press remains useful when a boss moves away. Repeat with Shift held.
- [ ] Stack Rattle and Vinyl with Double Time and Fracture. Test Fork and Buckshot together with Crossfire in reduced effects. Check audio and bullet visibility at six rounds.
- [ ] Tune one variable at a time in [Pulse](src/pulse.gd) or [combat](src/simulation.gd). Check that passing can still be a reasonable choice.

### Enemy variety

- [x] Sync movement pulses, gunner shots, boss volleys and warnings to the [music](README.md#enemy-rhythm).
- [x] Playtest the new rhythm before adding enemies. Check whether the pushes feel subtle, gunners give enough warning and the boss cues match the music with full and reduced effects.
- [x] Map the [enemy roster and armour progression](README.md#enemy-progression) across all six tracks.
- [x] Add a flanker that circles, signals its approach and charges on the downbeat.
- [x] Add a directional shield carrier and test flanking repeats with Pulse and Rail.
- [x] Link nearby attackers to an amplifier and interrupt the boost when it dies.
- [x] Introduce each specialist alone in Standard and Quick Start. Check silhouettes, warning times, spawn combinations and XP drops.
- [x] Check specialist combinations in Blitz when that mode is playable.

### Boss Rush

- [x] Add [Full Rush and single-boss practice](README.md#boss-rush), loadout selection and instant retries.
- [x] Give bosses 2–6 distinct attacks and later phases. Keep The Conductor's original warning band.
- [ ] **Playtest Warm in The Conductor’s fight.** Listen for the bass change at three seconds, then try it with six shots looping. Does it feel part of the song and give enough warning to move clear?
- [x] Playtest Bite in Prism’s fight.
- [ ] **Check Bite with six shots looping.** Can you hear the sharper offbeats at the split and still follow each shot through the reunion?
- [x] Playtest Glow in Blue Note’s fight.
- [ ] **Check Glow with six shots looping.** Try both columns and rows with the extra snare hits.
- [x] Playtest Serrate in Shredder’s fight.
- [ ] **Check Serrate with six shots looping.** Does the full distortion leave room for the individual notes when Shredder charges every bar?
- [ ] **Playtest Murk over Low Tide in Aftershock’s fight.** Can you hear push versus pull before the ring launches? Try six looping shots and listen for the second ring below half health.
- [ ] **Listen to The Maestro’s last phase in Practice.** The attacks no longer have their own sounds. Can you read Shredder’s lock and the push or pull from the markings alone, and hear the kick and individual pitches with six shots looping?
- [ ] Playtest the visibility of Prism's core, Shredder's charge path and The Maestro's overlapping attacks. Compare practice builds with campaign builds.

### Environmental hazards

- [ ] Prototype a turntable arm that sweeps across one sector. Mark its arc on the floor before it becomes dangerous.
- [ ] Try vents that fire in a repeating rhythm and speaker pulses that push the ship off course. Test each hazard alone before combining it with enemy attacks.
- [ ] Give each hazard distinct warning, active and cooldown states. Make the timing readable with sound muted and reduced effects enabled.
- [ ] Decide how hazards interact with dashes, enemies, bombs and XP notes. Check that players can still reach their trails and collect notes before they expire.
- [ ] Test overlapping hazards and boss attacks for unavoidable damage. Keep a safe escape route, cap simultaneous hazards in Blitz and freeze hazard timers during reward screens.

## Late-game bomb

Give players a scarce, manually triggered screen clear when they’re about to be overwhelmed.

- [ ] Prototype one charge granted after boss 3, with room to carry two. Compare a guaranteed refill after boss 5 with earning a refill through on-beat reclaims.
- [ ] Clear enemy bullets and ordinary enemies immediately. Preserve the player’s looping shots and uncollected XP. Test limited boss damage versus clearing only the threats around the boss.
- [ ] Decide whether bomb kills drop XP, award points or extend the streak. Test a packed arena to make sure one blast can’t refill itself or trivialize a Blitz high score.
- [ ] Add a dedicated input and a charge indicator beside the ammo display. Give the blast a distinct sound and an expanding ring that stays readable with reduced effects. A held button should spend only one charge.
- [ ] Playtest when people spend their last bomb. Check whether it buys enough time to reposition and whether players can distinguish it from the smaller Bass Drop and Backlash blasts.

## Blitz mode

One continuous, score-driven survival run. Keep the arena, music and build in motion until the player dies. No levels, room resets or completion splashes.

- [ ] Add Blitz to the main menu with its own personal best and a one-button retry. Start each attempt with a fresh build and reset the score, streak and resources.
- [ ] Scale spawn rate, enemy mix and attack patterns with survival time. Introduce tougher enemies on musical downbeats. Try occasional bosses that enter the live arena while ordinary enemies keep spawning.
- [ ] Keep expiring XP notes. Use XP milestones to award ammo, upgrades, relics and module choices without clearing the arena. Prototype a brief slow-motion card pick that preserves enemy positions, bullets, looping shots and the beat.
- [ ] Plan for long runs. Decide what XP earns once ammo is full and unique cards run out. Test repeatable upgrades, score bonuses and scarce bomb refills.
- [ ] Build scoring around streaks, loop kills and beat accuracy. Compare risky close-range play with safe passive loops. Check for ways to farm points indefinitely without engaging enemies.
- [ ] Let the soundtrack build and recede with pressure. Bring in genre variations on bar boundaries and keep the basic synth going through choices.
- [ ] Show score, current multiplier, survival time and personal best during play. On death, show the final build and score breakdown. Save Blitz records separately from the main game and exclude God Mode runs.
- [ ] Run a 30-minute stress test with a full build. Track frame times, enemy and projectile counts, audio drift and memory use. Verify that death and retry clear the previous run completely.

## Before launch

### Visual pass on all assets

- [ ] Build a contact sheet of [art assets](art/) and capture every arena, boss phase and menu in game. Mark each asset for retention, revision or replacement. Include the [Phosphor renderer](phosphor/) and [shared effects](shaders/).
- [ ] Review the ship, thrusters, movement trails, module icons and firing effects together. Keep movement direction, aim and the installed modules easy to read during a dash.
- [x] Recolour enemies and redraw bosses, enemy fire, floors and bursts around [one colour for each job](DESIGN.md#keep-combat-readable).
- [ ] **Playtest the redraw.** Can a new player name what each enemy does after one track? Do bullets stand out in a six-round build? Is Prism’s real core now too easy to spot? Try all three palettes, reduced effects and an HDR display.
- [ ] Check the frame rate of the new floor on integrated graphics and in the browser build. It costs about 9% more per frame on the software renderer.
- [ ] Review every enemy and boss at gameplay size. Check silhouettes, attack warnings, hit flashes, armour arcs and shattering in all three palettes.
- [ ] Compare the six grids and animated cores at full mix. Check how the patterns and overlapping ripples affect projectile visibility.
- [ ] Review the logo, app icon, typography, HUD, record sleeves, menus, splashes and results screens. Check alignment, contrast and clipping at multiple window sizes.
- [ ] Check crowded fights with reduced effects on and off. Make sure bullets, XP notes, looping trails and boss warnings remain easy to distinguish.

### Music pass on all six tracks

Revise the placeholder score before launch. Use the opening synth and 120 BPM pulse as the common thread. Audition each arrangement in Soundcheck and during a full fight.

- [ ] **Synth.** Check that the opening backbeat is clear and the bass and pad follow busy and quiet bars. Check that clearing a crowd still feels energetic and the last two Standard sets hold the full mix.
- [ ] **Trance.** Refine the dark reverse bass and acid accents. Keep the melody restrained and leave space for Prism's offbeat spirals.
- [ ] **Dark Breakbeat.** Listen for the scoring kick under the syncopated drums and check that Blue Note’s triplet snare fills leave room for lane warnings.
- [ ] **Dub Techno.** Check that Shredder’s four chord attacks and charge warnings stay distinct from the echoes at low health.
- [ ] **Dubstep.** Check that the main kick and Aftershock’s aimed reply remain easy to follow through the bass movement and second ring.
- [ ] **Playtest Riot as the finale.** It now plays through all of Track 6. Does it feel like a finale after Aftershock? Listen for the individual pitches with six shots looping and for The Maestro’s warnings under the choir. Does the last phase still lift with the full mix playing from the entrance, and does the fight resolve into victory? Press Tab in Soundcheck on Track 6 to compare the other arrangements.
- [ ] Review loop seams, long-run repetition, boss entrances, phase changes, pause and resume, defeat and victory. Check that the current mix carries through every reward screen without an extra downbeat.
- [ ] Listen through a full run. Check that the kick and danger cues stay audible under six looping shots, rapid XP pickups and the transition from relic to module choice.
- [ ] **Playtest the new sound modules.** Can you tell Swell, Ratchet, Slide and Chord apart in a busy fight, and still name the pitch you reclaimed under Chord? Does Swell make you leave a loop running?
- [ ] **Try the sound modules with Saber and Lance.** Can you hear and see each one on a repeat? Only repeats change, so check whether a melee player who dashes back through every cut ever notices them.
- [ ] Check how sound module pickups feel. Does one or two per set leave room to choose a chamber, or do you overwrite a module you wanted while dodging? Is Slide's graze easy to see?
- [ ] Check that The Maestro’s warning, now 4 dB louder, stands out without sounding harsh under a full rack of sound modules.
- [ ] Try the Music, Shots and Warnings levels in Pause. Check the kick and danger cues with Shots turned down, and beat timing with VSync on and off.
- [ ] Check beat calibration on speakers and headphones. Verify that the crosshair, shot bonus and charged reclaim agree after a pause or a long card choice.

### Release checks

- [ ] Decide whether God Mode stays visible in the release. Confirm assisted runs cannot overwrite personal bests.
- [ ] Run the [tests, pacing check and benchmark](README.md#verify-and-export). Verify a fresh Linux export from the title screen through victory, restart and settings reload.
- [x] Display the project version on the title screen. Keep the verified Linux build and gameplay footage together for each playtest.

## Platform milestones to schedule

- [ ] Add a Windows export preset and test on a clean Windows machine.
- [ ] Let players remap keys. Movement and the number row already follow key position on every layout.
- [ ] Add controller aiming, movement and menu navigation. Test an entire run without a mouse.
- [ ] Decide which Steamworks features to support and test Steam Input bindings.
