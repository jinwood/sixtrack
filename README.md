# Sixtrack

Sixtrack Vol. 04 for Godot 4.8. Import project.godot and press F5. The desktop version has its own local settings and saves independent of the browser playtest.

## Soundcheck

Choose **Soundcheck** from the main menu to audition the six tracks. Click a track or use 1–6 or the arrow keys. Click the five bars on the right to hear the pulse through the full mix. Escape returns to the menu.

| Level | Style | Boss | Musical cue |
| --- | --- | --- | --- |
| 01 | Synth | The Conductor | The original rotating volley on the downbeat |
| 02 | Trance | Prism | Offbeat spirals over distorted reverse bass and a gated acid line |
| 03 | Industrial 8-bit | Blue Note | Aimed fans on the pulse-wave riff and metal strikes |
| 04 | Metal | Shredder | Bursts on the guitar riff |
| 05 | Dubstep | Aftershock | A ring on the half-time snare and an aimed reply |
| 06 | Orchestra | The Maestro | Alternating rings and fans over the opening harmony |

Each genre has matching enemy shells, a movement rhythm, a boss housing and a turntable lighting pattern. The red warning band and enemy projectile colors stay consistent.

## Play

Start Run drops straight into the arena. You have one round. Every shot repeats until you dash across its trail. A lit pip on the ship means a loaded round. A hollow one means that round is looping. Quick Start begins with six rounds and plays two sets per level.

**Fill the XP bar to clear each set.** Each enemy you defeat drops a green note worth one XP. Walk or dash through it within six seconds. The ring around the note shows its remaining time and turns gold for the final 1.5 seconds. Missed notes expire, collected XP stays banked for that set, and enemies keep spawning. Boss fights have a health bar instead of XP.

Each full XP bar triggers a one-second **Level Complete** splash showing the set name and XP total. The reward or boss introduction follows automatically. The first level of a standard run follows this sequence.

| Clear | Reward | Next |
| --- | --- | --- |
| Intake | +1 round | Override |
| Override | Choose an upgrade | Feedback |
| Feedback | +1 round | Redline |
| Redline | Choose an upgrade | The Conductor |
| The Conductor | Choose a relic | Next level |

The silent +1 SHOT display lasts 1.5 seconds and advances automatically. Scatter opens with round two and Slug with round three. Full Auto is always offered in the first upgrade draft. Cards accept input half a second after they appear.

From level 2 on, each level offers **one upgrade halfway through its sets**. You get to use the upgrade before the boss arrives. After each boss, a 1.5-second **Level Complete** screen shows your progress through the six tracks. It advances automatically to a relic choice on levels 1–5 and to victory after The Maestro.

| Level | XP goals by set | Standard run | Quick Start |
| --- | --- | --- | --- |
| 1 · Synth | 4, 5, 6, 7 | Ammo, upgrade, ammo, upgrade, boss | Upgrade, upgrade, boss |
| 2 · Trance | 9, 10, 11, 12 | Ammo, upgrade, ammo, fourth set, boss | Upgrade, second set, boss |
| 3 · Industrial 8-bit | 34, 35 | Upgrade, final round, boss | Upgrade, second set, boss |
| 4 · Metal | 41, 42 | Upgrade, second set, boss | Upgrade, second set, boss |
| 5 · Dubstep | 48, 49 | Upgrade, second set, boss | Upgrade, second set, boss |
| 6 · Orchestra | 55, 56 | Upgrade, second set, boss | Upgrade, second set, boss |

Quick Start uses the first two goals in each row except Trance, where two longer sets of 24 and 25 XP replace four short ones. On longer bars, the dividers mark groups of five XP. Levels 2–6 aim for roughly one to two minutes each, including the boss. Collection speed determines when each set ends.

Ammo capacity, upgrades, relics, health and score carry over. With seven basic picks and six distinct cards, Reinforced can return when fewer than two unowned upgrades remain. Each copy adds two max HP and repairs up to three HP. Other upgrades and relics stay unique.

The opening mix follows the initial crowd. One living enemy calls for bass, then 2, 4 and 6 call for increasingly dense patterns. The game samples the crowd on every kick and adjusts the mix by at most one layer per bar. Three or more busier beats add a layer. All four beats must be quieter to remove one. In levels 2–6, parts fade in over one beat and out over two. Boss entrances and rage cues bypass the wait. The boss keeps the rhythm active even when alone. Tempo stays at 120 BPM. Beat scoring starts after 14 seconds or on entering the second set, whichever comes first. Quick Start enables it immediately.

