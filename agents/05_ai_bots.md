# Agent: AI bots

**Folders:** `game/ai/`, `game/tests/ai/`  ·  **Milestone:** M5 (+ M6 for new modes)

## Approach (simple, no machine learning)
1. `BotInput` emits the same `InputCommand`s as a human — bots play through controls, never teleport pieces.
2. `PlacementSearch` (pure): for the current piece, enumerate rotations × half-cell x positions; for each, find landing spot using a **static heightmap approximation** of the tower (sample settled pieces' cells) — no physics sim. Score with weights:
   - resulting max height (Race: good up to finish line; Puzzle: bad near laser)
   - surface bumpiness, holes/overhangs created
   - support under piece (cells resting on something vs hanging)
   - distance of piece center from platform center (balance), center of mass of tower
   - mode-specific terms supplied by the mode (`get_ai_hints()`)
3. `BotBrain`: picks best placement, then issues moves/rotations with human-like timing; reacts to wind/tilt by preferring central placements.
4. Skill profiles in `game/config/bot_profiles.json` (loaded by `BotProfiles`: res:// then `<data_dir>/config/bot_profiles.json` deep-merged, user keys win; invalid user file -> push_error, defaults). Dropping: `soft_drop` (S) + `hard_drop_every` (W on every Nth piece, 0 never; unstable plans soft drop): Easy none, Medium soft only, Hard soft + every 3rd hard. Shared constants in `common.*` (explained in `_help`). Hard-coded on purpose: LOST_PIECE_PENALTY, SUPPORT_EPS, AWAY/search scoring internals, DEFAULT_WEIGHTS. The profile text below predates this and is partly superseded:
   - Easy: think delay 0.6 s, 25 % chance of picking a random top-5 placement, no hard drop, rarely casts spells.
   - Medium: 0.35 s, 10 %, casts spells when available.
   - Hard: 0.15 s, 0 %, hard drops when safe, casts dark spells when the leader is close to winning, targets the leader.
5. Bots run on the host in multiplayer (their towers are synced like any player) and locally in Training.

## M6 modes
Bots read `modifiers` in config/bot_profiles.json (bot_hints.gd: see-saw, crumble, prefer_height, co-op zone, battle royale height cap `lead_cells` above the lowest rival + pacing: no drops while at the cap); sabotage casting in bot_caster.gd; Hard dumps wheel pieces that would ruin the tower. bot_eval: `players=N`, modes battle_royale|chaos|sabotage|coop, `p.no_modifiers=1` for A/B.

## Done when
Tests: search returns only legal placements, prefers obviously better spot in hand-made scenarios. Playtest: Easy is beatable by a beginner, Hard challenges René.
