# 05 — Data formats

All JSON, UTF-8, 2-space indent, `"format_version"` on every file. Loaders validate and print clear errors (file + field) instead of crashing.

## 1. Map (`game/maps/<id>.json`)
Coordinates: grid cells, **x from left (0..w-1), y from bottom (0 = lowest row)**.

```json
{
  "format_version": 1,
  "id": "race_meadow_narrow",
  "name": "Lúčny kopec – úzka",
  "author": "René",
  "background": "meadow_hill",
  "grid": { "w": 10, "h": 40 },
  "modes": ["race", "chaos", "sabotage"],
  "difficulties": ["easy", "medium", "hard"],
  "platform": [
    { "x": 3, "y": 0, "type": "solid" },
    { "x": 4, "y": 0, "type": "solid" },
    { "x": 5, "y": 0, "type": "solid" },
    { "x": 6, "y": 0, "type": "solid" }
  ],
  "lines": { "finish": 30, "laser": null },
  "lasers": [ { "axis": "h", "at": 20 }, { "axis": "v", "at": 5 } ],
  "spawns": [ { "x": 5, "y": 38 } ],
  "mode_values": {
    "survival": { "pieces": 30 },
    "battle_royale": { "crumble_interval_s": 20 }
  },
  "modifiers": { "wind": 0.0, "gravity_tilt": 0.0 }
}
```
- `type`: `solid` | `crumble` | `pivot`. A Chaos see-saw = solid cells + exactly one `pivot` cell under them.
- `lines.finish` / `lines.laser`: row index or `null`. Race/Co-op/Chaos/Sabotage need `finish`; Puzzle needs at least one laser.
- `lasers` (optional, Puzzle): any number of `{"axis": "h"|"v", "at": int}`. `h`: `at` = row (like `lines.laser`, above the platform). `v`: `at` = column boundary 1..w-1 (between columns at-1 and at); a settled piece with cells on both sides is zapped, one fully on a side is fine. When `lasers` is present it wins; when absent, `lines.laser` counts as one `h` laser (old maps keep working, shipped maps are unchanged). The editor saves `lasers` and also `lines.laser` = the first `h` laser (old readers). Parsing: `MapLasers.parse`. Drop penalty `lower_laser_all` lowers only `h` lasers. Campaign `laser_line` replaces the `h` lasers with that one row.
- `spawns`: 1 for most modes, 2–3 for Co-op. If missing, spawn is centered at top.
- `modifiers` are map-level extra strength added on top of the RuleSet (0..1).
- Validation rules (used by game and editor): platform not empty; required lines present for each listed mode; co-op needs ≥2 spawns; pivot count ≤1 and supported; all cells inside grid; finish/laser above highest platform cell; `v` lasers strictly inside the grid.

## 2. Difficulty preset (`game/presets/difficulty_<id>.json`)
```json
{
  "format_version": 1,
  "id": "medium",
  "fall_speed": 3.0, "fall_speed_ramp": 0.0, "fall_speed_per_height": 0.1,
  "soft_drop": true, "hard_drop": true, "ghost": true,
  "friction": 0.6, "bounce": 0.05, "angular_damp": 1.0,
  "preview_count": 2,
  "dark_spell_strength": 1.0,
  "orb_interval_s": 14.0, "orb_height_step_cells": 6.0,
  "lives": 3,
  "platform_variant": "normal",
  "modifiers": { "wind": 0.0, "gravity_tilt": 0.0 }
}
```

## 2b. Materials (`game/core/materials/materials.json`)
One file, loaded by `MaterialDB` (no `.tres`). Keys under `"materials"`: wood, stone, ice, rubber, moss, glue.
```json
{ "format_version": 1, "id": "materials",
  "materials": { "ice": { "friction": 0.08, "bounce": 0.05, "mass_per_cell": 0.9, "color": "b3e5fc" } } }
```
`mass_per_cell` multiplies `MaterialDB.BASE_CELL_MASS` (1.0) per cell; `color` multiplies the placeholder piece colour. Rule: values are absolute, except a material with `"uses_rules": true` (wood) takes friction/bounce from the RuleSet so difficulty presets still matter. Unknown id -> `push_error` + wood.

