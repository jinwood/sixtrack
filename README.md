# Sixtrack

Sixtrack Vol. 05 (0.6.0) for Godot 4.8. Import project.godot and press F5. The desktop version has its own local settings and saves independent of the browser playtest.

**Linux playtest** — Run [Sixtrack.x86_64](build/Sixtrack.x86_64) or watch the [24-second gameplay clip](build/Sixtrack-gameplay.mp4). To try a combination right away, open **Boss Rush / Practice**, click up to three Pulse modules, then press **1** for The Conductor. Try Fork, Rattle and Buckshot together. **R** restarts that fight.

See the [work list](TODO.md) for playtest priorities, planned content and release checks.

## Soundcheck

Choose **Soundcheck** from the main menu to audition the six tracks. Click a track or use 1–6 or the arrow keys. Click the five bars on the right to hear the pulse through the full mix. Escape returns to the menu.

| Track | Style | Boss | Musical cue |
| --- | --- | --- | --- |
| 01 | Synth | The Conductor | The original rotating volley on the downbeat |
| 02 | Trance | Prism | Offbeat spirals over distorted reverse bass and a gated acid line |
| 03 | Industrial 8-bit | Blue Note | Aimed fans on the pulse-wave riff and metal strikes |
| 04 | Metal | Shredder | Bursts on the guitar riff |
| 05 | Dubstep | Aftershock | A ring on the half-time snare and an aimed reply |
| 06 | Orchestra | The Maestro | Alternating rings and fans over the opening harmony |

Each genre has matching enemy shells, a movement rhythm, a boss housing and a turntable lighting pattern.

## Boss Rush

Choose **Boss Rush / Practice** on the title screen. Press **Enter** for Full Rush or **1–6** to practise a single boss. For single fights, toggle modules under Boss Select before choosing a boss. Click a selected module again to remove it. Rounds cycles from one to six. Full Rush always starts with unmodified Pulse. F8 toggles God Mode. Both modes leave your campaign personal best alone.

Full Rush starts with three Pulse rounds. After each of the first five wins you choose an upgrade and a relic. Bosses 1, 3 and 5 also offer a Pulse module on a separate screen. Each new boss restores full health and adds one round up to six. Press **R** to retry the current fight with your starting build and score for that fight. Pause to return to Boss Select.

| Boss | What to watch for |
| --- | --- |
| The Conductor | Move out of the horizontal band before the downbeat. |
| Prism | Prism starts alone for at least four seconds. Two slightly translucent reflections split off for ten seconds, then fuse back into the core for four seconds. Look for a warm glint in the central triangle. Only the real core reacts to hits, sending a gold pulse out to its crystal tips. You can damage it throughout the fight. |
| Blue Note | Clear the red lanes before the lights from both ends meet in the middle. At low health the grid alternates columns and rows. |
| Shredder | The dashed amber path tracks you for one beat. Step aside when it turns solid red. The burning trail fires sideways from each pair of chevrons. Below half health, Shredder charges every bar. |
| Aftershock | Watch the pull and push arrows and dash through the expanding ring. A second ring follows at low health. |
| The Maestro | Prism's copies fire alongside the centre core as Blue Note's lanes charge. Below two-thirds health, dodge Shredder's dash and slip between the trail shots before the Conductor's horizontal sweep. In the last third, Aftershock's waves push or pull you as the lanes fire. |

## Play

Start Run drops straight into the arena with Pulse and one round. Every shot repeats until you dash across its trail. A lit pip on the ship means a loaded round. A hollow one means that round is looping. Quick Start begins with six Pulse rounds and plays two sets per track.

The heart in the upper left shows your current and maximum HP. **LOW HP** appears in amber at two HP and red at one. When you take damage, the arena border turns red and **−1 HP** appears beside the ship. Both cues stay visible with reduced effects.

