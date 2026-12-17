# Sixtrack

Native Godot 4.8 port of Sixtrack Vol. 03. Import project.godot and press F5. The desktop version has its own local settings and saves independent of the browser playtest.

## Play

Start Run opens Soundcheck on first launch. Fire at the marked target, let the line repeat and dash over the trail. The first timed set begins after the reclaim. Later runs start with one round. Quick Start restores the six-round opening once Soundcheck has been played or skipped.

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
| [ and ] | Adjust beat timing by 5 ms |

Click on the kick for one extra damage on a shot and all its repeats. The timing window is ±85 ms, with one bonus per beat. Increase the offset in the pause menu if sound reaches you late. The indicator shows the simulation beat. Offset shifts input scoring, not the displayed beat.

## Simulation and rendering

The default is uncapped, with VSync off. The monitor and compositor may still impose a limit. Frame limits include 60, 90, 120, 144, 165, 200, 240 and 360. The simulation expects 120 physics ticks per second. One quarter note takes 60 ticks. One bar takes 240 ticks. Keep the physics project setting aligned with Sim.HZ.

- src/simulation.gd owns combat, Soundcheck, seeded spawns, upgrades, the boss and timeline. Input actions fire immediately and the fixed step advances motion and repeats.
- src/catalog.json stores upgrade and relic metadata and ammo tuning.
- src/controller.gd handles input, local configuration, audio pooling, sampling interpolation and benchmarks. The sequencer triggers individual samples rendered from the browser synth. Timing is driven by game ticks and is not sample accurate.
- src/arena.gd interpolates player, enemy and projectile positions between snapshots. Effects use a separate RNG, so drawing extra frames does not change the run.
- src/main.gd draws menus. art/ includes exported textures, UI art and the Fira Sans and DejaVu font licences.

## Verify and export

Run from this directory with the Godot 4.8 executable on PATH. The Steam installation on Linux also works, using the full path to godot.x11.opt.tools.64.

```sh
godot --headless --import
godot --headless --script tests/run.gd
mkdir -p build
godot --headless --export-release Linux build/Sixtrack.x86_64
./build/Sixtrack.x86_64 --resolution 1920x1080 -- --benchmark
```

The tests include 10 seeded runs and compare 12 seconds of identical input at synthetic frame schedules from 24 to 1000 Hz. The benchmark is separate. It renders a busy set with six trails, maintains roughly 29 enemies and measures five seconds after one second of warmup. The game reports FPS and frame time percentiles to stdout, then exits. To save UI previews, pass `-- --capture=/absolute/existing/directory` to the executable. Both diagnostic modes leave player settings alone.

This build targets mouse and keyboard on Linux. Steamworks, Steam Input, controller navigation, and a Windows export preset are future milestones.
