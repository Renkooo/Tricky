# STATUS — where the project is (handoff file)

Read this first when you take over. Update it after every finished task (orchestrator).
Detailed decisions: `docs/DECISIONS.md` · history: `git log --oneline`.

_Last update: 2026-12-05_

## Milestones
| Milestone | State |
|---|---|
| M0 skeleton | ✅ done, confirmed by René |
| M1 single tower | ✅ done, confirmed by René (after 2 feedback rounds) |
| M2 modes Race/Survival/Puzzle solo | ✅ done, confirmed by René (after feedback rounds) |
| M3 networking | 🟡 code done + QA fixes merged to `main`; local headless 3-player test passed, **waiting for René's visual/Tailscale playtest** |
| M4 spells & orbs | 🟡 code done + automated QA merged to `main`; **waiting for René's playtest** |
| M5 bots + Training | 🟡 code done + automated QA; waiting for René's playtest of bot feel and disconnect takeover |
| M6 more modes (Co-op, Sabotage, Battle royale, Chaos) | 🟡 code done + automated QA merged to `main`; **waiting for René's playtest** |
| M7 map editor | 🟡 code done + automated QA merged to `main`; **waiting for René's playtest** |
| M8 UI, settings, cosmetics | 🟡 code done + automated QA merged to `main`; **waiting for René's playtest** |
| M8.1 UI overhaul + M9 art & audio | ✅ merged to `main` 2026-12-03, René approved the layout; audio still to be listened to |
| M10 campaign + release 1.0.0 | 🟡 merged to `main` and pushed 2026-12-03 on René's request; still to playtest: Windows .exe, Mac↔Windows match, level fairness, audio |
| Reference-game feel + release 1.0.1 | 🟡 physics/controls, effects/character timing and the Puzzle drop fix merged to `main`, pushed and tagged `v1.0.1` 2026-12-05 on René's request; details to tune after his playtest |
| 10 players + spells hit everyone + release 1.1.0 | 🟡 merged to `main`, pushed and tagged `v1.1.0` 2026-12-05 on René's request; to playtest: 10 players over network, spell balance, perf |
| Linux desktop + release automation 1.2.0 | 🟡 prepared locally with 1.1.0 gameplay intact. The tagged release builds and checks Linux, Windows, and macOS before publishing. Cross-platform multiplayer still needs a playtest. |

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
- M4 smoke: add `mode=race spells=1 latency=100 loss=5` on host and 2 clients; clients add `pieces=50`. It injects an orb pickup/cast and exercises all 13 effects. F1 in a debug match opens spell triggers.
- M5 smoke: host `res://net/dev/match_smoke.tscn -- role=host clients=1 bots=1 bot_skill=hard mode=race port=7799`, client `-- role=client mode=race pieces=20 port=7799`.
- Map editor (simplified, #25): main menu -> Map editor (F12 in debug). Tools: Solid, Crumble, Eraser, Finish line, Laser line, Mirror, Clear; settings: name, scenery, modes; plain-language checks; one-click Play-test (saves, solo match, returns). Spawns are automatic. Every control has a tooltip.
- M8 manual: Settings (Controls rebinding / DAS-ARR, Audio, Video, Profile = character/block style/colour). Lobby: own look picker, match presets, Custom difficulty. Cosmetics gallery: `godot --path game res://assets/dev/cosmetics_gallery.tscn`.
- M6 manual: Training vs bots → mode Sabotage / Battle royale / Chaos / Co-op (Team size + Base goal options). Online lobby: host picks mode, team size (co-op), base goal (chaos). Sandbox F1: map picker + crumble / low gravity / ice / grow / meteor buttons.
- M5 manual: main menu → Training vs bots → choose 1–5 bots and Easy/Medium/Hard. Online host adjusts bot count/skill in lobby. A joining human takes one bot slot if full; a player who disconnects during a match is replaced by a Medium bot.
- M4 manual: lobby host toggles spells/individual allowed spells; touch a gold or purple orb with the falling piece, press J/K to cast (dark spells hit every opponent since 2026-12-05). HUD = two spell icons under each character (no text) + cast feed top-left.

## René's standing wishes (don't lose these)
- Talk to René in Slovak; **all in-game text in English**.
- GitHub issues workflow: watch Renkooo/Tricky for new issues, assign each to Renkooo, comment when work starts and when done (Slovak, short), commits carry `Fixes #N`, push to `main` closes them. **Release (tag) only when René explicitly says so.**
- **Never pop up game windows on René's screen** from agents/tests: use `--headless`; for screenshots launch off-screen (`--position -10000,-10000`), unfocused, and auto-quit. Only open a visible game when René asks to play/see it.
- All tuning in data: `game/config/tuning.json` (global feel), `game/presets/difficulty_*.json`, `game/core/materials/materials.json`, `game/modes/*/mode.json` (incl. `by_difficulty`).
- Camera: frames platform→spawn, zooms out up to a cap, then crops the bottom. Multiplayer = ONE shared view framing all players' ranges.
- Piece feel: tuck into gaps, side bump = real contact (lands with velocity), graze overlap instead of slipping, ghost = vertical beam.
- Survival: 3 fixed lives, piece budget, winner = first to use all pieces or last alive. Puzzle: shared laser, touching allowed, only sticking above counts; EVERY drop → own tower shifts up 1 (Hard: laser lowers for all), queued 0.4 s apart; a shift that pushes pieces over the laser zaps only those and ends that player's round.
- Physics + controls now follow the reference game numbers (2026-12-04, see DECISIONS); needs René's playtest. All three difficulties share the same friction/damping now.
- Effects + character animation follow the reference game timing too (2026-12-04, in `main` since 1.0.1, `config/tuning.json` → `fx`): shakes, contact dust, nudge trail/lean, character hovering beside the tower top, flying cross on a lost life. Needs René's playtest (is the hovering character OK in narrow opponent columns?).

## Open items / known issues
- 10 players (2026-12-05): limit 10 everywhere (lobby, modes, 1–9 training bots, 10 colours, target keys removed later the same day: harmful spells / sabotage hit every opponent, co-op teammates never). 7+ players → opponents in 2 rows (`camera.opponent_rows_from_players` / `opponent_max_rows`). Snapshots split / HUD chunked under MTU; above 6 players towers sync at 15 Hz. Perf on René's Windows PC (race, hard bots, 1080p): 6 players 47 fps avg, 10 players 32–35 fps avg / ~21–25 fps 1 % low → needs optimisation if it feels laggy. Characters/skins repeat (6 of each). Lobby `LobbyFormat.slot_row` texts not in strings.csv. Godot 4.7.2 on this Windows PC: `%LOCALAPPDATA%\Programs\Godot\` (+ Windows export templates); GodotSteam 4.24 win64 in `game/addons/godotsteam/` (gitignored).
- M10: bots slower by René's drop rule (`config/bot_profiles.json`): Race finishes (runs=3) easy 1, medium 0, hard 0; Survival 0/0/1. Campaign with a hard bot as player: L18 1/4, L9 2/4, L16 2/4 (318 s). `_cl_hud` message ~1.4 KB > MTU with 5+ players in sabotage. Perf (M5, 6 players, vsync off): race 125 avg / 66 1% low, chaos 118 / 66; tool `res://ai/dev/perf_match.tscn`.
- M9: per-column cameras (SubViewport per tower, fixed scale `camera.max_visible_cells` 28, spawn clearance 14) — René to judge zoom. Next-piece panel can sit over a neighbour column with 4+ players. Remote painted platforms only test-verified. Font: waiting for René (OFL Nunito/Fredoka?).
- M8: on clients a remote player's character does not play `react` when their piece drops (host/offline only). Screen shake exists since 2026-12-04 (setting turns it off). Characters/skins are procedural placeholders (ART_REQUESTS.md lists painted replacements for M9).
- M7/M6: Chaos with René's settings (wind/tilt 0.5 + events) — Hard bot rarely holds the finish (noisy, 0–2/3); see-saw now 0.15 deg/load, max 10°. Needs René's human playtest. Stale user-data copies were shadowing repo maps/presets until 2026-12-03 (fixed; backup in ~/Library/Application Support/Tricky/stale_defaults_backup_2026-12-03) — earlier M5/M6 bot numbers were measured with stale presets.
- M6: Chaos is not winnable for Hard bots (max wind+tilt+events beat friction; works with them off) — René to decide (lower finish / soften). Network smokes (5 players) passed for all new modes but no full round was played to the end over the network. Two bots on one co-op tower still drop pieces. Meteors not in snapshots; remote views show crumble without the 1 s shake; non-owner co-op teammates have relay latency; Mirror spell does not affect relayed co-op teammates. Files over 250 lines: net/match_sync.gd 403, core/tower/tower.gd 333, spells/spell_system.gd 267, autoload/Match.gd 260 (split in M8).
- M3 not yet tested by humans over a real network (Tailscale) or Mac↔Windows.
- M4 needs visual/feel testing of all effects and orb placement; headless 3-player race with 100 ms / 5 % loss passed.
- M5 bots were rewritten after René's playtest (wrong heightmap); numbers in DECISIONS. Tall-tower stability fixed (solver/damping). Bots retuned on new physics (data only): Race finishes /10 Easy 4, Medium 5, Hard ~7 (Hard still drops ~8-10 pieces/race); Survival Easy 4, Medium 4, Hard 8. Easy vs Medium finish rate close (Easy much slower). Puzzle: 4 odd-platform maps added, laser ~10 rows up; Hard packs ~+50 % more than Easy (gap mainly from a sloppier Easy, Hard near map capacity). Former Puzzle exec_err was a bot_eval measurement bug (real 0 %). M5 needs human playtesting against Easy/Hard (including spells), five-bot performance on screen, and disconnect takeover over a real network. The host restores settled pieces from its latest snapshot; the in-flight piece is skipped.
- M5 automated QA: Training with 1–5 bots, pure placement search, bot slot replacement, host takeover, and localhost host+client+bot Race smoke passed. Full build: 163/163 tests; Windows/macOS ZIPs produced and checked for archive integrity. Godot logged only a non-fatal sandbox error saving editor settings outside the repo.
- `RuleSet.platform_variant` unused (deferred to M7).
- Race has no fail state (René didn't ask for one yet).
- Hard preset is slippery; wind on Hard is just above friction hold — needs playtest.

## Next step
After René tests M8 (and M6–M7, M3–M5 over Tailscale), take feedback; then **M9 art & audio pass**.