**Fill the XP bar to clear each set.** Each enemy you defeat drops a green note worth one XP. Walk or dash within 36 units to collect it within six seconds. Antenna extends the radius to 54 units and Sustain gives you nine seconds. The ring around the note shows its remaining time and turns gold for the final 1.5 seconds. Missed notes expire, collected XP stays banked for that set, and enemies keep spawning. Boss fights have a health bar instead of XP.

Each full XP bar triggers a one-second **Set Complete** splash showing the set name and XP total. The reward or boss introduction follows automatically. The first track of a standard run follows this sequence.

| Clear | Reward | Next |
| --- | --- | --- |
| Intake | +1 round | Override |
| Override | Choose an upgrade | Feedback |
| Feedback | +1 round | Redline |
| Redline | Choose an upgrade | The Conductor |
| The Conductor | Choose a relic, then install a Pulse module or pass | Next track |

The Chamber display lasts 1.5 seconds and advances automatically. Each new round lets Pulse sustain one more looping shot. Latch is always offered in the first upgrade draft. Cards accept input half a second after they appear.

Tracks 2–6 each offer **one upgrade halfway through their sets**. You get to use the upgrade before the boss arrives. After each boss, a 1.5-second **Track Complete** screen shows your progress through the six tracks. It advances automatically to a relic choice on tracks 1–5 and to victory after The Maestro.

### Pulse modules

Pulse stays with you for the whole run. Each unmodified shot and repeat stops at the first enemy. A dash across the trail beyond a hit still reclaims the round.

| Reward | When | Where it appears |
| --- | --- | --- |
| Basic upgrade | Seven set rewards in the campaign, or after bosses 1–5 in Full Rush | Record sleeve and upgrade icons |
| Relic | After each of the first five bosses | Gold-marked record and a gold ring in Pause |
| Weapon module | After the relic from The Conductor, Blue Note and Aftershock | **Modify Pulse** screen with chips and three sockets |

Each module offer has three different unowned choices. Click a chip or press **1–3** to install it. Click **Pass** or press **0** to leave Pulse as it is. A pass spends that offer. The next module choice still comes at the usual boss. Your relic stays equipped either way.

Fork, Press, Rail, Rattle, Vinyl and Buckshot can combine in any order. The sockets beside Pulse in the HUD and Pause show your current modules. Every trigger uses one round and kicks once. Each repeat keeps the original aim and focus. Dash across any branch to reclaim the whole round. A fresh run clears the sockets.

For tuning, examples and interaction rules, see the [Pulse playtest notes](WEAPON_MODULES.md) (spoilers).

### Reward cards

Seven campaign drafts each offer three basic upgrades you don't own. There are 16 basic upgrades and seven relics. Each can be taken once, including Shell. Full Rush omits the two XP cards.

Each upgrade or relic card shows a record, a name and a cryptic line. Hover highlights the record. Pause shows the same lines for the rewards you own.

<details>
<summary>Upgrade and relic effects for playtesting (spoilers)</summary>

| Upgrade | Effect |
| --- | --- |
| Latch | Hold to keep firing. Only the first shot of a burst can earn a beat bonus. |
| Glide | Move 22% faster. |
| Razor | Deal two damage to each enemy you dash through. |
| Hook | Double trail reclaim distance from 15 to 30 units. |
| Stretch | Extend dash range from 150 to 210 units in both targeting modes. |
| Rewind | Reduce dash cooldown from 0.75 to 0.45 seconds. |
| Antenna | Collect XP notes from 50% farther away, including along a dash. |
| Sustain | Keep XP notes for nine seconds. The final 1.5 seconds still show in gold. |
| Drag | Slow non-boss enemies by 15%. Bullets, attacks and music keep their timing. |
| Shell | Gain two max HP and repair up to three HP immediately. |
| Tap | Each enemy struck by a shot or repeat gives a 1% chance to repair one HP. All branches, waves, discs and Fracture beams share one roll per enemy per strike. Chain hits and explosions don't roll. |
| Anchor | Reduce recoil by 40%. With Shift held, 24% of the normal kick remains. |
| Capacitor | Hold a reclaim charge through the next two beats. |
| Lead In | Firing from a full magazine adds one damage to the initial hit. |
| Aperture | Widen the initial shot by 50%. |
| Overdrive | Widen repeats and add one damage. |

