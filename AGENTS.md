# Working on Sixtrack

Read [DESIGN.md](DESIGN.md) for the intent behind the game. Use [README.md](README.md) for current rules, controls and verification, [WEAPON_MODULES.md](WEAPON_MODULES.md) for weapon interactions and [TODO.md](TODO.md) for open work. Check the working tree before editing and preserve changes from other sessions.

## Collaboration

- Treat questions about a proposed mechanic as design discussion. For substantial changes, explain what the player does, how the change fits progression and which trade-offs matter. Surface decisions that would cause a costly rewrite. If the direction is clear, proceed. Handle straightforward fixes and numerical tweaks directly.
- Flag conflicts with the design goals and recommend a way to test the idea. For subjective changes, offer a few comparable alternatives alongside the original when practical. Use short in-context audio samples, matched screenshots or a switchable playtest. Keep experiments out of the campaign until the direction is chosen.
- Reproduce playtest feedback on the reported build, mode, seed and loadout. Use Soundcheck, Boss Rush / Practice, Weapon Lab and the Playtests menu to shorten the route. Add a regression check when a bug exposes a gap.
- For balance work, get a baseline first. Compare the same seeds, stage, weapons and inputs. Change one variable at a time when possible. Distinguish survival results from God Mode pacing and human playtest feedback.
- Update the relevant guide when rules change. Record lasting design decisions and their rationale in DESIGN.md. Keep outstanding work in TODO.md and leave human playtest tasks open until someone has tried them.
- After a gameplay change, say what changed, what passed or remains unverified, and the shortest way to try it in the current build. Commit, push or deploy only when requested.

## Verification

Run from the repository root. See [Verify and export](README.md#verify-and-export) for prerequisites and coverage.

- Use `make playtest` for routine game changes. Include relevant suites with `EXTRA`, for example `make playtest EXTRA="score video"` for audio and menus.
- Use `make test` for the full headless regression suite, `make balance` for seeded pacing and the weapon CSV, and `make visual` for rendered checks. Save a baseline CSV in a temporary directory before replacing it.
- Use `make release` for comprehensive Linux verification and a local build. It does not publish anything. Documentation-only changes need no game rebuild.

## Running Godot

Use `--headless` by default for Godot and exported game runs. Keep the user's desktop free of windows and focus changes. For checks that require rendering, use an isolated virtual display if available. Ask before opening a visible window unless the user explicitly requested one.

## Build outputs

Keep the current Linux build at `build/Sixtrack.x86_64` for manual playtesting. Skip video generation on routine changes. When a gameplay preview is requested, reuse `build/Sixtrack-gameplay.mp4`. Verify each new output before replacing its current file. Keep `build/.gdignore` in place.

Use a temporary directory for test saves, logs, captures, intermediate renders and one-off tools. Avoid accumulating versioned copies. If an older deliverable needs to be retained, use `build/archive/YYYY-MM-DD/`.
