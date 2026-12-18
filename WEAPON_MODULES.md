# Pulse modules · playtest guide

Sixtrack Vol. 05 · 0.6.0

**Pulse is the permanent weapon.** Modules occupy three dedicated sockets beside Pulse. Relics occupy none of them. You can take all five relics and all three modules in the same run.

## Try a build

Open **Boss Rush / Practice**. Under **Pulse Modules**, click up to three chips. Click a lit chip to remove it. Once all three sockets are full, remove one to try something else. Click **Rounds** to cycle from one to six. Select a boss with the mouse or **1–6**. **R** retries the same fight with the same loadout. Return to Boss Select to change it. **Enter** starts Full Rush with plain Pulse regardless of the practice selection.

To test the offers quickly, start a run and press **F9** during each set or boss. Pick the rewards normally. Skipping disables the personal best for that run.

## The reward sequence

| Mode | Bosses 1, 3 and 5 | Bosses 2 and 4 |
| --- | --- | --- |
| Standard and Quick Start | Relic, then module | Relic |
| Full Rush | Upgrade, then relic, then module | Upgrade, then relic |
| Single-boss practice | Fight ends | Fight ends |

The Maestro ends the run. Campaign upgrades remain set rewards.

**Choose a Relic** shows records with gold markings. **Modify Pulse** shows circuit boards with the current sockets above them. After the half-second input delay, click a chip or press **1–3** to install it. **0** or **Pass** spends this offer and keeps your current setup. Each deal draws three distinct unowned modules. Its random draw is independent of the relic and enemy rolls.

Picks last for the run. Installation order determines the socket order only. Check Pause to see the installed names separately from the upgrade and relic list. During combat there is no weapon switching.

| Chip | Inscription |
| --- | --- |
| Fork | The road disagrees. |
| Press | All that heat, so close. |
| Rail | No stops on this line. |
| Rattle | A loose screw in the drum. |
| Vinyl | Watch the rim. |
| Buckshot | A fistful of thunder. |

Hover highlights a chip. The first shot in the arena is the demonstration.

<details>
<summary>Combat rules and tuning (spoilers)</summary>

## One round, one kick, one reclaim

Plain Pulse fires one straight beam to the arena edge. It hits the first living target for one damage. Repeats check the line again, so removing the front enemy exposes the next. The whole trail remains reclaimable beyond a hit or a shield. Crossing any branch with a dash returns one round and cancels its pending waves and moving discs.

A shot saves its origin, aim, focus and pattern. Repeats use those values and the original beat, even after the ship moves. The normal period is one bar (two seconds at 120 BPM). Repeats consume no ammo and cause no recoil.

| Module | Behaviour |
| --- | --- |
| Fork | Two lanes at ±9°. Hold Shift to halve the angle. |
| Press | Three base damage, 180 units of reach and a heavier kick. |
| Rail | Each lane continues through bodies. The front face of an active shield blocks it. |
| Rattle | Full pattern at ticks 0, 15 and 30 at 120 Hz. The last two waves each deal one damage per target. |
| Vinyl | Discs travel at 1,400 units/s. Their radius is three times the normal hit radius, starting at 18 units. Each tick checks the space travelled. |
| Buckshot | Five lanes at 0°, ±10° and ±20°, up to 245 units. Two or more pellets on one target add one damage to the first wave. |

Fork with Buckshot makes six lanes at ±4°, ±12° and ±20°. Focus halves every angle. Press sets the shorter range even with Buckshot. Rail cannot extend that range.

Pulse starts with 135 recoil and a 0.112 s trigger delay. Buckshot raises those to 215 and 0.225 s. Press sets them to 285 and 0.25 s. Rattle enforces at least 0.25 s between shots. Focus and Anchor reduce recoil as usual.

## Combinations to try

| Combination | What to check |
| --- | --- |
| Press + Rail | A short lance hits every enemy in reach for three. |
| Fork + Rail + Vinyl | Two spinning discs travel down diverging lanes and pass through crowds. |
| Press + Buckshot + Rattle | A stationary target catching several pellets takes 4 + 1 + 1 before other bonuses. |
| Fork + Buckshot + Rattle | Six branches and three waves share one round. Try it with and without Shift. |
| Rattle + Vinyl | Three discs can be in flight together. Reclaim during the burst or pause before impact. |

## Upgrades and relics

- Beat damage applies to the opening wave of the shot and its repeats. Lead In and a charged reclaim affect only the initial opening wave. Overdrive widens repeats and adds damage to their opening wave. Aperture widens initial shots. These width increases also scale discs.
- Latch starts another round when ready. The manual trigger earns the beat bonus. Additional automatic rounds can still spend a reclaim charge.
- Double Time repeats the pattern every second. Fracture adds two independent piercing side beams once per repeat. Gravity uses the nearest branch.
- Crossfire can trigger once per other round crossed by a repeating strike. Branches of one round never trigger each other. Backlash triggers once per reclaimed round.
- Tap and Relay each get one opportunity per target per strike, shared by all branches, waves, discs and Fracture beams. Simultaneous rounds keep independent hit records.

## Verification

[Pulse](src/pulse.gd) resolves the module set. [Simulation](src/simulation.gd) handles rewards, travel, collisions and repeats. [The catalog](src/catalog.json) stores the chip names and inscriptions separately from the basic and relic records.

The [combat tests](tests/run.gd) cover 42 loadouts (plain Pulse, six singles, fifteen pairs and twenty triples), normal and focused fire, reversed pick order and repeats. [Menu tests](tests/video.gd) cover input guards, passing, installation and Practice. [Audio tests](tests/score.gd) check six simultaneous upgraded rounds. The benchmark fills all 36 paths. See the [verification commands](README.md#verify-and-export).

</details>