| Relic | Effect |
| --- | --- |
| Bass Drop | On-beat shots damage nearby enemies and clear incoming bullets around you. |
| Double Time | Every trail fires twice per bar, one second apart. |
| Gravity | Trails pull nearby enemies into the firing line before each repeat. |
| Backlash | Reclaim a round to blast nearby enemies and erase incoming shots. |
| Fracture | Repeats add two piercing side beams that deal one damage each. |
| Relay | The first direct hit on each enemy per strike arcs to a nearby enemy for one damage. |
| Crossfire | A repeating round can trigger one explosion per other round it crosses, shared across its paths and waves. |

Watch the muzzle for a gold tip when Lead In is ready, a split barrel for Fracture and a coil that lights before Overdrive repeats. Double Time adds a second emitter and a higher accent on the extra repeat. The outer barrels follow your focus angle. Press marks first hits with a gold ring. The faint trail beyond a hit or shield is still reclaimable.

</details>

### XP goals

| Track | Standard XP goals | Quick Start XP goals | Standard run |
| --- | --- | --- | --- |
| 1 · Synth | 10, 22, 28, 32 | 6, 20 | Ammo, upgrade, ammo, upgrade, boss |
| 2 · Trance | 30, 32, 34, 36 | 96, 97 | Ammo, upgrade, ammo, fourth set, boss |
| 3 · Industrial 8-bit | 100, 101 | 116, 117 | Upgrade, final round, boss |
| 4 · Metal | 118, 119 | 136, 137 | Upgrade, second set, boss |
| 5 · Dubstep | 138, 139 | 156, 157 | Upgrade, second set, boss |
| 6 · Orchestra | 158, 159 | 176, 177 | Upgrade, second set, boss |

Quick Start has two sets per track, with upgrades after both sets in Synth and after the first set in later tracks. Its faster spawns and six starting rounds support larger XP goals. Bars above 20 XP have dividers every five notes, or every ten above 60. Tracks 2–6 aim for roughly two to four minutes including the boss. Collection speed determines when each set ends.

Ammo capacity, modules, upgrades, relics, health and score carry over.

The basic synth keeps playing through boss collapses, completion screens, ammo rewards, card choices and boss introductions. It drops 4 dB in the menus. The next room picks up the same phrase, with attacks and shot timing following the continuing beat. Pause freezes the clock.

The opening mix follows the initial crowd. One living enemy calls for bass, then 2, 4 and 6 call for increasingly dense patterns. The game samples the crowd on every kick and adjusts the mix by at most one layer per bar. Three or more busier beats add a layer. All four beats must be quieter to remove one. In tracks 2–6, parts fade in over one beat and out over two. Boss entrances and rage cues bypass the wait. The boss keeps the rhythm active even when alone. Tempo stays at 120 BPM. Beat scoring starts after 14 seconds or on entering the second set, whichever comes first. Quick Start enables it immediately.

| Input | Action |
| --- | --- |
| WASD / arrows | Accelerate and steer |
| Hold Shift | Brake, reduce recoil and tighten spread |
| Mouse / left click | Aim / shoot |
| Right click / Space | Dash toward cursor and reclaim trails |
| F | Shoot nearest enemy |
| 1–3 on a choice screen | Pick an upgrade, relic or module |
| 0 on Modify Pulse | Pass on this module offer |
| P / Escape | Pause, resume or leave a menu |
| M / G | Mute / fullscreen |
| F3 / F4 | FPS overlay / cycle frame limit |
| F5 | Toggle VSync |
| F6 | Toggle full or reduced visual effects |
| F7 | Toggle Dash to cursor |
| F8 | Toggle God Mode for testing |
| F9 | Skip the current set or boss during play. Disables personal best for this run. |
| [ and ] | Adjust beat timing by 5 ms |