## 2c. Tuning (`game/config/tuning.json`)
One file with every gameplay tuning value (René edits it). Loaded by `Registry.load_tuning()`: `res://config/tuning.json`, then `<data_dir>/config/tuning.json` (per-key override, so the user file may contain only the keys it changes), applied through `Tuning.apply()`. Layout `{"section": {"key": value}}` maps to the static var `Tuning.<section>_<key>`; defaults live in `core/tuning.gd` (tests do not read files). Keys starting with `_` (`_help`, English) are ignored; unknown keys -> `push_warning`, wrong type -> `push_error` and the default stays. Numbers may be int or float in JSON. Difficulty presets and `materials.json` stay separate files.

| Section | Keys |
|---|---|
| spawn | clearance_cells |
| camera | min_visible_cells, max_visible_cells, margin_cells, headroom_cells, side_cells, smooth |
| piece | lock_delay, max_lock_resets, soft_drop_accel, soft_drop_decel, soft_drop_max (cells/s², cells/s), tuck_step, tuck_max, probe_skin, sweep_step, graze_overlap_max, side_release_min (px), kickback_self, kickback_other, nudge_kickback (cells/s), blocked_rotation_release (bool), ghost_refresh, ghost_alpha_top, ghost_alpha_bottom, ghost_edge_alpha, rotation_kicks (array, cells) |
| input | das_delay, das_interval |
| tower | drop_line_cells, stable_speed, height_interval |
| modifiers | warning_lead, wind_gap_min/max, wind_duration_min/max, wind_max_accel (px/s^2 at strength 1), wind_drift_cells (cells/s), wind_shield_falloff (cells; a blocker within this many cells upwind shields a piece, 0 = off), wind_shield_hz, wind_visual_streaks/warning/speed/alpha/len_min/len_max/fade (background air streaks), tilt_gap_min/max, tilt_duration_min/max, tilt_max_deg, tilt_ease, fall_speed_max (cells/s cap for `fall_speed_ramp` + `fall_speed_per_height`) |
| physics | gravity (px/s^2, pushed into the default 2D space at startup; keep `project.godot` default_gravity equal) |

Not runtime-tunable: physics ticks and solver iterations (project.godot only).

## 2d. Bot profiles (`game/config/bot_profiles.json`)
Per skill (`easy|medium|hard`): think_s, action_s, random_chance/random_top, lookahead, `soft_drop` (bool), `hard_drop_every` (int, 0 never, 3 every third piece of the round; unstable plan -> soft drop instead), cast_chance, sab_chance, safe_margin_cells, wheel_dump_score; plus `common` (cast_interval_s, cast_jitter_s, away_margin_cols, coop_watch_cols, surface_eps, lookahead_top, lookahead_slice, search_per_frame), `weights`, `modifiers`. Loaded by `BotProfiles.load_data()`: res:// then `<data_dir>/config/bot_profiles.json` deep-merged (user keys win; invalid -> push_error, shipped values). `_help` explains every key.

## 3. Mode definition (`game/modes/<id>/mode.json`)
```json
{ "format_version": 1, "id": "race", "name_key": "MODE_RACE",
  "script": "res://modes/race/race_mode.gd",
  "needs": ["finish"], "min_players": 1, "max_players": 6,
  "teams": false, "spells_default": true,
  "defaults": { "hold_time_s": 3.0 } }
```
All fields are required (Registry validates, bad files are skipped with `push_error`). `defaults` are overridden by the optional `by_difficulty[difficulty_id]` object (same keys; applied by `MatchContext.merge_mode_values` for every mode), and finally by `map.mode_values[mode_id]` (map wins); optional key `countdown_s` (default 3). Lines are heights in cells above platform row 0 (`finish`: tower height >= finish; `laser`: a piece top >= laser touches it).
Defaults of the M2 modes: race `{"hold_time_s": 3.0}` (needs finish); survival `{"pieces": 30, "lives": 3, "lives_cooldown_s": 1.0}` (also battle_royale + chaos; seconds after a lost life during which further life losses are ignored; 0 = off) (lives are fixed per mode: the RuleSet/difficulty `lives` is ignored by Survival; a map may still override via mode_values); puzzle `{"drop_penalty": "shift_tower", "laser_tolerance_cells": 0.15, "shift_interval": 0.4, "zap_ends_round": true}` + `"by_difficulty": {"hard": {"drop_penalty": "lower_laser_all"}}` (needs laser; no pieces budget, no lives); sabotage `{"hold_time_s": 3.0, "clean_delay_s": 3.0, "points_per_clean": 1, "costs": {"bad_piece": 1, "stone": 2, "wheel": 2, "clock": 1}}` (needs finish, `spells_default` false). coop `{"hold_time_s": 3.0}` (`teams: true`, needs finish; match cfg `team_size` 2|3; `ctx.teams`/`ctx.team_of(pid)`; one shared Tower per team).

