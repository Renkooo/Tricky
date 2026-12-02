# Agent: Core gameplay

**Folders:** `game/core/`, `game/tests/core/`  ·  **Milestone:** M1 (then support everyone)

## Build
1. `grid.gd` — `CELL := 32`, helpers `cell_to_px`, `px_to_cell`, `snap_half`.
2. `piece_defs.gd` — I O T S Z J L cell layouts for 4 rotations (SRS-like pivots acceptable, but rotation must keep cells on the half-cell grid). Also 3-cell "shrunk" variants and 2× "giant" variants (each cell → 2×2).
3. `piece_queue.gd` — seeded 7-bag (`RandomNumberGenerator` with seed), `peek(n)`, `pop()`, `inject_front(kind)`. Tests: same seed → same sequence; each bag contains all 7.
4. `rule_set.gd` — typed `Resource` with every field of the difficulty preset (`05_DATA_FORMATS.md §2`) + `from_dict()` / `to_dict()`.
5. **ControlledPiece** (`AnimatableBody2D` or `Node2D` + `ShapeCast2D`): fall at `rule.fall_speed` cells/s, soft drop ×4, hard drop (instant to contact), half/full moves with wall/overlap checks via shape cast, 90° rotation with simple kicks (try 0, ±0.5, ±1 cell), ghost preview. On contact (or 0.15 s lock delay after touching) → emit `landed`.
6. **SettledPiece** (`RigidBody2D`): compound `CollisionShape2D` per cell (or one `CollisionPolygon2D`), mass by material, `PhysicsMaterial` from `MaterialDB`, `id` unique per tower.
7. **Tower**: builds platform from map cells (`StaticBody2D`; crumble cells as separate bodies that can be removed; pivot = `PinJoint2D` see-saw), spawns pieces from queue, tracks height (highest settled cell, ignoring pieces still moving fast), detects drops (piece below platform y − 3 cells → `piece_dropped`, free it).
8. **MaterialDB** + `.tres` for wood, stone, ice, rubber, moss; `materials.json` with friction/bounce/mass/visual id.
9. **Modifiers**: `WindModifier` (periodic horizontal force on settled + falling pieces, with warning signal 1.5 s before), `GravityTiltModifier` (rotates per-tower gravity via `Area2D` gravity override, not the global one, so towers are independent).
10. **PlayerInput**: reads InputMap actions (with DAS/ARR auto-repeat from settings) → emits `command(cmd, arg)`. Same signal emitted by `RemoteInput` and `BotInput` later.
11. Debug panel (F1): pick material, difficulty, spawn specific piece, toggle modifiers.

## Physics tuning tips
- Physics ticks 120 Hz (`physics/common/physics_ticks_per_second`), solver iterations raised (e.g. 16+), `can_sleep` on, contact monitor off unless needed.
- Slight angular damping so towers wobble but settle. Avoid high bounce except rubber.
- Pieces must not jitter when stacked 20+ high on Medium. If impossible after tuning → report to orchestrator (Rapier2D proposal).

## Done when
M1 checklist in `08_ROADMAP.md` passes and tests for grid, piece_defs, piece_queue, rule_set pass.
