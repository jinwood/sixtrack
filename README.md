# Sixtrack

Sixtrack Vol. 05 (0.6.0) for Godot 4.8. Import project.godot and press F5. The desktop version has its own local settings and saves independent of the browser playtest.

**[Play Sixtrack in your browser](https://sixtrack-7365dcab.jinw-44f.workers.dev/)** with a mouse and keyboard. The new rhythm controls are in the local Linux build and Godot project. The browser version predates these changes.

**Linux playtest** — Run [Sixtrack.x86_64](build/Sixtrack.x86_64) for the four-beat campaign. For the first [pluck](#beat-bonuses), choose **Start Run**, aim right, fire on a kick and hold **W**. Switch to **S** halfway to the next kick. The [24-second gameplay clip](build/Sixtrack-gameplay.mp4) shows the earlier version. Try **Boss Rush / Practice**, choose Pulse, pick Fork, Vinyl and Buckshot, then press **1** for The Conductor. Every round launches six records. Use **1–6** in combat to choose the pitch. **R** restarts the fight.

The desktop game opens at **1280 × 720**. Press **G** or **F11** for fullscreen. The 16:9 layout scales uniformly, so other aspect ratios can show bars.

Standard and Quick Start begin with **Pulse**. After bosses 1, 3 and 5, you can spend your weapon choice on a chip or replace your weapon. Try **Saber** or **Lance** immediately in **Boss Rush / Practice**. In Standard, your round count matches the track number from the first set through the boss.

**Start Run** and **Quick Start** open on a 1,600 × 850 stage. Click **Stage / Open** on the title screen to switch to the 920 × 425 fixed arena. The game remembers your selection. Both layouts share your personal best. Boss fights always use the fixed arena.

Move with **WASD** or **arrows**. The camera looks a little ahead as you steer. **Drag with the middle mouse button** to pan while keeping the ship in view. Release to follow again. Combat continues while you pan. **F6** turns off camera lead along with the other reduced effects.

The white rectangle on the map shows your view. Dots mark the ship, enemies and XP notes. Follow the arrows in your weapon colour to reclaim offscreen loops. Red arrows warn of incoming shots. Look for a record in the northwest, level meters in the northeast, an oscilloscope in the southwest and speakers in the southeast.

**Phosphor** opens in Ultraviolet. Press **C** or click the palette name on the title or pause screen to cycle through Ultraviolet, Ember and Tidal. The game remembers your choice. Press **F6** for reduced effects.

**HDR output** is automatic on supported [Wayland displays](https://docs.godotengine.org/en/stable/tutorials/rendering/hdr_output.html). Enable HDR for your monitor in the desktop display settings, launch Sixtrack and pause. The button shows your preference on the left and the current output on the right. **HDR AUTO / HDR** means HDR is active. **HDR AUTO / SDR** means the game is using SDR, including on X11. Click the button to switch between Auto and Off. The game saves your choice.

Combat highlights can reach up to 3.5 times reference white, limited by the display’s available brightness. Menus, the HUD and reduced effects stay at or below reference white. The gameplay clip and PNG captures use SDR.

See the [design guide](DESIGN.md) for the reasoning behind the game, the [work list](TODO.md) for playtest priorities and [Verify and export](#verify-and-export) for local builds.

## Loop length playtest

Open **Playtests** and press **4** for the campaign’s full bar (two seconds) or **2** for the earlier half bar (one second). Both versions use Quick Start's six tracks and the same opening enemy layout. All six chambers start loaded so you can place every note yourself. The tempo stays at 120 BPM. Both stage sizes work and your personal best is safe.

Try firing on all four kicks with two extra shots between them. Listen for the pattern on the next bar, then dash through one trail and listen for the missing note. The beat strip gives each chamber a row, with the lowest pitch at the bottom. The number beside it shows the current loop length, including Double Time. That relic changes four beats to two, or two beats to one.

Press **R** to restart the same playtest. From Pause or results, press **2** or **4** to restart with that loop length. Compare loop kills and **Time Empty**, the percentage of combat time spent with all six rounds deployed. Pauses, rewards and transitions don't count.

## Odd Time

Choose **Playtests → Odd Time / 7/8 + 5/8** for a single Synth set with six rounds. Collect 30 XP to finish. Both stage sizes work, and the challenge leaves your personal best alone.

Count **7/8** as **ONE two · ONE two · ONE two three**. Each group starts with a scoring kick. The gold hourglass enemy, the **Shifter**, cuts the next bar to **5/8** (2 + 3) while alive. Destroy it before the bar line to prevent the change, or during 5/8 to restore 7/8 on the next downbeat. A gold arrow points toward an offscreen Shifter.

The beat strip shows the current meter and groups. An arrow under the meter previews a change at the next bar. The last group lasts three eighths, so wait an extra eighth before clicking again. Weapon loops keep their two-second period and drift across the bar lines. The campaign and Boss Rush stay in 4/4.

## Soundcheck

Choose **Soundcheck** from the main menu to audition the six tracks. Click a track or use 1–6 or the arrow keys. The five bars on the right let you isolate the kick or hear **Drums**, **+ Bass**, the track’s next layer and **Full Mix**. The fourth bar is labeled **+ Pad** on Synth, **+ Acid** on Trance, **+ Impacts** on Dark Breakbeat, **+ Chords** on Dub Techno, **+ Organ** on Dubstep and **+ Choir** on Orchestra. Escape returns to the menu.

On **Track 6**, press **Tab** or click the arrangement name to cycle through the arrangements. **Riot**, hard trance under a choir singing the chamber pitches as a round, is the one the campaign, Boss Rush and practice play. The others are **Orchestra** (the original bowed octaves and strings), **Overdrive** (hard trance with reverse bass and sliding acid), **Pressure** (half-time dub with a gated bass growl), **Rivet** (industrial metal with muted power chords) and **Furnace** (hard techno with an overdriven kick and a gated riff). The phrase and mix level carry over. Try the fourth bar to compare **+ Choir**, **+ Strings**, **+ Acid**, **+ Growl**, **+ Guitars** and **+ Riff**. Selecting Track 6 again resets to Riot. The other five are exclusive to Soundcheck.

| Track | Style | Boss | Musical cue |
| --- | --- | --- | --- |
| 01 | Synth | The Conductor | The original rotating volley on the downbeat |
| 02 | Trance | Prism | Offbeat spirals over distorted reverse bass and a gated acid line |
| 03 | Dark Breakbeat | Blue Note | Aimed fans on three bass and drum hits per bar |
| 04 | Dub Techno | Shredder | Four bursts per bar on the chord stabs |
| 05 | Dubstep | Aftershock | A ring on the half-time snare and an aimed reply |
| 06 | Orchestra | The Maestro | Alternating rings and fans over the opening harmony |

Each track has a distinct grid and animated boss core. Look for record grooves in Synth, diamonds in Trance, stepped waves in Dark Breakbeat, saw teeth in Dub Techno, speaker cones in Dubstep and overlapping petals in Orchestra. Enemy shells burst into glowing shards that tumble across the grid, trailing sparks in their wake. Dash through a shot to pull its branches back into the ship.

## Weapon Lab

Open **Playtests → Weapon Lab** or run [weapon_lab.tscn](weapon_lab.tscn) in Godot. Compare plain Pulse and all 41 module combinations against three stationary waves and the moving first boss. Select a column to rank by clear time, filter by module count and click any row to replay it. Toggle chips to make your own comparison. Negative percentages show time saved against plain Pulse.

**Stacked / 4 Beats** uses the campaign rules. All equipped chips combine on every round. Click the mode button to cycle through two earlier versions. **Chambers / 4 Beats** assigns one chip per pitch in the listed order. **Stacked / 2 Beats** uses the original shorter loop, two-round early trial, five-round midgame trial and earlier bug health. The table below shows the campaign settings.

| Trial | Enemy health from | Targets | Total HP | Rounds |
| --- | --- | ---: | ---: | ---: |
| Early | Synth | 8 | 13 | 1 |
| Mid | Dark Breakbeat | 16 | 30 | 3 |
| Late | Orchestra | 24 | 78 | 6 |
| Boss | The Conductor | 1 | 64 | 6 |

**Space** plays or pauses, **R** restarts, **1–4** change trials and the left and right arrows turn pages. Replay speed leaves the measured time unchanged. **Focus** and **Eighth Notes / Rapid Fire** rerun the table. **Copy CSV** copies all 168 trials for the current settings, including shots, reloads, repeat kills, rounds reclaimed, hits taken and ticks spent out of ammo.

**Early, Mid and Late** test crowd coverage. The pilot stays in the centre and aims at the nearest living target. Every target is within Buckshot range. The lab refills the rack one loop after the last shot, two seconds for either four-beat mode or one second for the two-beat version.

**Boss** tests close-range damage under pressure. The pilot starts at the six-round Practice spawn, chases The Conductor, fires once in range and dashes toward a nearby trail when empty. The lab uses the same boss pattern for every loadout and keeps reinforcements off. The pilot spends dashes on ammo and keeps fighting after five hits so every weapon gets a time. An asterisk marks runs that cost at least the starting five HP. Try **Boss Rush / Practice** to check whether you can survive with that build.

Eighth Notes fires every 0.25 seconds. Rapid Fire pulls the trigger whenever the weapon is ready. Both use normal beat bonuses, hit detection, fractional damage and repeats. No upgrades or relics apply. The timer stops at the final kill. A trial still running at 90 seconds shows DNF and has blank time fields in the CSV.

Run [`make balance`](#verify-and-export) to refresh `build/Sixtrack-weapons.csv` from source. To compare a previously exported build, use `./build/Sixtrack.x86_64 --headless -- --weapon-csv="$(mktemp -d)/weapons.csv"`. The game prints the temporary path.

## Boss Rush

Choose **Boss Rush / Practice** on the title screen. Click a **Starting Weapon** or press **Tab** to cycle through Pulse, Saber and Lance. That choice and your **Starting Modules** apply to both Full Rush and Single Boss. Choose up to three chips by clicking them or using **Q / W / E** for Fork, Press and Rail, and **A / S / D** for Rattle, Vinyl and Buckshot. A double-click counts once. Toggle a lit chip off to free a slot. Leave all three slots empty to test the base weapon. Every round uses all selected chips, even in one-round practice. The bottom bar shows the next chamber to fire.

Click a boss or press **1–6** for a single fight. **Rounds** cycles from one to six for Single Boss. F8 toggles God Mode. Both modes leave your campaign personal best alone.

Click **Full Rush** or press **Enter** to start with your chosen weapon, modules and three rounds. After each of the first five wins you choose an upgrade and a relic. Bosses 1, 3 and 5 also offer a weapon choice. A full rack still lets you replace your weapon or pass. Each new boss restores full health and adds one round up to six. Press **R** to retry the current fight with your starting build and score for that fight. Pause to return to Boss Select.

Each attempt gives the boss a new path and changes the gaps between incoming shots. Attacks still land on their musical cues. Watch the warnings to see where to dodge.

**Listen to the bass in the first two fights.** In Practice, press **1** for The Conductor. Three seconds in, the bass thickens as the red band appears. You have two beats to move clear. The bass returns to normal when the sweep hits.

Press **2** in Practice for Prism. At four seconds, the reverse bass sharpens and trades offbeats between the left and right channels as the reflections appear. Listen for the softer solo groove to return as they rejoin at fourteen seconds.

Press **3** in Practice for Blue Note. One second in, the red lanes appear and six warm pulses move from the sides towards the centre. Get clear before the lights meet at two seconds. The warning repeats every bar.

Press **4** in Practice for Shredder. The pad starts rising at one second as the amber path follows you. At 1.5 seconds the path turns red and the rough pulses double in speed. Step aside then. The pitch drops with the dash at two seconds, and the trail fires sideways at 2.75 seconds.

Press **5** in Practice for Aftershock. At four seconds, listen to the bass as the arrows appear. The pulses slow down for a push and speed up for a pull. The ring launches at five seconds. Dash through it as it reaches you. The next attack reverses direction.

| Boss | Rush HP | What to watch for |
| --- | ---: | --- |
| The Conductor | 64 | Watch for a new opening in each ring of shots. Move out of the horizontal band before the downbeat. The first six points of direct weapon damage each bar land at full strength. A gold arc counts down the rest of the bar while direct attacks deal 25% damage. |
| Prism | 88 | Prism starts alone for at least four seconds. Two slightly translucent reflections split off for ten seconds, then fuse back into the core for four seconds. The orbit can turn either way. Look for a warm glint in the central triangle. Only the real core reacts to hits, sending a gold pulse out to its crystal tips. You can damage it throughout the fight. |
| Blue Note | 104 | Lane spacing varies. Clear the red lanes before the lights from both ends meet in the middle. At low health the grid alternates columns and rows. |
| Shredder | 120 | The dashed amber path tracks you for one beat. The charge distance varies. Step aside when the path turns solid red. The burning trail fires sideways from each pair of chevrons. Below half health, Shredder charges every bar. |
| Aftershock | 135 | Each pair of attacks can start with a push or a pull. Watch the arrows and dash through the expanding ring. A second ring follows at low health. |
| The Maestro | 151 | Prism's copies fire alongside the centre core as Blue Note's lanes charge. Below two-thirds health, dodge Shredder's dash and slip between the trail shots before the Conductor's horizontal sweep. In the last third, Aftershock's waves push or pull you as the lanes fire. |

## Play

Start Run drops straight into Synth with Pulse and one round. Collect **8 XP** to finish Intake. Dash through your loop to reclaim your round, then fire again. Shots repeat every **four beats** (two seconds at 120 BPM) until you dash across the trail. The bright marker runs back to the muzzle during the last half of each cycle. A lit pip on the ship means a loaded round. A hollow one means that round is looping. Quick Start begins with six rounds and plays two sets per track.

The heart in the upper left shows your current and maximum HP. **LOW HP** appears in amber at two HP and red at one. When you take damage, the arena border turns red and **−1 HP** appears beside the ship. Both cues stay visible with reduced effects.

**Play a trail without spending another round.** Fire on a kick or the **&** halfway between kicks. Steer away, then cross the trail on a later kick. The note sounds again and the loop keeps its place. Dash across it when you want the round back.

**Fill the XP bar to clear each set.** Each enemy you defeat drops a green note worth one XP. Walk or dash within 36 units to collect it within six seconds. At Tier 5, Antenna extends the radius to 54 units and Sustain gives you nine seconds. The small mint note stays still until its final 1.5 seconds, when it blinks three times. With Reduced Effects it turns solid gold for that warning. Missed notes expire, collected XP stays banked for that set, and enemies keep spawning. Boss fights have a health bar instead of XP.

Each pickup makes a soft 100 ms tap. Its pitch rises by an octave over the set. Collecting several notes in one sweep plays one tap at the new pitch, with at least a quarter of a second between taps.

Each weapon cycles through loaded chambers in order. Click a loaded chamber in the bottom strip or press **1–6** to play a particular pitch next. The outline shows what will fire. Firing resumes the cycle from there. Each chamber keeps its pitch through repeats and reclaims. Loaded chambers show their pitches from A2 through E4. Pause to see the modules shared by every pitch.

Each full XP bar triggers a one-second **Set Complete** splash showing the set name and XP total. The next set, draft or boss introduction follows automatically. The first track of a standard run follows this sequence.

| Clear | Reward | Next |
| --- | --- | --- |
| Intake | Repair 1 HP | Override |
| Override | Repair 1 HP and choose an upgrade | Feedback |
| Feedback | Repair 1 HP | Redline |
| Redline | Repair 1 HP and choose an upgrade | The Conductor |
| The Conductor | Choose a relic, then pick a weapon card or pass | Next track |

Each new chamber lets you sustain one more loop. Latch can appear on the first pick, with the same odds as any other basic upgrade. Cards accept input half a second after they appear.

Tracks 2–6 each offer **one upgrade halfway through their sets**. You get to use the upgrade before the boss arrives. After each boss, **Track Complete** shows your progress through the six tracks. Click, tap or press a key when you're ready to continue. The campaign goes to a relic choice on tracks 1–5 and to victory after The Maestro. Boss Rush and single-boss practice also wait for input.

**Each new track adds one chamber.** Clear Synth with one round. Trance starts with two, Dark Breakbeat with three, Dub Techno with four, Dubstep with five and Orchestra with all six. The new pitch sounds as the track starts, regardless of your reward choice.

### Melee

Look for **Saber** or **Lance** among the three cards after The Conductor, Blue Note or Aftershock. Taking a weapon spends your pick for that draft. You keep it until you choose another weapon.

Aim and **left-click** to attack, or press **F** to aim at the nearest enemy. Each attack spends one round and leaves a repeating cut where you struck. Dash across the pink fan or gold thrust to get the round back. Neither weapon pushes the ship back.

| Weapon | Reach | Base damage | On beat | Recovery |
| --- | ---: | --- | --- | ---: |
| Saber | 100 | 2 per enemy in a 100° arc | 3.3 per enemy | 0.25 s |
| Lance | 145 | 3 to the first enemy in line | 4.3 to that enemy | 0.375 s |

Sweep across a pack with Saber, then lead the next group through the loop. Lance lets you stay a little farther from a boss, but a miss leaves you exposed for longer.

**Attack on the kick to cut nearby bullets.** To find the parry radius, add eight units to the blade’s hit radius and multiply by 1.3. This only works on the initial manual strike. Repeats, Rattle follow-ups and automatic attacks from holding Latch cannot parry. You can still take damage from contact and boss hazards.

Both weapons keep your installed chips, relics, upgrades and the sound module on each pitch. Offbeat width, reclaim charges and The Conductor’s guard apply as usual. See the [chip effects for each weapon](WEAPON_MODULES.md#the-reward-sequence).

### Sound modules

One enemy in each set drops a glowing diamond when you're halfway to its XP goal. Any other enemy has a **1% chance** to drop one, or 8% for reinforcements during boss fights. Choose any unlocked chamber with **1–6** or click it, then walk or dash through the diamond within eight seconds. The module goes to the pitch named in the prompt. Picking a looping round outlines it and leaves your next shot alone. That choice holds while you fire and reclaim, until you collect a diamond or the last one expires. Otherwise the module goes to your next shot, or to the last round fired if they're all looping.

**Each pitch holds one module.** A new one replaces it, and the prompt above the rack names what you'd swap out. Modules change repeats and plucks. The first shot always stays plain.

| Module | Sound | Effect |
| --- | --- | --- |
| **Swell** | The note gets brighter and rougher each repeat | +0.25 damage per repeat, up to +1 after four. Reclaiming the round starts it over. |
| **Ratchet** | A fast three-hit roll | Two extra hits at a quarter of the repeat's damage, 67 and 125 ms later. They reach the next enemy if the first one dies. |
| **Slide** | The note bends in from the chamber before it | Grazes enemies up to 18° to one side of the shot, within 300 units, for half damage. The side alternates each repeat. |
| **Chord** | Up to two other looping pitches join in | +0.15 damage for each other round still looping |

Chord can't drop while you have a single round. On Saber, Slide swings 36° past one end of the arc and reaches 140 units. With Vinyl, Ratchet adds its damage to the records and Slide cuts enemies inside the groove. Dashing through a trail cancels the rest of a roll.

Each pickup plays a preview on the selected pitch. A coloured ring marks each loop that carries a module. Swell fills its ring as it grows. Hover over a chamber to see its module, or pause to check the whole rack. Modules last for the run. Timing, XP and weapon slots stay the same.

### Weapon choices

| Reward | When | Where it appears |
| --- | --- | --- |
| Basic upgrade | Seven set rewards in the campaign, or after bosses 1–5 in Full Rush | Record sleeve and upgrade icons |
| Relic | After each of the first five bosses | Gold-marked record and a gold ring in Pause |
| Weapon choice | After the relic from The Conductor, Blue Note and Aftershock | **Weapon Choice** draws three cards from uninstalled chips and the other two weapons |

Take one reward per draft. Click a card or use its number. Hover over a replacement to preview what your installed chips will do.

- **1–3** select the matching card. **Add to** installs a chip. **Replace** switches weapons and keeps your chips. A draft can contain three chips, two chips and a weapon, or a chip and two weapons.
- **0** passes and keeps your build. In Full Rush with three chips already fitted, **1–2** select the replacements and **0** still passes.

Stack up to three chips in any order. Every chamber inherits the whole stack, including rounds you unlock later.

### Pulse modules

Plain Pulse stops at the first enemy. Repeats keep the original direction and focus. Dash through any branch, even beyond a hit, to recover the whole round.

For example, Fork splits Buckshot into two fans of three. Add Rattle and both fans fire three times per trigger. Each of the six pitches can play that pattern independently.

- **Fork** fires two angled beams. Hold **Shift** to narrow the gap.
- **Press** deals 2.5 damage within 180 units. A kick adds enough to drop a three-HP tank.
- **Rail** fires a wider beam that pierces enemies.
- **Rattle** follows the opening shot with two lighter waves of 0.75 damage each.
- **Vinyl** sends one spinning record to the dashed circle. Only the moving record cuts. A lap takes one loop, or two with Press. Hold **Shift** for a tighter orbit. Dash through any part of the groove to reclaim it.
- **Buckshot** fires three full-strength pellets up to 150 units. Overlapping pellets hit each enemy once per wave.

For tuning, examples and interaction rules, see the [Pulse playtest notes](WEAPON_MODULES.md) (spoilers).

### Reward cards

Each of the **16 basic upgrades** starts at Tier 1. Pick the same upgrade again to advance it one tier, up to **Tier 5**. Stretch, for example, adds 10%, 20%, 30%, 40% or 50% to the base dash range. The card shows the tier and total effect you'll have after the pick. Pause to see the tier you have now.

Each campaign has seven upgrade drafts. Your first draft offers three different new abilities. When you have an upgrade below Tier 5, one random slot offers the next tier of an owned ability and the other two offer new abilities. Maxed upgrades leave the pool. Full Rush uses the same rules for its five picks and omits both XP upgrades. Each of the seven boss relics is unique. Weapon chips and replacements keep their separate draft.

<details>
<summary>Upgrade and relic effects for playtesting (spoilers)</summary>

| Upgrade | Each tier adds | At Tier 5 |
| --- | --- | --- |
| Latch | Hold to fire from Tier 1. Automatic shots get +0.25 initial damage per tier. | +1.25 automatic damage |
| Glide | +5% movement speed | +25% speed |
| Razor | 0.5 damage per enemy crossed once per dash | 2.5 damage |
| Hook | +20% trail reclaim range | 30 units, up from 15 |
| Stretch | +10% dash range in both targeting modes | 225 units, up from 150 |
| Rewind | 8% shorter normal dash cooldown | 0.45 seconds, down from 0.75. A kick dash stays at 0.30 |
| Antenna | +10% XP pickup range, including during a dash | 54 units, up from 36 |
| Sustain | 0.6 seconds of XP lifetime | 9 seconds, up from 6 |
| Drag | 4% slower non-boss movement | 20% slower |
| Shell | +1 max HP and an immediate repair of up to 2 HP | 10 max HP |
| Tap | 0.5 percentage points of healing chance per enemy hit | 2.5% chance to repair 1 HP |
| Anchor | 10% less Pulse recoil or 5% shorter melee recovery | 50% less recoil or 25% shorter recovery |
| Capacitor | One extra beat of reclaim charge | 6 beats |
| Lead In | +0.25 initial damage when firing from full ammo | +1.25 damage |
| Aperture | +0.75 initial shot radius | +3.75 radius |
| Overdrive | +2 repeat radius and +0.25 repeat damage | +10 radius and +1.25 damage |

Tap rolls once per enemy per strike, shared by all branches, waves, discs and Fracture beams. Chain hits and explosions don't roll. Drag leaves bullets, attacks and music on their usual timing.

| Relic | Effect |
| --- | --- |
| Bass Drop | Kick shots deal 1.3 damage to nearby enemies and clear incoming bullets in a 123.5-unit radius. |
| Double Time | Halve the loop length. Campaign repeats now come every two beats. |
| Gravity | Trails pull nearby enemies into the firing line or Vinyl groove before each repeat. |
| Backlash | Reclaim a round to blast nearby enemies and erase incoming shots. |
| Fracture | Repeats add two piercing side beams that deal 1 damage each, or 1.3 on a pluck. |
| Relay | The first direct hit on each enemy per strike arcs to a nearby enemy for one damage. |
| Crossfire | A repeating round can trigger one explosion per other round it crosses, shared across its paths and waves. |

Watch the muzzle for a gold tip when Lead In is ready, a split barrel for Fracture and a coil that lights before Overdrive repeats. Double Time adds a second emitter and a higher accent on the extra repeat. The outer barrels follow your focus angle. Press marks first hits with a gold ring. The faint trail beyond a hit or shield is still reclaimable.

</details>

### XP goals

| Track | Standard rounds | Standard XP goals | Quick Start XP goals | Standard upgrade after |
| --- | ---: | --- | --- | --- |
| 1 · Synth | 1 | 8, 20, 24, 28 | 6, 24 | Sets 2 and 4 |
| 2 · Trance | 2 | 24, 26, 28, 30 | 96, 97 | Set 2 |
| 3 · Dark Breakbeat | 3 | 100, 101 | 116, 117 | Set 1 |
| 4 · Dub Techno | 4 | 118, 119 | 136, 137 | Set 1 |
| 5 · Dubstep | 5 | 138, 139 | 156, 157 | Set 1 |
| 6 · Orchestra | 6 | 158, 159 | 176, 177 | Set 1 |

Quick Start has two sets per track, with upgrades after both sets in Synth and after the first set in later tracks. Its faster spawns and six starting rounds support larger XP goals. Bars above 20 XP have dividers every five notes, or every ten above 60. Tracks 2–6 aim for roughly two to four minutes including the boss. Collection speed determines when each set ends.

Modules, upgrades, relics and score carry over. Each cleared XP set repairs one HP. Each new track starts at full health. In Standard, The Conductor has 24 HP and Prism has 60 HP. In Quick Start, Boss Rush and Practice they have 64 and 88 HP respectively. Later bosses have the same [health in every mode](#boss-rush).

The title theme plays through Controls, Playtests and Boss Select. During a run, the current mix continues through XP rewards and boss introductions at a 4 dB lower volume. The next room picks up the same phrase, with attacks and shot timing following the continuing beat. Pause freezes the clock.

Each track opens with kick, snare and hi-hat. The music responds to the average number of enemies, incoming reinforcements and projectiles over the bar. Kills count toward that bar too, so clearing a crowd on the last beat keeps the music going. The mix builds on downbeats, adding bass, then the track’s extra part, then the full arrangement. New loops fade in over one beat. Two quiet bars can take one layer out.

- **Synth** — The first four bars (eight seconds) stay on drums, even after a fast clear. Combat or halfway XP can then bring in bass. Set 1 goes no further. The pad can join after three bars of play in Set 2, with crowd pressure or halfway XP. In Standard, the full mix starts in Set 3. In Quick Start, it can enter after six bars of play in Set 2, with enough pressure or 75% XP.
- **Tracks 2–6** — The mix accounts for larger crowds and Quick Start’s higher arrival rate. In Set 1, combat can bring in bass after two bars, the next part after five and the full mix after ten. A quiet opening can stay sparse for longer.
- **Standard Trance** — Halfway through Set 1, the mix keeps at least the bass. Set 2 starts with at least bass and keeps the extra part from halfway through. Sets 3 and 4 play the full mix, even in a lull.
- **Other two-set tracks** — From Set 2, any missing parts enter one per bar until the full mix is playing.
- **Odd Time** — Combat can bring parts in early. Every four bars, the minimum mix moves up one step, counting both 7/8 and 5/8 bars.

Tempo stays at 120 BPM. Beat scoring begins on the first kick in both Standard and Quick Start.

When a boss appears mid-bar, the current groove continues at intro volume. If The Conductor marks a red band, Blue Note marks lanes or Shredder starts tracking during that bar, the musical warning comes in at the same quiet level. The full boss mix and entrance chime arrive on beat one without restarting the song. An entrance already on beat one starts immediately, including Boss Rush and retries.

The Conductor’s guard closes with a muted chord. The Maestro’s attacks have no sounds of their own beyond the rising warning, so Riot stays in front. Watch the markings for the split, lanes, charge and push or pull.

The Conductor keeps the full Synth groove and adds a rolling bass line between kicks. **Warm** adds drive and opens a filter on those same notes for the last two beats of every second bar. The drums and bass play in a single eight-bar loop at 120 BPM, so they stay together even when the frame rate varies.

Prism adds a pulsing chord to the Trance groove. **Bite** brings out the upper harmonics of its reverse bass with a short filter sweep on each offbeat. The effect fades in over the first second of the split and out over the last. The kick and hats keep playing at the same level.

Dark Breakbeat alternates two drum patterns over a low, detuned bass. In Blue Note’s fight, the bass and percussion hit together on beat one, the last triplet of beat two and beat four. Each hit marks a fan of shots. **Glow** turns the pad into six pulses on beats three and four. They converge as the lane lights close in, leaving the next downbeat clear for the strike. Below half health, extra snare hits answer the fans as the lanes alternate between columns and rows.

Dub Techno puts a short bass note after each kick. Chords echo between the left and right channels. Shredder fires with the chord stabs on beats one, two-and, three and four. **Serrate** raises the pad an octave while tracking. Its distortion pulses in eighth notes, then sixteenths when the path locks. The pad drops with the dash and a chord answers the sideways shots. Below half health, a rising wash leads into each charge and the pattern repeats every bar.

In Aftershock’s fight, **Murk** turns the Dubstep bass into a dark wobble two beats before the ring launches on the half-time snare. A push slows from sixteenths to eighths. A pull speeds up from eighths to sixteenths. If Aftershock is below half health when the arrows appear, a short echo marks the second ring about 0.36 seconds after the first.

Aftershock and The Maestro use a low, slightly detuned note that bends down a semitone into the bass and gets 2 dB louder below half health.

The final hit brakes the music for one beat. Six ascending notes ring out as the cleared track returns to its quiet **Drums** mix through Track Complete, rewards and victory.

| Input | Action |
| --- | --- |
| WASD / arrows | Accelerate and steer. WASD and the number row follow key position, so they also work on AZERTY, Dvorak and other layouts. |
| Hold Shift | Brake, reduce recoil and tighten spread |
| Mouse / left click | Aim / attack with the equipped weapon |
| Tab in Boss Rush / Practice setup | Cycle the starting weapon |
| Middle mouse drag in Open Stage | Pan the view. Release to follow the ship. |
| Right click / Space | Dash toward cursor and reclaim trails |
| F | Aim your primary attack at the nearest enemy |
| 1–6 or click a chamber | Select the next shot and sound module target. A looping chamber takes only the sound module. |
| 1–3 on an upgrade or relic screen | Pick an upgrade or relic |
| 1–3 on Weapon Choice | Install a chip or replace your weapon using the number on the card |
| 0 on Weapon Choice | Pass and keep the current build |
| P / Escape | Pause, resume or leave a menu |
| M / G | Mute / fullscreen |
| C | Cycle the saved colour palette |
| F3 / F4 | FPS overlay / cycle frame limit |
| F5 | Toggle VSync |
| F6 | Toggle full or reduced visual effects |
| F7 | Toggle Dash to cursor |
| F8 | Toggle God Mode for testing |
| F9 | Skip the current set or boss during play. Disables personal best for this run. |
| [ and ] | Adjust beat timing by 5 ms |

**Pause to set the Music, Shots and Warnings levels.** Shots covers weapons, reclaims, pickups and upgrades. Warnings covers enemy arrivals and attacks, the rising warning, damage and an empty rack. The bass and pad cues in the first five boss fights belong to the track, so they follow Music.

Your personal best updates when a run ends, when you pause and when you leave early.

God Mode is available from Controls, Pause or F8. It blocks damage from collisions, projectiles and boss attacks. It stays on across tracks and retries until turned off or the game closes. Runs that used God Mode keep their score but cannot update the personal best, even if you turn it off mid-run.

**Press F9 during a fight** to jump straight to the next choice or fight. You receive the usual healing and unlock the next chamber at the start of the next track. Pick upgrades, relics, chips and weapon replacements yourself. Skipping the final boss ends the run. Skipping marks the run as a test even with God Mode off. Start a fresh run to compete for a personal best again.

Every dash travels up to 150 units, plus 15 units per tier of Stretch. The base cooldown is 0.75 seconds from launch. Launch on a kick for a 0.30-second recovery if you have not already used that kick to turn. By default Space follows your aim. Turn on Dash to cursor with F7 to target the pointer even after using F to shoot the nearest enemy. A nearer target shortens the dash. The target is fixed at launch.

### Movement and shooting

Tap a direction to nudge the ship a short distance. Hold to reach cruising speed and coast on release. Steer up to 90 degrees to carry speed through a bend. Press the opposite direction to brake faster. The twin trails follow your path independently of where you aim. Keep steering along a dash as you land to carry extra speed, or release movement before landing to stop at the endpoint. Dashing cancels incoming momentum.

Each Pulse shot kicks the ship away from the target. Buckshot increases recoil and Press has the strongest kick. Fire behind you for a burst of speed or shoot ahead to scrub speed. Repeats stay anchored and never push the ship.

**Hold Shift to focus.** You brake into a slow strafe at 45% speed with 60% less kick. The sight extends and spread angles narrow by half. Repeats keep the angles you fired with. Release Shift for a wider sweep or a running dash exit.

### Beat bonuses

**Count “one & two & three & four &.”** Kicks are half a second apart. The crosshair shows when a shot can earn an accent. Fire once per kick or add shots on the **&**. Leave at least 22 simulation ticks (about 183 ms) between manual shots for the bonus. You can still fire as soon as your weapon recovers. Automatic Latch shots cannot earn accents.

| Timing | Fire | Steer | Dash |
| --- | --- | --- | --- |
| Kick (±85 ms) | +1.3 damage on the opening wave and each repeat | Turn 90° or more to redirect momentum instantly | Recover in 0.30 s |
| **&** (±60 ms) | +7.8 radius on the shot and its repeats | Reverse for 20% extra speed for 0.125 s | Normal dash |
| First kick of the bar | Usual kick bonus | **Snap** adds 32.5% speed for 0.25 s to the turn | **Breakbeat** also clears bullets within 39 units along the dash |

Watch the colour of the crosshair and listen to the sound of the shot. Timing changes the attack and the ship’s movement without displaying a timing grade. Pause and the results screen count manual attacks and reclaims.

A turn and a dash share one movement bonus per kick. The first qualifying move wins. A dash ends a speed boost. Shooting, plucking and reclaiming have independent timing checks. Increase **Beat offset** in Pause if the sound reaches you late. The beat strip follows the music.

**Pluck a trail.** A manual shot on a kick or the **&** leaves a playable trail. Move clear of it. Look for the two mint arrows closing on the nearest part of the trail. Steer back through them on a kick to play an extra repeat. Try firing to the right on **1**, holding **W**, then switching to **S** on the **&** to return on **2**. Listen for the same pitch as the original shot.

A plain Pulse pluck deals 2.6 damage from a kick trail or 1.3 from an offbeat trail. Each trail can be plucked once between scheduled repeats. Its own scheduled kick already plays the note. Crossing several trails can play one note per kick, with the oldest eligible trail first on a tie. The shot keeps its pitch, aim and original place in the phrase. With Vinyl, cross the groove to refresh the moving records.

**Reclaim a trail.** Dashing through a trail always reloads it. Cross on the kick to clear the firing delay and charge your next shot. Time the crossing itself. The gold crosshair and thin gold bar under the tempo last through the next kick's timing window. Reclaiming several trails gives one charge.

The charge adds 1.3 damage to the initial hit, including a Latch shot. Reclaim on one kick and click Pulse on the next. That deals 3.6 damage up front and 2.3 on each scheduled repeat before any target bonuses. Holding the trigger spends the charge as soon as Latch can fire, so release it to save the shot for the beat.

### Enemy rhythm

Watch for a closing ring and listen for a rising chime. Enemies form over half a beat (0.25 seconds). On the open stage, reinforcements favour the direction you travel while still arriving from behind. Panning has no effect on their placement. The ring is harmless and shots pass through it. If you’re within 168 units when the ring closes, it shows a pause symbol. The enemy appears at that same spot when you move clear. Reinforcements start on sixteenth notes. At peak density, new rings appear every three sixteenths (0.375 seconds) in both modes.

Each enemy has a quiet sound that pans with its position and gets louder near the ship. Bugs and gunners tick on every beat. Tanks, shields and flankers accent beats 1 and 3, darts answer on 2 and 4, and amplifiers pulse on 1 and 2. Bosses keep their own entrance paths and sound on each volley.

Enemies glide between short pushes. Bugs push on every beat, tanks on beats 1 and 3, and darts on beats 2 and 4. Listen for extra accents from the track, especially the echoes in Dub Techno and the half-time snare in Dubstep.

**Watch the tank’s core.** In 4/4, tanks push on beats one and three and open their gold cores on two and four. A kick shot, its scheduled repeat or a pluck launched on an open beat deals 1.3 extra damage to that tank, once per strike. A single well-timed Pulse shot can take down a three-HP tank.

Gunners move on the beat to find their preferred range. Watch the ring around the gunner fill. A white aiming mark appears one beat before the shot and the gunner briefly stops moving. Each gunner fires every five beats. New gunners take the least crowded beat available. Projectiles travel at a steady speed after launch.

Bosses follow the accents in the [Soundcheck table](#soundcheck). Their ports wind up before each volley. Reduced effects keep the attack cues visible. Beat calibration adjusts player input timing only.

### Enemy progression

Standard opens the four Synth sets with 1, 3, 5 and 7 enemies. Watch for pairs in Intake and Override. Feedback and Redline bring in a steady stream of reinforcements. Enemy speed rises from 85% of normal in Intake to 90% in Override, 95% in Feedback and full speed in Redline. From Trance onward, enemies move faster each track. More reinforcements arrive in pairs so both enemies get the full warning. Standard also raises its crowd limit by one per track. Boss encounters keep their existing movement and reinforcement timing.

| Track | Movement multiplier in XP sets | Paired reinforcements | Standard arrivals | Quick Start arrivals |
| --- | ---: | --- | ---: | ---: |
| 2 · Trance | 1.04× | Every 10th cue | 34 | 57 |
| 3 · Dark Breakbeat | 1.10× | Every 8th cue | 49 | 58 |
| 4 · Dub Techno | 1.16× | Every 6th cue | 64 | 60 |
| 5 · Dubstep | 1.30× | Every 5th cue | 69 | 67 |
| 6 · Orchestra | 1.36× | Every 4th cue | 72 | 70 |

Counts include opening enemies and the first 30 seconds of each first set from a fresh downbeat, with room for every arrival. A full arena drops arrivals. Movement multipliers apply to each enemy’s base speed after set pressure. Dub Techno’s strong rhythmic pushes cover extra ground, so Dubstep gets a larger speed increase to keep the progression going.

Reinforcements speed up twice per Standard Synth set, at 10 and 20 seconds. Filling one third or two thirds of the XP bar early brings the corresponding speedup forward. Quick Start keeps its six bugs at the start, then opens Redline with eight enemies and uses the same XP thresholds for faster arrivals.

**Learn each enemy by its colour and outline.** Colours stay the same on every track. Bugs change their wings with the genre, and small marks inside every shell change too. The gunner is the only enemy whose colour changes noticeably with the palette.

| Enemy | Shape | Colour |
| --- | --- | --- |
| Bug | Small winged shell that flaps as it crawls | Hot pink |
| Dart | Narrow arrowhead | Orange |
| Tank | Two interlocking brackets around a core | Blue |
| Gunner | Spinning pinwheel inside a filling ring | Yellow, or pale pink in Ember and Tidal |
| Flanker | Wide arrowhead with a white tail | Lime |
| Shield carrier | Pentagon behind a long plate | Steel |
| Amplifier | Six-spoked wheel with dashed links | Purple |

Enemy shots are the only white lights with a solid red shell. Red floor markings show where an attack will land, and their arrows march the way it will travel. Kills burst in the colour of whatever died.

Arcs around the shell show the extra hits a basic enemy can take. Each kill drops one XP note outside boss fights.

| Track | Bug HP | Dart HP | Gunner HP | Tank HP | Encounter |
| --- | ---: | ---: | ---: | ---: | --- |
| Synth | 1 | 1 | 2 | 3 | In Standard, the eighth enemy announced in Intake is a dart. Override introduces a tank fifth and a gunner twelfth. |
| Trance | 1 | 1 | 2 | 3 | Flankers circle the ship and lock a path two beats before charging. Change direction once the line appears. |
| Dark Breakbeat | 1 | 1 | 2 | 4 | Shield carriers block incoming beams from the front for three beats per bar. Flank them, set a loop behind them or shoot on beat four. |
| Dub Techno | 1 | 1 | 3 | 4 | Amplifiers speed up linked attackers by 45% for the first two beats of each bar. Destroy the purple hub to break the links. |
| Dubstep | 1 | 2 | 3 | 5 | Mix up to two specialist roles. Keep a path clear to reclaim shots around shields. |
| Orchestra | 2 | 2 | 4 | 6 | The toughest armour makes beat bonuses and repeated hits particularly useful. |

Each new specialist starts alone for two seconds on its debut track. Later specialists replace bug spawns. Boss reinforcements use only the four basic types. After the first reinforcement, they arrive every 2.5 seconds in Standard and every 2 seconds in Quick Start.

## Simulation and rendering

Open the pause menu to change video settings. The game saves each change immediately. VSync is on by default, with no separate frame limit. Turn VSync off with F5 for the lowest input latency. The two settings are independent. An existing settings file keeps its earlier choice. Turning off VSync preserves your frame limit. The monitor and compositor may still impose a limit. Frame limits include 60, 90, 120, 144, 165, 200, 240 and 360. The simulation expects 120 physics ticks per second. One quarter note takes 60 ticks. A bar takes 240 ticks in 4/4, 210 in 7/8 and 150 in 5/8. Keep the physics project setting aligned with Sim.HZ.

- src/mode.gd defines each way to play: its routes, XP goals, starting rounds, crowd pacing and whether it can set a personal best. Add a mode there instead of adding a flag to the simulation.
- src/simulation.gd owns combat, chamber timing, seeded spawns, upgrades and the timeline. Input actions fire immediately and the fixed step advances motion and repeats.
- src/arranger.gd decides which stems play and what the live sequencer adds on each step. src/simulation.gd asks it once per step and keeps the resulting mix on its timeline, so the renderer only plays it back.
- src/encounter.gd holds everything the bosses do, with a section each for movement, attacks and shots. It also tracks reflections, lane strikes, charges and shockwaves. Their geometry and timers also drive the warnings in src/arena.gd. Each boss gets a separate random stream based on the run seed, track and retry number.
- src/catalog.json keeps the six weapon modules in a separate pool from the basic upgrades and relics.
- src/pulse.gd combines the equipped modules into a shot pattern and holds each strike’s wave and contact data. src/simulation.gd advances that state at 120 Hz and deals modules independently of the spawn and relic random stream.
- src/controller.gd handles input, local configuration, audio pooling, sampling interpolation and benchmarks. src/save_file.gd checks each settings file before swapping it in and keeps the previous one as a backup. src/capture.gd stages the PNG captures. src/score.gd plays the menu theme and victory transition, tunes the boss accent to the bass and mixes four stereo parts per track. The loops run together for eight bars, including when a part is silent, and resynchronize after a stall. Dark Breakbeat and Dub Techno keep the scoring kick on a fifth loop at every density. The Conductor plays the full backing and rolling bass together in audio/score/conductor.ogg. Prism plays audio/score/prism.ogg and fades in prism_reflections.ogg according to the distance between the copies and the core. Blue Note and Shredder play blue_note.ogg and shredder.ogg. Each brings in its matching _rage.ogg part over one beat below half health. Shredder also keeps shredder_serrate.ogg in sync and turns it up only from the start of tracking until the trail expires. Beat scoring stays on the simulation clock.
- src/arena.gd interpolates player, enemy and projectile positions between snapshots. Effects use a separate RNG, so drawing extra frames does not change the run.
- The Linux build prefers native Wayland and uses Godot’s Mobile renderer with Vulkan. phosphor/phosphor.gd checks the current window’s HDR support and switches the canvas and output together. phosphor/canvas.gdshaderinc converts procedural colours to linear RGB for the floating-point canvas. phosphor/glow.gdshader limits highlights after bloom.
- src/lighting.gd manages up to 36 beam lights across six shots, six recent flashes and a pool of 3,072 GPU sparks. phosphor/field.gdshader draws a different weave for each track: squares, triangles, bricks, honeycomb, speaker rings and tiered fans. It bends them with up to eight expanding ripples, each strike and the pull of the boss. The grid is almost still at rest. The effects clock freezes during pause.
- phosphor/shell.gd supplies the polygons for both intact enemies and their fragments. The renderer draws up to 108 fragments at a time, prioritising recent hits. phosphor/rotor.gdshader animates the six bosses and their reflections. The lit armour burns down clockwise with the boss’s health, and a broken halo appears below half. The Conductor’s baton lies flat as the red band strikes. Prism’s real core has coloured crystals and a solid gold eye.
- F6 reduces spark density and peak brightness. It disables bloom, shake, grid ripples, dash ribbons and loose fragments while preserving warning bands, enemy shots and reload markers.
- src/boss_music.gd tunes boss volleys and warnings to the eight-bar progression. It also synthesizes the chord for The Conductor’s guard in A minor, C major and G major at startup, so changing chords leaves the note spacing intact.
- src/synth.gd renders one stereo clip from a recipe and chamber pitch. src/timbre.gd decides which clips a build needs and caches them. It spreads the work over the title screen, prepares the sounds for offered cards while you choose and finishes any remaining clips before play resumes. Enemy arrivals and attacks use a separate pool of positional players. Simultaneous kills share one stereo impact from audio/kill.wav. Larger shells sound deeper and a kill streak raises the pitch by up to two semitones. Chain and crossing accents are grouped to leave room for warnings and the beat.
- src/preview.gd draws record sleeves for upgrades and relics, plus the shared weapon slots, chips and replacement cards. src/turntable.gd steers the title screen’s six traces with the pointer.
- src/main.gd draws menus. art/ includes exported textures, UI art and the Fira Sans and DejaVu font licences.

## Music sources

**Before launch**, revise the placeholder soundtrack across all six tracks.

All six tracks follow the opening eight-bar harmony. Synth plays its kick, snare and hi-hat from one eight-bar loop. The hi-hat lands halfway between kicks even as other parts enter. The separate bass uses the isolated notes with a 5 dB lift. The Conductor uses the same drum grid under the rolling bass. Odd Time keeps the live sequencer for its variable-length bars. At **+ Pad**, a warm synth chord swells between kicks and changes every two bars with the bass. Your shots carry the melody. The pad in `audio/score/synth_texture.ogg` continues through **Full Mix** and follows the shortened bars in Odd Time. Tracks 2–6 add four layers stored in audio/score/. Prism has reverse bass and a filtered pulse. Dark Breakbeat and Dub Techno keep unpitched Synth hits with the drums and bring the pitched samples in with the bass. Their boss arrangements follow the volley times in src/simulation.gd. Aftershock softens the kicks on beats two and four under Low Tide’s sliding sub, a half-time snare and echoed organ and reed phrases. Track 6 plays Riot, with its kick and drums in the loops. The Maestro plays the full mix from the entrance.

Run `python3 tools/score.py --synth` to regenerate the Synth drums, bass, full mix layer and The Conductor. Run `python3 tools/score.py --grooves` to regenerate Tracks 3 and 4 and their bosses with NumPy and FFmpeg (libvorbis and libmp3lame). In `build/Dark-Breakbeat.mp3` and `build/Dub-Techno.mp3`, the boss takes over at 0:16 and the low-health part enters at 0:24.

Run `python3 tools/finale.py` to regenerate Overdrive, Pressure and Rivet and their 16-second full mixes in `build/overdrive.mp3`, `build/pressure.mp3` and `build/rivet.mp3`. Use `python3 tools/finale.py --overdrive` for just the hard trance arrangement. Both commands also render a 48-second listening version in `build/overdrive-song.mp3`.

Run `python3 tools/furnace.py` to regenerate Furnace's Soundcheck stems and its 16-second loop in `build/Furnace-loop.mp3`. It also renders the full song, with a breakdown and drop, at the game's tempo in `build/Furnace-120.mp3` and faster in `build/Furnace-140.mp3`.

Run `python3 tools/sound_mods.py` to regenerate the four sound modules in `audio/mod_*.wav`. It shares the C++ step below.

Run `python3 tools/riot.py` to regenerate Riot, the music for Track 6 and The Maestro. It needs a C++ compiler to build `tools/riot_dsp.cpp` in a temporary directory. Add `--song` for the two-minute version, with a breakdown and drop, in `build/Riot.mp3`.

Track 5 uses the eight-bar Surge XT recording in `tools/low_tide.wav` (mono, 32 kHz, 16-bit PCM). It includes the filter sweeps and ducking for the kick and snare. The Open snare and clap use a 10.4 kHz cutoff and sit 2 dB below the original pair’s RMS level. Shuffle delays alternate sixteenths by 31 ms and lifts the hats 3 dB above the original level. The kick and rim keep their 4.6 kHz cutoff. The score bake also rebuilds Murk’s push, pull and second-ring cues from the encoded bass. Surge XT is only needed to change the synth sound.

Run `python3 tools/score.py` to regenerate the campaign music, including the menu theme, boss cues, layers and a 96-second listening copy in build/Sixtrack-sampler.mp3, plus the previews for Tracks 3 and 4, build/Prism.mp3 and build/Aftershock.mp3. Each track in the sampler lasts 16 seconds at full density. No music build step is required to play.

## Art sources

The ship, thrusters, weapons, shells and reward records are drawn in code. The palettes, enemy colours and boss colours live in [phosphor/phosphor.gd](phosphor/phosphor.gd). Floor colours for each track are in [src/lighting.gd](src/lighting.gd). The [art directory](art/) supplies the icon, wordmark, upgrade symbols, halo and fonts.

## Verify and export

Run **`make playtest`** from the repository root to refresh [the Linux build](build/Sixtrack.x86_64). Restart the game to pick up the new binary. Use `make help` for a short command list.

You need GNU Make, Python 3.8+, GNU `timeout` and Godot 4.8. The [Linux runner](tools/linux.py) looks for `godot` on PATH, then the default Linux Steam installation. Use `make playtest GODOT=/path/to/godot` to override it. Install matching Linux export templates for playtest and release builds.

| Command | Checks and outputs |
| --- | --- |
| `make playtest` | Script lint, quick combat, campaign progression, frame scheduling, Open Stage, Phosphor, save and input checks. Exports and launches the candidate headlessly for 120 frames before updating `build/Sixtrack.x86_64`. |
| `make test` | All headless suites, including 30 seeded survival runs, the audio mixer and Weapon Lab. Leaves the build unchanged. |
| `make balance` | Combat and survival tests, Standard and Quick Start pacing, then 672 Weapon Lab trials from source. Updates `build/Sixtrack-weapons.csv` after validation. |
| `make visual` | Video settings, menu input and pixel tests, then an automated PNG capture check from source on a virtual display. |
| `make release` | All headless suites, pacing and video tests, then startup, Weapon Lab, screenshots and a 1080p benchmark on the candidate export. Updates only the local Linux executable. |

The quick build skips the long bot trials. Add focused suites before the build with `make playtest EXTRA="score weapon_lab video"`. Choose any subset, for example `make playtest EXTRA=score` after changing the mixer.

The runner imports assets first, isolates test saves and checks both exit codes and Godot errors. Independent suites run side by side on up to half the CPU cores. To run one part of the combat suite, use `godot --headless --script tests/run.gd -- --part=saber`. The parts are `core`, `pulse`, `saber`, `lance`, `pace-standard` and `pace-classic`. Only verified files replace the previous outputs, using a rename on the same filesystem. Temporary files and captures are removed on exit. None of these commands deploys the game or generates gameplay video.

Rendered checks require `xvfb-run` with `xauth`, or `kwin_wayland` with Xwayland and `dbus-run-session`. They fail if neither is available. Use `make visual KEEP_CAPTURES=1` to inspect the verified PNGs in a temporary directory. The benchmark prints the adapter name so you can distinguish a software render from a GPU performance measurement.

The Weapon Lab export runs 504 wave trials and 168 boss trials across both trigger settings and both focus states. Compare the same loadout, stage, focus and trigger columns before and after tuning. Divide `clear_ticks` and `empty_ticks` by 120 to get seconds. [The trial script](src/weapon_trial.gd) uses the live campaign health, weapon code and boss encounter.

The Phosphor tests check that fragments tile each shell across all six tracks, keep enemy colours apart from each other and from shots, pickups and danger in every palette, validate impact direction and branch recall, and cover ripple limits, pause and reduced effects.

For a pacing check, `make balance` runs the `pace-standard` and `pace-classic` parts of `tests/run.gd`. It reports medians from five seeded God Mode runs per mode on the open stage. Track times include bosses and automatic transitions. The bot picks cards as soon as input unlocks, fires on eighth notes and dashes perpendicular to incoming shots in both sets and boss fights. It lines up one branch of Fork and moves closer to bosses with short-range builds. Opening set times count only play from the start of each set through the final XP pickup. Median Standard track times from Synth through Orchestra were 1:49, 2:01, 2:39, 2:15, 2:29 and 2:38.

| Opening set | Standard XP | Standard time | Quick Start XP | Quick Start time |
| --- | ---: | ---: | ---: | ---: |
| 1 | 8 | 11.72 s | 6 | 4.51 s |
| 2 | 20 | 24.76 s | 24 | 15.72 s |
| 3 | 24 | 29.42 s | — | — |
| 4 | 28 | 28.07 s | — | — |

The tests exercise all 42 loadouts with and without focus, reversed module order for the stacked gun, chamber selection, calibrated offbeats, rapid bursts, timed turns, plucks, overlapping Rattle waves, tank openings, disc travel, burst timing, shield clipping, early reclaim, upgrade interactions, the six-shot audio mix, silent card hover, acceleration, recoil, focused shots, dash momentum, timed reclaims, XP expiry, dash pickups, set rewards, chamber timing, spawn clearance, crowd limits, enemy rhythms, the enemy mix and three sets of 10 seeded survival runs. One pilot stays with Pulse. The others take Saber or Lance after The Conductor and keep it for the rest of the run. The survival pilots favour health, faster dash recovery and damage upgrades. The pacing runs keep choosing fixed card positions. All three survival pilots steer away from closing enemies and bullets, dodge Shredder’s locked charge and cross Aftershock’s ring. They compare 12 seconds of identical input at synthetic frame schedules from 24 to 1000 Hz. The benchmark is separate. It renders a busy set with six rounds and 36 paths, maintains roughly 29 enemies and measures five seconds after one second of warmup. The game reports FPS and frame time percentiles to stdout, then exits. To save UI previews, pass `-- --capture=/absolute/existing/directory` to the executable. Both diagnostic modes leave player settings alone.

Each suite extends [tests/suite.gd](tests/suite.gd), which counts failures and prints the line the runner looks for. [tests/lint.gd](tests/lint.gd) compiles every script with selected GDScript warnings raised to errors, such as unused or shadowed names.

GitHub Actions runs `make test` on pull requests and pushes to `main`. See [tests.yml](.github/workflows/tests.yml).

### Replay a reported run

Pause and results show the run’s **seed**. Start the game with `./build/Sixtrack.x86_64 -- --seed=1234` and choose the same mode to get the same formations, drafts and boss patterns. Later spawns also depend on how you move and shoot. The seed applies until you close the game. The loop length playtests always use their own fixed seed.

Each attempt also adds one line of JSON to `runs.jsonl` in the game’s data folder, usually `~/.local/share/godot/app_userdata/Sixtrack/` on Linux. It records the version, mode, seed, build and result, then the time, XP, missed notes, hits taken and Tap healing for each set or boss. The file stays on your computer. At 1 MB the game starts a new one and keeps the last as `runs.jsonl.old`.

## Web playtest

Run `tools/web.sh` with Godot 4.8 and its Web export templates installed. The script looks for `godot` on PATH, then checks the default Linux Steam installation. Set `GODOT` to override the executable path. The script packages the release in `build/web/` and compresses the engine to fit Cloudflare's per-file limit. The loader uses WebGL 2 and streaming gzip decompression in modern browsers.

Serve the packaged directory locally with `python3 -m http.server --bind 127.0.0.1 --directory build/web`. Open [localhost](http://127.0.0.1:8000/) and try Quick Start.

### Deploy to Cloudflare

Run `tools/deploy.sh` from the repository root to build and publish the live playtest to the Worker in `wrangler.toml`. It uses Wrangler 4 on PATH or falls back to `npx --yes wrangler@4`. If needed, sign in first with `npx wrangler@4 login`.

Use `tools/deploy.sh --dry-run` to check the build locally without uploading. Each build runs a headless startup check and stages only the new web files in a temporary directory, leaving `build/web/` untouched.

To test a release before going live, run `tools/deploy.sh --preview` and try Quick Start at the preview URL. Then run `tools/deploy.sh --promote <version-id>` with the ID printed by Wrangler to publish that exact version without rebuilding.

The Linux and web builds target mouse and keyboard. Steamworks, Steam Input, controller navigation, and a Windows export preset are future milestones.