God Mode is available from Controls, Pause or F8. It blocks damage from collisions, projectiles and boss attacks. It stays on across tracks and retries until turned off or the game closes. Runs that used God Mode keep their score but cannot update the personal best, even if you turn it off mid-run.

**Press F9 during a fight** to jump straight to the next choice or fight. You receive the usual set rewards, including ammo and healing. Pick upgrades, relics and modules yourself. Skipping the final boss ends the run. Skipping marks the run as a test even with God Mode off. Start a fresh run to compete for a personal best again.

Every dash travels up to 150 units, or 210 with Stretch. The base cooldown is 0.75 seconds from launch. By default Space follows your aim. Turn on Dash to cursor with F7 to target the pointer even after using F to shoot the nearest enemy. A nearer target shortens the dash. The target is fixed at launch.

### Movement and shooting

Tap a direction to nudge the ship a short distance. Hold to reach cruising speed and coast on release. Steer up to 90 degrees to carry speed through a bend. Press the opposite direction to brake faster. The twin blue trails follow your path independently of where you aim. Keep steering along a dash as you land to carry extra speed, or release movement before landing to stop at the endpoint. Dashing cancels incoming momentum.

Each shot kicks the ship away from the target. Buckshot increases recoil and Press has the strongest kick. Fire behind you for a burst of speed or shoot ahead to scrub speed. Repeats stay anchored and never push the ship.

**Hold Shift to focus.** You brake into a slow strafe at 45% speed with 60% less kick. The sight extends and spread angles narrow by half. Repeats keep the angles you fired with. Release Shift for a wider sweep or a running dash exit.

### Beat bonuses

Click on the kick for one extra damage on a shot and all its repeats, once per beat. **Dash through a trail on the kick** to clear the firing delay and charge your next shot. Time the crossing itself. Gold crosshairs and the CHARGED meter show how long you have, through the end of the next kick's timing window. Reclaiming several trails gives one charge.

The charge adds one damage to the initial hit, including a Latch shot. For example, reclaim on one kick and click Pulse on the next to deal three damage up front and two on each repeat. Holding the trigger spends the charge as soon as Latch can fire, so release it to save the shot for the beat.

Both bonuses use the same ±85 ms timing window once beat scoring begins. Increase the offset in the pause menu if sound reaches you late. The crosshair highlights the adjusted timing window. The beat strip follows the music.

### Enemy rhythm

Watch for a closing ring and listen for a rising chime. Enemies form at random points on the deck over half a beat (0.25 seconds). The ring is harmless and shots pass through it. If you’re within 168 units when the ring closes, it shows a pause symbol. The enemy appears at that same spot when you move clear. Reinforcements start on sixteenth notes. At peak density, new rings appear every three sixteenths (0.375 seconds) in both modes.

Each enemy has a quiet sound that pans with its position and gets louder near the ship. Bugs and gunners tick on every beat. Tanks, shields and flankers accent beats 1 and 3, darts answer on 2 and 4, and amplifiers pulse on 1 and 2. Bosses keep their own entrance paths and sound on each volley.

Enemies glide between short pushes. Bugs push on every beat, tanks on beats 1 and 3, and darts on beats 2 and 4. Listen for extra accents from the track, especially the guitar in Metal and the half-time snare in Dubstep.

Gunners move on the beat to find their preferred range. Watch the gold ring fill. A white aiming mark appears one beat before the shot and the gunner briefly stops moving. Each gunner fires every five beats. New gunners take the least crowded beat available. Projectiles travel at a steady speed after launch.

