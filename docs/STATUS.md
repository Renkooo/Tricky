# STATUS — where the project is (handoff file)

Read this first when you take over. Update it after every finished task (orchestrator).
Detailed decisions: `docs/DECISIONS.md` · history: `git log --oneline`.

_Last update: 2026-12-02_

## Milestones
| Milestone | State |
|---|---|
| M0 skeleton | ✅ done, confirmed by René |
| M1 single tower | ✅ done, confirmed by René (after 2 feedback rounds) |
| M2 modes Race/Survival/Puzzle solo | ✅ done, confirmed by René (after feedback rounds) |
| M3 networking | 🟡 code done + QA fixes merged to `main`; **waiting for René's playtest** (local multi-instance + Tailscale) |
| M4–M10 | not started |

## Environment
- Godot 4.7.2 (`/opt/homebrew/bin/godot`, Homebrew cask), export templates 4.7.2 installed on René's Mac.
- GUT 9.7.1 in `game/addons/gut`. Run tests: `cd game && godot --headless --path . --import --quit; godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit`
- Build both zips: `./build.sh` (tests first). Output in `export/`.
- Branches: work on `m<N>-<topic>`, merge `--no-ff` into `main`. Subagents in worktrees commit on their own branch; orchestrator merges.

## How to try things quickly
- Game: `godot --path game` → Play solo / Play online.
- Dev sandbox (one tower, F1 debug panel): `godot --path game res://core/sandbox/sandbox.tscn`
- Dev match without menus: `godot --path game res://modes/match_scene/dev_match.tscn -- mode=puzzle difficulty=hard`
- Network smoke (headless): host `res://net/dev/match_smoke.tscn -- role=host port=7790 clients=2`, clients `-- role=client port=7790` (+ `latency=100 loss=5`).

## René's standing wishes (don't lose these)
- Talk to René in Slovak; **all in-game text in English**.
- All tuning in data: `game/config/tuning.json` (global feel), `game/presets/difficulty_*.json`, `game/core/materials/materials.json`, `game/modes/*/mode.json` (incl. `by_difficulty`).
- Camera: frames platform→spawn, zooms out up to a cap, then crops the bottom. Multiplayer = ONE shared view framing all players' ranges.
- Piece feel: tuck into gaps, side bump = real contact (lands with velocity), graze overlap instead of slipping, ghost = vertical beam.
- Survival: 3 fixed lives, piece budget, winner = first to use all pieces or last alive. Puzzle: shared laser, touching allowed, only sticking above counts; drop → own tower shifts up 1 (Hard: laser lowers for all).
- Physics fine-tuning postponed ("doladíme potom").

## Open items / known issues
- M3 not yet tested by humans over a real network (Tailscale) or Mac↔Windows.
- `RuleSet.platform_variant` unused (deferred to M7).
- Race has no fail state (René didn't ask for one yet).
- Hard preset is slippery; wind on Hard is just above friction hold — needs playtest.
- `MatchOptions` duplicates SoloSetup option logic (refactor in M8).
- `tower.gd` ~251 lines — next core change should move logic into a helper.

## Next step
After René confirms M3 → start **M4 Spells & orbs** (spells-chaos agent; see `agents/04_spells_chaos.md`, `docs/02 §6`).
