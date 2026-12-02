# Decisions log

- 2026-12-02 — Engine pinned to Godot 4.7.2 stable (Homebrew cask); GUT 9.7.1 vendored in `game/addons/gut`.
- 2026-12-02 — Input actions are registered in code by `Settings.apply_key_bindings()` (defaults in `Settings.DEFAULT_KEYS`, overrides from `[input]` in settings.cfg), not in project.godot — one source of truth for rebinding in M8. Action names: move_left_half, move_right_half, move_left_full, move_right_full, soft_drop, hard_drop, rotate_cw (Space, M), rotate_ccw (N), cast_light, cast_dark, target_1..6, pause.
- 2026-12-02 — `user://` is a custom dir "Tricky" (`config/use_custom_user_dir`), so on macOS the data folder is `user://data` = `~/Library/Application Support/Tricky/data`. Windows export uses `<exe_dir>/data`. In the editor, overrides come from `user://data`.
- 2026-12-02 — Registry indexes data files by their `"id"` field (not file name); user folder files with the same id override res:// ones. Files without `format_version`/`id` are skipped with push_error.
- 2026-12-02 — Export presets: JSON included via `include_filter="*.json"`; `tests/` and `addons/gut/` excluded. Windows `application/modify_resources=false` (no rcedit needed on Mac); custom .ico/.icns icons deferred to M9.
- 2026-12-02 — Translations (`ui/strings.csv`, sk/en) deferred to M8; placeholder menu uses plain Slovak text.
- 2026-12-02 — Grid: `Grid.map_cell_to_px` returns the cell centre; tower-local origin = bottom-left of map cell (0,0), y negated.
- 2026-12-02 — Pieces: origin = top-left of the square bounding box (I=4, O=2, others=3); cells rotate clockwise inside the box, so only the origin x snaps to half cells. Rotations 1–3 are computed from rotation 0.
- 2026-12-02 — PieceQueue shuffles with its own RNG (Fisher-Yates), not `Array.shuffle()` (global RNG), so sequences match across peers.
- 2026-12-02 — RuleSet fields are flat (`wind`, `gravity_tilt` read from the preset's `modifiers`); int/float JSON coercion allowed, other type mismatches → push_error + default.
- 2026-12-02 — Shrunk/giant piece variants deferred to M4 (spells).
- 2026-12-02 — Wind and gravity-tilt modifiers moved from M1 to M2 (roadmap puts Hard modifiers in M2).
- 2026-12-02 — ControlledPiece is a plain Node2D (not a body); collision checks are `PhysicsDirectSpaceState2D.intersect_shape` per cell (PieceProbe, cells shrunk 0.5 px so resting contact is not overlap). Falling checks per physics tick; hard drop/ghost step one cell then bisect.
- 2026-12-02 — Lock delay 0.15 s is NOT reset by sliding/rotating (no infinite stalling); hard drop lands instantly. Controlled piece falling below the drop line is freed and reported as `piece_dropped`.
- 2026-12-02 — Tower spawns a piece at the lower of (map spawn row, 6 cells above the tower top) so tall maps do not make the player wait. Tower height = cells above platform row 0 (piece top at the top of row h gives h), counting only settled pieces slower than 20 px/s, refreshed every 0.2 s.
- 2026-12-02 — Drop line = 3 cells below the lowest platform cell; for settled pieces the piece's centre of mass is compared. All towers share layer 1 of the physics world; separate towers must be placed apart in world space (revisit for networking/TowerView).
- 2026-12-02 — Physics: 120 ticks/s, 2D solver iterations 24. `Tower.setup(player_id, map: Dictionary, rules, piece_seed=-1)` takes the raw Registry dictionary until MapData exists; commands reach the tower via `Tower.handle_command(cmd, arg)`.