Bosses follow the accents in the [Soundcheck table](#soundcheck). Their ports wind up before each volley. Reduced effects keep the attack cues visible. Beat calibration adjusts player input timing only.

### Enemy progression

Standard spaces out arrivals in Synth. Enemies move 20% slower in Synth sets and 10% slower in Trance sets than their Quick Start counterparts at the same pressure. Armour plates show the extra hits a basic enemy can take. Each kill still drops one XP note outside boss fights.

| Track | Bug HP | Dart HP | Gunner HP | Tank HP | Encounter |
| --- | ---: | ---: | ---: | ---: | --- |
| Synth | 1 | 1 | 2 | 3 | Start with bugs. Standard delays darts until 30 seconds into Intake and guns until 22 seconds into Override. |
| Trance | 1 | 1 | 2 | 3 | Flankers circle the ship and lock a path two beats before charging. Change direction once the line appears. |
| Industrial 8-bit | 2 | 1 | 2 | 4 | Shield carriers block incoming beams from the front for three beats per bar. Flank them, set a loop behind them or shoot on beat four. |
| Metal | 2 | 1 | 3 | 4 | Amplifiers speed up linked attackers by 45% for the first two beats of each bar. Destroy the purple hub to break the links. |
| Dubstep | 2 | 2 | 3 | 5 | Mix up to two specialist roles. Keep a path clear to reclaim shots around shields. |
| Orchestra | 3 | 2 | 4 | 6 | The toughest armour makes beat bonuses and repeated hits particularly useful. |

Each new specialist starts alone for two seconds on its debut track. Later specialists replace bug spawns. Boss reinforcements use only the four basic types. After the first reinforcement, they arrive every 2.5 seconds in Standard and every 2 seconds in Quick Start.

## Simulation and rendering

Open the pause menu to change video settings. The game saves each change immediately. The default is uncapped, with VSync off. The two settings are independent. Turning off VSync preserves your frame limit. The monitor and compositor may still impose a limit. Frame limits include 60, 90, 120, 144, 165, 200, 240 and 360. The simulation expects 120 physics ticks per second. One quarter note takes 60 ticks. One bar takes 240 ticks. Keep the physics project setting aligned with Sim.HZ.

- src/simulation.gd owns combat, chamber timing, seeded spawns, upgrades, the boss and timeline. Input actions fire immediately and the fixed step advances motion and repeats.
- src/encounter.gd tracks boss reflections, lane strikes, charges and shockwaves. Their geometry and timers also drive the warnings in src/arena.gd.
- src/catalog.json keeps the six weapon modules in a separate pool from the basic upgrades and relics.
- src/pulse.gd resolves module combinations and holds each strike’s wave and contact data. src/simulation.gd advances that state at 120 Hz and deals modules independently of the spawn and relic random stream.
- src/controller.gd handles input, local configuration, audio pooling, sampling interpolation and benchmarks. All six tracks sequence the same individual samples rendered from the browser synth. src/score.gd mixes four additional looping stereo parts per later track. They run together for eight bars, including when a part is silent, and resynchronize after a stall. The scoring kick stays on the simulation clock. Playback is not sample accurate.
- src/arena.gd interpolates player, enemy and projectile positions between snapshots. Effects use a separate RNG, so drawing extra frames does not change the run.
- src/lighting.gd manages up to 36 beam lights across six shots, six most recent flashes, up to 65 scorch marks, and a circular pool of 3,072 GPU sparks. shaders/foundry.gdshader shades the steel surface, moves the smoke and synchronizes the turntable lights to the kick. shaders/sparks.gdshader animates flying debris against a clock that freezes during pause.
- F6 cuts spark density and peak brightness, disables shake, shock distortion, smoke puffs and loose fragments, and preserves warning bands, enemy shots and reload markers.
- src/timbre.gd synthesizes and caches stereo layers for the six chamber pitches. The original samples and their new layers use a dedicated pool. Enemy sounds have a separate pool of positional players with lower gain for simultaneous cues. Simultaneous chain and crossing accents are grouped to leave room for warnings and the beat.
- src/preview.gd draws record sleeves for upgrades and relics, plus the separate module sockets and chips. shaders/motor.gdshader drives the boss ports and tracking eye. src/turntable.gd drives the menu cylinder and pointer lighting.
- src/main.gd draws menus. art/ includes exported textures, UI art and the Fira Sans and DejaVu font licences.

## Music sources

**Before launch**, revise the placeholder soundtrack across all six tracks.

All six tracks use the opening synth samples, kick and eight-bar harmony. Tracks 2–6 add four layers stored in audio/score/. Prism has reverse bass and a filtered pulse. Blue Note uses clocked triangles and steel hits. Shredder doubles the bass with short muted fifths. Aftershock softens the kicks on beats two and four under a sliding sub, a half-time snare and echoed organ and reed phrases. The Maestro adds bowed octaves, strings and plucked echoes.

Run `python3 tools/score.py` with NumPy and FFmpeg (libvorbis and libmp3lame) to regenerate the layers and a 96-second listening copy in build/Sixtrack-sampler.mp3, plus individual previews in build/Prism.mp3, build/Blue-Note.mp3 and build/Aftershock.mp3. Each track in the sampler lasts 16 seconds at full density. No music build step is required to play.

## Art sources

The baked textures ship in art/. To rebuild the normal and material map, flow noise, scorch and plume textures, run the following optional step with a C++17 compiler and libpng development headers.

```sh
mkdir -p build
g++ -std=c++17 -O3 tools/mill.cpp -lpng -o build/mill
build/mill
```

The skiff and enemy shell are editable SVGs. The turntable texture stores normal components in red and green, reflectance in blue and enamel coverage in alpha.

## Verify and export

Run from this directory with the Godot 4.8 executable on PATH. The Steam installation on Linux also works, using the full path to godot.x11.opt.tools.64.

```sh
work="$(mktemp -d)"
export XDG_DATA_HOME="$work/data"
godot --headless --import
godot --headless --script tests/run.gd -- --pace
godot --headless --script tests/score.gd
godot --headless --export-release Linux "$work/Sixtrack.x86_64"
"$work/Sixtrack.x86_64" --headless --quit-after 120
```

To test persistent video settings on a Linux display with an isolated temporary save folder, run `XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --script tests/video.gd`.

Run rendering checks on an isolated display. Use `--resolution 1920x1080 -- --benchmark` on the candidate export for the stress test. Stage captures, renders and the new MP4 under the temporary directory. Verify the exported game, video and audio before updating both current files in build/. Keep build/.gdignore.

For a pacing check, run `godot --headless --script tests/run.gd -- --pace`. It reports medians from five seeded God Mode runs per mode. Track times include bosses and automatic transitions. The bot picks cards as soon as input unlocks, fires on eighth notes and tries to dodge approaching bullets in boss fights. It lines up one branch of Fork and moves closer to bosses with short-range builds. Opening set times count only play from the start of each set through the final XP pickup.

| Opening set | Standard XP | Standard time | Quick Start XP | Quick Start time |
| --- | ---: | ---: | ---: | ---: |
| 1 | 10 | 20.39 s | 6 | 3.50 s |
| 2 | 22 | 32.54 s | 20 | 13.18 s |
| 3 | 28 | 33.58 s | — | — |
| 4 | 32 | 45.71 s | — | — |

The tests exercise all 42 loadouts with and without focus, reversed module order, disc travel, burst timing, shield clipping, early reclaim, upgrade interactions, the six-shot audio mix, silent card hover, acceleration, recoil, focused shots, dash momentum, timed reclaims, XP expiry, dash pickups, set rewards, chamber timing, spawn clearance, crowd limits, enemy rhythms, the enemy mix and 10 seeded runs. They compare 12 seconds of identical input at synthetic frame schedules from 24 to 1000 Hz. The benchmark is separate. It renders a busy set with six rounds and 36 paths, maintains roughly 29 enemies and measures five seconds after one second of warmup. The game reports FPS and frame time percentiles to stdout, then exits. To save UI previews, pass `-- --capture=/absolute/existing/directory` to the executable. Both diagnostic modes leave player settings alone.

This build targets mouse and keyboard on Linux. Steamworks, Steam Input, controller navigation, and a Windows export preset are future milestones.
