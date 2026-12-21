# Weapon modules · playtest guide

Sixtrack Vol. 05 · 0.6.0

**One weapon covers the whole rack.** Standard and Quick Start begin with Pulse. After bosses 1, 3 and 5, spend your weapon choice on a chip or a new weapon. Switching to [Saber or Lance](README.md#melee) keeps every installed chip and changes its effect. Each chamber keeps its own pitch and [sound modules](README.md#sound-modules).

## Play a bar

Open **Boss Rush / Practice**. Select **Pulse** as your starting weapon. Press **Q**, **S**, **D** to combine Fork, Vinyl and Buckshot. Press **1** for The Conductor. Every trigger launches two groups of three records spinning in opposite directions. With six rounds loaded, try this rhythm.

| Count | 1 | & | 2 | & | 3 | & | 4 | & |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Pitch | A2 | E3 | G3 | — | A3 | C4 | E4 | — |

The same phrase returns every four beats. Steer through a groove on a later kick to pluck the note and refresh the records. Dash through the groove to remove its note and recover that round. The next time you play it, it still launches all six records.

The gun cycles through loaded pitches. Use **1–6** or click a loaded chamber to choose your next pitch. Pause to see the full weapon.

## Try a build

Open **Playtests → Weapon Lab** to [compare clear times](README.md#weapon-lab) across all 42 Pulse loadouts. Select a wave or **Boss** to sort the results, then click a row to see where the shots land. Try both trigger settings to see the effect of longer firing delays.

Open **Boss Rush / Practice**. Under **Starting Weapon**, click **Pulse**, **Saber** or **Lance** or cycle with **Tab** before starting either mode. Under **Starting Modules**, click up to three chips or use the shortcut printed on each chip. Click a lit chip to remove it. Select a single boss with the mouse or **1–6**, or click **Full Rush** or press **Enter** to play all six. Both modes use the selected modules. Full Rush starts with three rounds. **Rounds** sets the ammo count for single fights. Even a single round uses all three chips. **R** retries the current fight with the same loadout. Return to Boss Select to change it.

To test the offers quickly, start a run and press **F9** during each set or boss. Pick the rewards normally. Skipping disables the personal best for that run.

## The reward sequence

| Mode | Bosses 1, 3 and 5 | Bosses 2 and 4 |
| --- | --- | --- |
| Standard and Quick Start | Relic, then weapon choice | Relic |
| Full Rush | Upgrade, then relic, then weapon choice | Upgrade, then relic |
| Single-boss practice | Fight ends | Fight ends |

The Maestro ends the run. Campaign upgrades remain set rewards.

**Weapon Choice** appears after the relic. It deals three different cards from the chips you haven't installed and the two weapons you aren't using. Some drafts offer only chips. After half a second, click a card or press **1–3** to take one.

- **Add to** installs a chip on your current weapon. Chip order makes no difference.
- **Replace** switches weapons and keeps your installed chips. Hover over a weapon to preview the effects on your stack.
- **0** or **Pass** keeps the current setup. With three chips already fitted in Full Rush, only the two replacements (**1–2**) and Pass appear.

The new weapon stays equipped until you switch again. If you pick Saber after The Conductor, you keep it through tracks 2 and 3. After Blue Note, Pulse and Lance can appear alongside chips. Aftershock offers the final chance to switch.

| Chip | Pulse | Saber and Lance |
| --- | --- | --- |
| Fork | Two angled shots | 24 extra units of reach |
| Press | 2.5 damage at short range | +1 base damage |
| Rail | Wider, piercing shots | 6 extra units of hit radius. Lance also pierces. |
| Rattle | Three-shot burst | Two extra strikes for 0.75 damage each, spaced 0.125 s apart |
| Vinyl | Discs orbit the aiming point | +1 damage on repeats |
| Buckshot | Three short-range pellets | +1 damage within 60 units of the origin on the initial strike and repeats |

Try a manual attack on the kick to cut incoming bullets. With Saber, face a group to clear a wide arc. With Lance, line up the thrust carefully. A shield or the first enemy hit can stop the cut short. A loop, Rattle follow-up or automatic Latch attack cannot cut bullets.

<details>
<summary>Combat rules and tuning (spoilers)</summary>

## One round, one kick, one reclaim

Plain Pulse fires a straight beam up to 1,000 units or to the arena edge. It hits the first living target for one damage. Repeats check the line again, so removing the front enemy exposes the next. The whole trail remains reclaimable beyond a hit or a shield. Crossing any branch with a dash returns one round and cancels its pending waves and moving discs.

A shot saves its origin, aim, focus and pattern. Repeats use those values and the original beat, even after the ship moves. The normal period is four beats (two seconds at 120 BPM). The return marker crosses the trail in the final half of the cycle. Repeats consume no ammo and cause no recoil.

A manual shot within ±85 ms of the kick adds 1.3 damage to its opening wave and each repeat. Aim for the **&** halfway between kicks within ±60 ms to add 7.8 units to the radius of the initial shot and every repeat. Each bonus is available once per corresponding note. Leave at least 22 ticks (about 183 ms) between manual shots to earn it. A mint flash and a short chime mark an offbeat.

**Pluck** a timed shot by steering clear and crossing its trail on a later kick. Any branch of a fan, blade or groove can trigger it. One note plays per kick, once per trail between regular repeats. A pluck keeps the original schedule, spends no charge and never parries. It counts as a repeat for score, Overdrive, Fracture and Crossfire.

A pluck multiplies direct damage by 1.3. Include repeat upgrades and one point for a saved kick before multiplying. Plain Pulse deals 2.6 on a plucked kick and 1.3 on a plucked offbeat. Rattle follow-ups, record cuts and Fracture beams also get the multiplier. Secondary explosions and arcs keep their usual damage.

Rattle plays all three waves even when they overlap a scheduled burst. Vinyl refreshes the records in place and retains the delay between cuts.

In [Playtests](README.md#loop-length-playtest), **2 Beats** halves the normal repeat period, Vinyl lap time and spacing between cuts. Double Time halves those intervals again. Trigger delays, Rattle’s follow-ups and the kick stay at their usual timings.

| Module | Behaviour |
| --- | --- |
| Fork | Two lanes at ±9°. Hold Shift to halve the angle. |
| Press | 2.5 base damage, 180 units of reach and a heavier kick. |
| Rail | Adds 3 units to the hit radius of its beam. Shots pierce enemies. The front face of an active shield still blocks them. |
| Rattle | Fires at ticks 0, 15 and 30 at 120 Hz. The last two waves each deal 0.75 damage per target. |
| Vinyl | Place a spinning record at the cursor. It travels around a groove of radius 40 every four beats. Hold Shift to shrink the radius to 30. |
| Buckshot | Three full-strength lanes at 0° and ±14°, up to 150 units. Each wave hits a target once. |

Enemies retain fractional health between hits. An offbeat Press shot leaves a three-HP tank with half a hit point. Press deals 3.8 damage on a kick, or 5.1 against a tank on beats two and four in 4/4. The exposed core adds 1.3 damage per tank struck by a kick shot, its repeat or a pluck launched on those beats. A Buckshot round can hit three separate enemies.

Pulse starts with 135 recoil and a 0.112 s trigger delay. Buckshot raises those to 215 and 0.15 s. Press sets them to 285 and 0.25 s. Rattle enforces at least 0.25 s between shots. Focus and Anchor reduce recoil as usual.

## Pulse layering examples

| Combination | Result on every pitch |
| --- | --- |
| Press + Rail | A short, piercing beam with 2.5 base damage. |
| Fork + Buckshot | Two fans at ±8°, ±19° and ±30°. Focus halves each angle. |
| Fork + Buckshot + Rattle | Six lanes fire on the opening wave and both follow-ups. All three waves cost one round. |
| Fork + Vinyl + Rail | Two piercing records circle the groove in opposite directions. |
| Vinyl + Rattle | Three records travel around the same groove a third of a lap apart. |

## Vinyl orbits

Aim using the dashed circle. The centre stays within weapon range and shifts inward near walls to fit the groove. The record travels to the centre at 4,200 units/s and starts cutting on arrival. It opens out to the rim over 0.1 seconds. The launch path is harmless. Dash across the groove anywhere to reclaim all its records. A timed crossing still charges the next shot.

A plain record has a 14-unit hit radius. Press doubles the lap time and raises that radius to 18. Buckshot limits placement to 150 units and gives each record a radius of 10, even with Press. Rail adds three units and removes the sixteenth-note delay after a hit.

Each record can cut a target once per repeat cycle. The first cut gets the full damage bonus. Additional records can cut the same target for 1 damage (1.3 on a pluck) at intervals of at least a quarter cycle. A repeat refreshes damage without restarting motion. Double Time doubles rotation speed. Gravity draws enemies toward the groove and Fracture fires from the moving record.

## Upgrades and relics

- Beat damage applies to the opening wave of the shot and its repeats. Lead In and a charged reclaim (+1.3 damage) affect only the initial opening wave. Overdrive widens repeats and adds damage to their opening wave. Aperture widens initial shots. Each tier of Overdrive adds 2 units of radius and 0.25 damage. Each tier of Aperture adds 0.75 units of radius. The same bonuses apply to records and beams.
- Latch starts another round when ready. The manual trigger earns the beat bonus. Automatic rounds gain 0.25 initial damage per tier and can spend a reclaim charge.
- Double Time repeats a campaign pattern every two beats (one second). Fracture adds two independent piercing side beams once per repeat. Gravity uses the nearest branch.
- Crossfire can trigger once per other round crossed by a repeating strike. Branches of one round never trigger each other. Backlash triggers once per reclaimed round.
- Tap and Relay each get one opportunity per target per strike, shared by all branches, waves, discs and Fracture beams. Simultaneous rounds keep independent hit records.

## Four-beat comparison

The [Weapon Lab](README.md#weapon-lab) starts in **Stacked / 4 Beats**. Click the mode button to compare it with individual chambers or the previous two-beat stack.

The pilot uses six rounds, Focus and Rapid Fire against the moving 64 HP Conductor. Each row covers 42 loadouts including plain Pulse. All trials use the same seeded boss pattern. The timer continues through lethal hits.

| Rules | Fastest | Median | Slowest |
| --- | ---: | ---: | ---: |
| Stacked, four beats (campaign weapon) | 9.75 s | 14.45 s | 27.61 s |
| Individual chambers, four beats | 12.67 s | 16.80 s | 25.86 s |
| Stacked, two beats | 9.75 s | 14.43 s | 26.23 s |

With the campaign weapon, Fork + Press + Rattle cleared in 9.75 seconds with two hits taken. Vinyl and Rail + Vinyl both took 27.61 seconds and twelve hits. Try these in Practice to check how much a player gains by placing grooves ahead of the boss or closing to Press range.

With Focus off, Eighth Notes beat Rapid Fire on 37 of the 42 Conductor loadouts. With Focus on, Eighth Notes won 25 of 42. Rapid Fire won the remaining trials. The pilot chases the boss and dashes when empty. It can pluck a trail along the way but never steers toward one deliberately.

## Stacked reference · 19 December 2026

The figures below describe the earlier gun, available under **Stacked / 2 Beats** in Weapon Lab. That version applies the full chip set to every round. Fork splits Buckshot into two three-pellet fans and makes Vinyl spin in opposite directions. Rattle triples Vinyl’s record count. Press doubles the lap time. Rail lets records pierce.



Each cell shows the percentage of clear time saved by adding one module, before → after tuning. Negative values mean the module slowed the clear. For each wave, compare all 16 eligible starting builds with and without the module at both focus settings and both trigger settings. Take the geometric mean of the 64 ratios of clear ticks with the module to ticks without it, then subtract that mean from one.

| Module | Early | Mid | Late |
| --- | ---: | ---: | ---: |
| Fork | 10.2% → 9.5% | 21.9% → 22.1% | 27.9% → 28.2% |
| Press | 17.8% → 15.4% | 22.5% → 19.7% | 34.0% → 30.4% |
| Rail | 6.9% → 8.6% | 9.8% → 10.6% | 16.3% → 22.6% |
| Rattle | 19.7% → 20.0% | 15.0% → 21.1% | 24.0% → 19.5% |
| Vinyl | 10.1% → 15.8% | 12.4% → 24.5% | −2.2% → 10.4% |
| Buckshot | −17.4% → 8.1% | −3.0% → 25.8% | −11.1% → 23.1% |

The original build sometimes locked the trigger for 31 ticks instead of 30. Fixing that alone raised Press and Rattle's late gains to 39.9% and 30.5%. The damage changes bring both down from those levels. Fork kept its original angles and damage. Its results shift because its partners changed.

These comparisons measure coverage against stationary crowds within reach of every weapon. They miss the damage a player can sustain by chasing a boss and repeatedly dashing through spent rounds.

### The Conductor · six rounds, Focus and Rapid Fire

The Boss trial opens fire as each weapon comes into range. The pilot chases the moving core, takes incoming fire and reclaims rounds by dashing. No reinforcements, upgrades or relics apply. The table compares the same pilot before and after adding The Conductor’s guard. Times include runs where the pilot would have died at five hits.

| Loadout | Before (s) | With guard (s) | Hits taken before → after |
| --- | ---: | ---: | ---: |
| Plain Pulse | 5.567 | 13.583 | 2 → 5 |
| Fork | 5.567 | 13.583 | 2 → 5 |
| Press | 3.808 | 10.533 | 2 → 4 |
| Rail | 5.567 | 13.583 | 2 → 5 |
| Rattle | 4.250 | 10.017 | 2 → 4 |
| Vinyl | 10.258 | 16.992 | 4 → 8 |
| Buckshot | 6.825 | 13.575 | 3 → 6 |
| Press + Rattle + Buckshot | 3.508 | 8.008 | 1 → 4 |

Overlapping Buckshot pellets already hit the core once per wave. The fast kills also occurred with plain Pulse, Press and Rattle. The Conductor now takes the first six points of direct weapon damage each two-second bar at full strength and 25% of the excess. Shots, repeats, burst tails and records share that allowance. The guard drops before hits on the next downbeat. Dashes, blasts and chain damage bypass it. Other bosses and all 504 stationary trials keep their previous damage rules.

## Verification

[Pulse](src/pulse.gd) combines every installed chip into each shot. [Simulation](src/simulation.gd) handles rewards, travel, collisions and repeats. [The catalog](src/catalog.json) stores the chip names and descriptions separately from the basic and relic records.

The [combat tests](tests/run.gd) cover weapon replacement, melee timing, bullet cuts, offbeat width, installation, cycling, persistence and stacked combinations. [Lab tests](tests/weapon_lab.gd) run all 42 weapon combinations at both focus and trigger settings. [Menu tests](tests/video.gd) cover mouse and keyboard selection, input guards, passing and Practice. [Audio tests](tests/score.gd) check chamber voices and six simultaneous upgraded rounds. See the [verification commands](README.md#verify-and-export).

</details>