## 4. Spells (`game/spells/spell_list.json`)
```json
{ "format_version": 1, "id": "spell_list",
  "orb": {"lifetime_s": 20.0, "clearance_cells": 5, "radius_px": 18.0,
          "speed_cells_s": 1.5, "bob_cells": 0.5, "bob_period_s": 2.0},
  "spells": [
    {"id": "ice", "type": "dark", "target": "all", "duration": 0,
     "script": "res://spells/ice.gd", "icon": "", "vfx_id": "ice", "sfx_id": "ice",
     "strength_by_difficulty": {"easy": 0.9, "medium": 1.0, "hard": 1.1},
     "effect": {"material": "ice", "count": 3}}
  ]}
```
`type` is `light`, `dark` or `sabotage` (Sabotage-mode items `sab_*`, bought with points, never orbs); `target` is `self`, `all` opponents or one `opponent`.
`duration` is seconds, zero for permanent or next-piece effects. Dark strength is the entry's
difficulty multiplier times `RuleSet.dark_spell_strength`. Empty `icon` means the HUD uses a name
until M9 art exists. The host can turn all spells off or list individual ids in `disabled_spells`.
The host chooses orb positions, random grants and effect parameters. The owner detects contact
and simulates the effect; the host checks the orb id and cast inventory. Recasting a timed effect
refreshes its duration without stacking. 
`chaos/chaos_list.json` (M6): top-level `interval_min_s`, `interval_max_s` (mode_values `chaos_interval_min_s/max_s` override), `warning_s`, and `events[]` of
`{id, script, duration_s, weight, enabled, params, strength_by_difficulty}` (validated by `ChaosCatalog`, loaded into `Registry.chaos`).
Event scripts extend `ChaosEvent`; `weight` is the pick chance, `params` is event config (e.g. gravity scale).
`spell_lines` (int, 0 = off) is the milestone-line count N (see 02 §6). mode.json key `"spell_lines": {"by": "height"|"pieces"|"base_goal", "goal": "finish"|"laser", "types": ["light","dark"]}` enables it per mode (`base_goal` = Chaos: height if base is race, else pieces). Modes without the key get none.
`orb_interval_s` and `orb_height_step_cells` live in each difficulty preset's RuleSet; the
`orb` object here controls lifetime and visual/contact placement. Orbs show the icon of the spell they grant (host picks it at spawn, sent in the spawn RPC) and drift ping-pong across the column at `speed_cells_s` with a sine bob (`bob_cells`, `bob_period_s`); position is a pure function of (spawn point, age): `OrbMotion`.
Each spell's `effect` object holds its tuning (such as duration-independent force, drift,
opacity, material and piece count). Its script interprets those values.