| Input | Action |
| --- | --- |
| WASD / arrows | Move |
| Mouse / left click | Aim / shoot |
| Right click / Space | Dash toward cursor and reclaim trails |
| F | Shoot nearest enemy |
| Q / wheel / 1–3 | Change ammo |
| 1–3 during a draft | Pick upgrade or relic |
| P / Escape | Pause, resume or leave a menu |
| M / G | Mute / fullscreen |
| F3 / F4 | FPS overlay / cycle frame limit |
| F5 | Toggle VSync |
| F6 | Toggle full or reduced visual effects |
| F7 | Toggle Dash to cursor |
| F8 | Toggle God Mode for testing |
| [ and ] | Adjust beat timing by 5 ms |

God Mode is available from Controls, Pause or F8. It blocks damage from collisions, projectiles and boss attacks. It stays on across levels and retries until turned off or the game closes. Runs that used God Mode keep their score but cannot update the personal best, even if you turn it off mid-run.

Dash to cursor is off by default. Enable it in Controls or Pause to land at the cursor anywhere in the playable arena. The target is fixed at the start of the dash. In this mode Light Feet increases dash speed instead of range.

Click on the kick for one extra damage on a shot and all its repeats. The timing window is ±85 ms, with one bonus per beat. Increase the offset in the pause menu if sound reaches you late. The indicator shows the simulation beat. Offset shifts input scoring, not the displayed beat.

## Simulation and rendering

Open the pause menu to change video settings. The game saves each change immediately. The default is uncapped, with VSync off. The two settings are independent. Turning off VSync preserves your frame limit. The monitor and compositor may still impose a limit. Frame limits include 60, 90, 120, 144, 165, 200, 240 and 360. The simulation expects 120 physics ticks per second. One quarter note takes 60 ticks. One bar takes 240 ticks. Keep the physics project setting aligned with Sim.HZ.

- src/simulation.gd owns combat, chamber timing, seeded spawns, upgrades, the boss and timeline. Input actions fire immediately and the fixed step advances motion and repeats.
- src/catalog.json stores upgrade and relic metadata and ammo tuning.
- src/controller.gd handles input, local configuration, audio pooling, sampling interpolation and benchmarks. All six levels sequence the same individual samples rendered from the browser synth. src/score.gd mixes four additional looping stereo parts per later level. They run together for eight bars, including when a part is silent, and resynchronize after a stall. The scoring kick stays on the simulation clock. Playback is not sample accurate.
- src/arena.gd interpolates player, enemy and projectile positions between snapshots. Effects use a separate RNG, so drawing extra frames does not change the run.
- src/lighting.gd manages up to 18 beam lights across six shots, six most recent flashes, up to 65 scorch marks, and a circular pool of 3,072 GPU sparks. shaders/foundry.gdshader shades the steel surface, moves the smoke and synchronizes the turntable lights to the kick. shaders/sparks.gdshader animates flying debris against a clock that freezes during pause.
- F6 cuts spark density and peak brightness, disables shake, shock distortion, smoke puffs and loose fragments, and preserves warning bands, enemy shots and reload markers.
- src/preview.gd draws 13 upgrade demonstrations. F6 freezes the diagrams. shaders/motor.gdshader drives the boss ports and tracking eye. src/turntable.gd drives the menu cylinder and pointer lighting.
- src/main.gd draws menus. art/ includes exported textures, UI art and the Fira Sans and DejaVu font licences.

## Music sources

**Before launch**, revise the placeholder soundtrack across all six levels.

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
godot --headless --import
godot --headless --script tests/run.gd
XDG_DATA_HOME="$(mktemp -d)" godot --headless --script tests/score.gd
mkdir -p build
godot --headless --export-release Linux build/Sixtrack.x86_64
./build/Sixtrack.x86_64 --resolution 1920x1080 -- --benchmark
```

To test persistent video settings on a Linux display with an isolated temporary save folder, run `XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --script tests/video.gd`.

For a pacing check, run `godot --headless --script tests/run.gd -- --pace`. It reports median level times from five seeded God Mode runs per mode, including bosses and automatic transitions. The bot picks cards at the earliest allowed moment.

The tests check XP expiry, dash pickups, set rewards, chamber timing, spawn limits and 10 seeded runs and compare 12 seconds of identical input at synthetic frame schedules from 24 to 1000 Hz. The benchmark is separate. It renders a busy set with six trails, maintains roughly 29 enemies and measures five seconds after one second of warmup. The game reports FPS and frame time percentiles to stdout, then exits. To save UI previews, pass `-- --capture=/absolute/existing/directory` to the executable. Both diagnostic modes leave player settings alone.

This build targets mouse and keyboard on Linux. Steamworks, Steam Input, controller navigation, and a Windows export preset are future milestones.
