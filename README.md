# Sixtrack

Sixtrack Vol. 04 for Godot 4.8. Import project.godot and press F5. The desktop version has its own local settings and saves independent of the browser playtest.

## Play

Start Run drops straight into the arena. You have one round. Every shot repeats until you dash across its trail. A lit pip on the ship means a loaded round. A hollow one means that round is looping. Quick Start begins with six rounds and skips the sets that would award ammo.

Each timed set lasts 30 seconds. The first two levels follow the same sequence.

| Clear | Reward | Next |
| --- | --- | --- |
| Intake | +1 round | Override |
| Override | Choose an upgrade | Feedback |
| Feedback | +1 round | Redline |
| Redline | Choose an upgrade | The Conductor |
| The Conductor | Choose a relic | Next level |

The silent +1 SHOT display lasts 1.5 seconds and advances automatically. Scatter opens with round two and Slug with round three. Full Auto is always offered in the first upgrade draft. Cards accept input half a second after they appear.

Ammo capacity, upgrades, relics, health and score carry over. Level 2 reuses the arena with denser enemy waves. Level 3 starts at Feedback for the sixth and final round, then Redline offers the two remaining upgrades. Defeat the Conductor a third time to win. The same boss is used throughout this prototype.

The music checks the number of living enemies on each kick. An empty room has just the pulse, one enemy brings in sparse bass, and 2, 4 and 6 enemies bring progressively denser patterns. A clear drops the mix one level per beat. The boss keeps the rhythm active even when alone. Tempo stays at 120 BPM. Beat scoring starts 14 seconds into the first set.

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
| [ and ] | Adjust beat timing by 5 ms |

Dash to cursor is off by default. Enable it in Controls or Pause to land at the cursor anywhere in the playable arena. The target is fixed at the start of the dash. In this mode Light Feet increases dash speed instead of range.

Click on the kick for one extra damage on a shot and all its repeats. The timing window is ±85 ms, with one bonus per beat. Increase the offset in the pause menu if sound reaches you late. The indicator shows the simulation beat. Offset shifts input scoring, not the displayed beat.

## Simulation and rendering

Open the pause menu to change video settings. The game saves each change immediately. The default is uncapped, with VSync off. The two settings are independent. Turning off VSync preserves your frame limit. The monitor and compositor may still impose a limit. Frame limits include 60, 90, 120, 144, 165, 200, 240 and 360. The simulation expects 120 physics ticks per second. One quarter note takes 60 ticks. One bar takes 240 ticks. Keep the physics project setting aligned with Sim.HZ.

- src/simulation.gd owns combat, chamber timing, seeded spawns, upgrades, the boss and timeline. Input actions fire immediately and the fixed step advances motion and repeats.
- src/catalog.json stores upgrade and relic metadata and ammo tuning.
- src/controller.gd handles input, local configuration, audio pooling, sampling interpolation and benchmarks. The sequencer triggers individual samples rendered from the browser synth. Timing is driven by game ticks and is not sample accurate.
- src/arena.gd interpolates player, enemy and projectile positions between snapshots. Effects use a separate RNG, so drawing extra frames does not change the run.
- src/lighting.gd manages up to 18 beam lights across six shots, six most recent flashes, up to 65 scorch marks, and a circular pool of 3,072 GPU sparks. shaders/foundry.gdshader shades the steel surface, moves the smoke and synchronizes the turntable lights to the kick. shaders/sparks.gdshader animates flying debris against a clock that freezes during pause.
- F6 cuts spark density and peak brightness, disables shake, shock distortion, smoke puffs and loose fragments, and preserves warning bands, enemy shots and reload markers.
- src/preview.gd draws 13 upgrade demonstrations. F6 freezes the diagrams. shaders/motor.gdshader drives the boss ports and tracking eye. src/turntable.gd drives the menu cylinder and pointer lighting.
- src/main.gd draws menus. art/ includes exported textures, UI art and the Fira Sans and DejaVu font licences.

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
mkdir -p build
godot --headless --export-release Linux build/Sixtrack.x86_64
./build/Sixtrack.x86_64 --resolution 1920x1080 -- --benchmark
```

To test persistent video settings on a Linux display with an isolated temporary save folder, run `XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --script tests/video.gd`.

The tests check chamber timing, spawn limits and 10 seeded runs and compare 12 seconds of identical input at synthetic frame schedules from 24 to 1000 Hz. The benchmark is separate. It renders a busy set with six trails, maintains roughly 29 enemies and measures five seconds after one second of warmup. The game reports FPS and frame time percentiles to stdout, then exits. To save UI previews, pass `-- --capture=/absolute/existing/directory` to the executable. Both diagnostic modes leave player settings alone.

This build targets mouse and keyboard on Linux. Steamworks, Steam Input, controller navigation, and a Windows export preset are future milestones.