## 5. Campaign level (`game/campaign/level_<nn>.json`)
```json
{ "format_version": 1, "id": "level_03", "order": 3, "name": "Lives", "intro": "CAMPAIGN_L03_INTRO",
  "map": "campaign_stairs_01", "mode": "survival", "difficulty": "easy",
  "goal": { "pieces": 12, "lives": 5 }, "rule_overrides": { "friction": 0.2 },
  "bots": [ { "skill": "easy" } ], "spells": false,
  "stars": { "1": { "finish": true }, "2": { "lives_left": 3 }, "3": { "lives_left": 5, "dropped": 0 } } }
```
`order` sorts the campaign (unique, > 0); level N+1 is unlocked once N has >= 1 star. `goal` is passed as host `mode_values` (survival `pieces`/`lives`, race `hold_time_s`, chaos `base_goal`, ...) plus `finish_line` / `laser_line` (heights in cells; override the map's `lines`; must stay below the spawn). Puzzle: `goal.score` = pieces below the laser needed to count as "finish". `rule_overrides` = flat RuleSet fields (wind, gravity_tilt, friction, ...). `bots` = opponents (player 0 is always the human); `spells` omitted = the mode default. `intro` = tr key in `ui/strings.csv`. One round per level.
**Stars:** each star lists conditions; star k needs the conditions of stars 1..k (cumulative); star 1 failed = 0 stars (level failed). Vocabulary: `finish` (bool: reached the line / won the round / puzzle score reached), `lives_left` >=, `time_s` <=, `pieces_used` <= (placed + dropped), `height` >=, `score` >=, `dropped` <=. Progress: `user://campaign.cfg` `[stars] level_id = 0..3` (best only).
Round stats used by the stars: `GameMode.full_round_result()` = mode `get_round_result()` + `placed`, `dropped`, `time_s`, `height` per player.

## 6. Settings (`user://settings.cfg`, Godot ConfigFile)
Sections: `[player]` name, character ("c1".."c6"), skin ("s1".."s6"), color (hex "rrggbb", one of `Cosmetics.colors()`; set only once the player picks) · `[input]` per action an Array of up to 2 physical keycodes, plus `das`/`arr` (s, override Tuning) · `[input_pad]` per action an Array of up to 2 pad binding strings (`b<JoyButton>` or `a<axis>+/-`, e.g. `["b0","a0-"]`; defaults in `PadBinding.DEFAULTS`) · `[audio]` master/music/sfx (0..1), mute · `[video]` display_mode ("windowed" default | "fullscreen" = borderless | "exclusive"; old bool `fullscreen` true migrates to "fullscreen"), last_fullscreen_mode (Alt+Enter), vsync, max_fps (int, 0 = unlimited; 30/60/120/144/240), ui_scale (0.75-1.5), screen_shake · `[net]` last_ip, port · `[dev]` latency_ms, loss_pct.

**Match presets** (`user://match_presets.cfg`, ConfigFile, host only): one section per preset name (<= 24 chars) with `settings` (= `LobbyState.settings`: mode_id, map_id, difficulty_id, rounds, spells_enabled, disabled_spells, team_size, mode_values, rule_overrides) and `bots` {count, skill}. **Custom difficulty** = non-empty `rule_overrides` (flat RuleSet field names incl. wind / gravity_tilt, validated by `RuleFields.clean`); `difficulty_id` then stays the preset the rules started from. Same key flows through `Match.configure` -> `MatchSetup.resolve_rules`.

## 6b. Crash log files (user folder, plain text, diagnostics only)
`sessions/<pid>.txt` = session header ("Key: value" lines), "Breadcrumbs:" lines, "Recent errors / warnings:" lines; exists only while that game runs. `crash_reports/crash_<YYYY-MM-DDTHH.MM.SS>.log` = that marker text + the previous Godot log, newest 5 kept. Read back only to detect an unclean exit (docs/09 §6).

## 7. Examples
See `data/maps/*.json` and `data/presets/*.json` in this instruction folder — copy them into `game/maps` and `game/presets` in M0.
Optional mode.json key `rules` (object of RuleSet fields, wind/gravity_tilt allowed): forced over the difficulty preset, under host `rule_overrides` (chaos: `{"wind": 1.0, "gravity_tilt": 1.0}`). Chaos mode `defaults`: `{"base_goal": "race|survival", "hold_time_s": 3.0, "pieces": 30, "lives": 3}`, flags `"chaos": true`, `spells_default` true.
- M6-T9: lobby setting / start cfg `mode_values` (Dictionary, default {}): host overrides merged last into `ctx.mode_values` (e.g. `{"base_goal": "survival"}` for chaos). Sabotage `last_received` = {from, item, seq}.
