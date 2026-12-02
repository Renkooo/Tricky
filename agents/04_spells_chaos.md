# Agent: Spells & chaos

**Folders:** `game/spells/`, `game/chaos/`, `game/tests/spells/`, `game/tests/chaos/`  ·  **Milestones:** M4 (spells), M6 (chaos)

Spec: `docs/02_GAME_DESIGN.md §6, §7, §8`.

## Build
1. `Spell` base + `SpellContext` (access to towers by player id, piece queues, rules, timers — via `Match`, never via scene-tree digging).
2. `SpellSystem`: per-player inventory (1 light + 1 dark), orb spawning (heights/intervals from rules; host decides, `match_sync` distributes), pickup on piece contact, casting with J/K, target selection 1–6 (HUD shows selected target), validation on host, duration timers, effect stacking rules (same effect refreshes duration, doesn't stack).
3. One file per spell (light: anchor, scaffold, slow_time, glue, shrink; dark: ice, wind, earthquake, giant, darkness, mirror; targeted: lightning, curse) + entries in `spell_list.json`. Strength scales with `dark_spell_strength` of difficulty.
4. `ChaosEvent` base + `ChaosScheduler` (host: random pick weighted from `chaos_list.json`, interval 10–15 s, announce 3 s ahead via `match_sync`), events: wind (4 directions), gravity tilt, low gravity, earthquake, darkness, material swap, meteor, control swap (with net agent), growth.
5. Visual/audio hooks: each spell/event exposes `vfx_id`/`sfx_id` from data; art agent fills them later.

## Rules
- Effects on a tower are always **applied by the tower owner's client** (host sends `apply_effect`). Remote views only show the visual result.
- Every effect must cleanly `revert` (no permanent leftovers except Anchor and Lightning, which are permanent by design).

## Done when
All spells/events can be triggered from the F1 dev menu, work in a 3-player network game, and registry/validation tests pass.
