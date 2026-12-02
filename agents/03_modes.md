# Agent: Game modes

**Folders:** `game/modes/`, `game/autoload/Match.gd`, `game/campaign/`, `game/tests/modes/`  ·  **Milestones:** M2, M6, M10 (campaign)

Spec: `docs/02_GAME_DESIGN.md §5, §10`.

## Build
1. `GameMode` base (interface in `03_ARCHITECTURE.md §3`) + reusable components:
   - `LivesComponent` (lives per player, emits `life_lost`, `out_of_lives`)
   - `FinishLineWatcher` (height ≥ line for `hold_time_s` → `reached`)
   - `LaserWatcher` (settled piece touches laser row → `crossed`)
   - `PieceCounter` (placed / target)
   - `RoundScorer` (ranking → points from rules)
2. `Match` autoload: phases `LOBBY → COUNTDOWN → PLAYING → ROUND_END → MATCH_END`, rounds, scores, RuleSet resolution (preset + custom overrides + map modifiers), player list, teams.
3. Modes in order: **Race, Survival, Puzzle** (M2), then **Co-op, Sabotage, Battle royale, Chaos** (M6), each folder = `mode.json` + `<id>_mode.gd` (+ small helpers). Keep each mode script small by using components.
   - Co-op: one shared Tower with multiple spawns/ControlledPieces; team ranking.
   - Sabotage: points for clean placement (no drop within 3 s), spend via `SpellSystem`-like UI to `inject_piece` into target queue; disable spells.
   - Battle royale: crumble platform cells on interval (warn 2 s before: cell shakes/flashes), lowest-tower life loss every 45 s.
   - Chaos: Race/Survival base + `ChaosScheduler` + max modifiers.
4. Campaign (M10): level loader from `campaign/*.json`, star evaluation, local progress save, campaign select UI hooks.
5. Training: wraps any mode with bots (uses AI agent's `BotInput`).

## Rules
- No mode logic outside `modes/`. Modes never touch networking directly — they call `Match`/`match_sync` functions.
- Every mode works with 1–6 players (where `min/max_players` allow) and with bots.

## Done when
Mode-specific tests (scoring, elimination, win conditions with fake towers) pass and the milestone checklists pass.
