# 03 — Architecture

Goal: small modules with clear ownership. A new mode/spell/chaos event/map = add files, register in data, done.

## 1. Folder layout (`game/`)
```
game/
  project.godot
  autoload/
    Settings.gd        # user settings + keybinds (user://settings.cfg)
    Events.gd          # global signal bus (only cross-module events)
    Registry.gd        # loads modes, spells, chaos events, materials, maps, presets from data
    Net.gd             # network facade (host/join/leave, peers, RPC helpers)
    Match.gd           # current match state (rules, players, rounds, scores) — host-authoritative
    Paths.gd           # OS-specific paths (user data/maps folder on Windows vs macOS) — the only OS-aware code
  core/
    grid.gd            # Grid.CELL, cell<->pixel helpers (static)
    piece_defs.gd      # tetromino cell layouts + rotations (pure data)
    piece_queue.gd     # seeded 7-bag + injected pieces (pure, RefCounted)
    rule_set.gd        # typed RuleSet resource (all tunables)
    piece/             # ControlledPiece (kinematic) + SettledPiece (RigidBody2D) scenes
    tower/             # Tower scene: platform, pieces, height tracking, drop detection
    platform/          # Platform builder from map cells (solid/crumble/pivot)
    input/             # PlayerInput: maps actions -> commands; local/remote/AI sources
    materials/         # materials.json + MaterialDB (builds PhysicsMaterial in code)
    modifiers/         # wind, gravity tilt (used by Hard + Chaos)
  modes/
    game_mode.gd       # base class (see §3)
    race/  survival/  puzzle/  coop/  sabotage/  battle_royale/  chaos/  campaign/  training/
  spells/
    spell.gd           # base class
    spell_system.gd    # inventory, orbs, casting, targeting
    spell_list.json
    light/ dark/ targeted/   # one file per spell
  chaos/
    chaos_event.gd  chaos_scheduler.gd  chaos_list.json  events/
  net/
    lobby.gd  tower_sync.gd  snapshot.gd  match_sync.gd
  ai/
    bot_brain.gd  placement_search.gd  bot_profiles.json
  ui/
    main_menu/  lobby/  hud/  settings/  results/  campaign_select/  common/
  editor/              # map editor scenes + scripts
  maps/                # *.json
  presets/             # difficulty_*.json, match presets
  campaign/            # level_*.json
  assets/              # art/, audio/, fonts/, shaders/, CREDITS.md
  tests/               # GUT tests mirroring the folders above
```

## 2. Key objects and ownership
| Object | Owns | Does NOT do |
|---|---|---|
| `PieceQueue` | which piece comes next (seed, bag, injections) | spawning nodes |
| `ControlledPiece` | movement/rotation of the falling piece, contact detection, ghost | physics after landing |
| `SettledPiece` | physics body, material, id | input |
| `Tower` | one player's platform + pieces; emits `piece_settled`, `piece_dropped`, `height_changed` | rules/scoring |
| `GameMode` | rules: win/lose, scoring, mode HUD data | physics, networking details |
| `SpellSystem` | spell inventory, orbs, casting & targeting | rule decisions |
| `ChaosScheduler` | picking/announcing/applying chaos events | — |
| `Match` (autoload) | players, rounds, scores, RuleSet, phase | per-tower physics |
| `Net` + `net/*` | connections, lobby, snapshots, RPCs | game rules |
| `PlayerInput` | turning keys/AI/remote commands into `InputCommand`s | game logic |

## 3. Core interfaces (keep these stable)

```gdscript
# core/input — every input source produces the same commands
enum Cmd { MOVE_L_HALF, MOVE_R_HALF, MOVE_L_FULL, MOVE_R_FULL, ROTATE_CW, ROTATE_CCW,
           SOFT_DROP_ON, SOFT_DROP_OFF, HARD_DROP, CAST_LIGHT, CAST_DARK, SELECT_TARGET }
signal command(cmd: int, arg: int)   # arg used by SELECT_TARGET (1..6)

# core/tower/tower.gd
signal piece_settled(piece_id: int)
signal piece_dropped(piece_id: int)
signal height_changed(height_cells: float)
func setup(player_id: int, map: Dictionary, rules: RuleSet, piece_seed: int = -1) -> void  # map = Registry dict until MapData exists
func handle_command(cmd: int, arg: int = 0) -> void   # PlayerInput/RemoteInput/BotInput commands
func next_pieces(n: int) -> Array[int]
func inject_next(kind: int) -> void     # dev panel / sabotage
func settled_count() -> int
var material_id: String                 # applies to pieces landing afterwards
func apply_force_all(force: Vector2, duration: float, per_mass := false) -> void   # continuous central force on all settled pieces (per_mass: force = acceleration)
func wake_all() -> void                 # wake sleeping settled pieces
func get_play_rect() -> Rect2           # local px rect covering the grid + margin (modifier areas)
var wind: WindModifier                  # null unless RuleSet.wind + map modifiers.wind > 0 (clamped 0..1)
var tilt: GravityTiltModifier           # null unless gravity_tilt > 0; per-tower Area2D gravity override
func get_top_height_cells() -> float
func get_spawn_top_y() -> float         # local px y of the latest spawned piece's top (camera range top)
func get_base_y() -> float              # local px y of the platform's bottom (camera range bottom)

# core/modifiers/ (children of a Tower, created in Tower.setup; seeded -> deterministic per piece_seed)
# WindModifier:        gust_warning(direction, in_seconds) / gust_started(direction, duration) / gust_ended
# GravityTiltModifier: tilt_warning(deg, in_seconds) / tilt_started(deg, duration) / tilt_ended  (+ = pulls right)
# Both: start_now(dir, duration) to force an event (chaos/debug). Fall speed ramp: RuleSet.fall_speed_at(settled)
#       = min(fall_speed + fall_speed_ramp * landed pieces, Tuning.modifiers_fall_speed_max) cells/s.

# core/tower/tower_camera.gd  (Camera2D)
static func fit(bottom_y: float, top_y: float, viewport: Vector2, min_width := 0.0) -> Dictionary  # {zoom, center_y}
func frame_range(bottom_y: float, top_y: float, center_x: float, min_width := 0.0) -> void  # M3: call per frame with the UNION of towers
func track(tower: Tower, center_x: float, platform_width_px := 0.0) -> void  # single tower: derives the range itself

# core/tuning.gd  (class_name Tuning, static vars `<section>_<key>`; defaults in code, overridden from config/tuning.json)
static func apply(d: Dictionary) -> void        # Registry calls it at startup (res:// then user data folder)
# core/piece/piece_motion.gd  PieceMotion (pure): allowed() / move_offset() for ControlledPiece

# modes/game_mode.gd  (extends Node)
func setup(match_ctx: MatchContext) -> void      # rules, players, towers
func on_round_start() -> void
func on_piece_settled(player_id: int, piece_id: int) -> void
func on_piece_dropped(player_id: int, piece_id: int) -> void
func on_tick(delta: float) -> void
func get_hud_state(player_id: int) -> Dictionary # what HUD shows for this mode
signal player_eliminated(player_id: int)
signal round_finished(ranking: Array[int])        # player ids, best first

# spells/spell.gd  (extends RefCounted)
var id: String; var kind: int   # LIGHT, DARK, TARGETED
func apply(ctx: SpellContext, caster_id: int, target_ids: Array[int]) -> void
func duration() -> float

# chaos/chaos_event.gd  (extends RefCounted)
var id: String
func apply(ctx: ChaosContext) -> void
func revert(ctx: ChaosContext) -> void
```

## 4. Communication rules
- **Down the tree:** direct method calls (Match → GameMode → Tower).
- **Up the tree:** signals.
- **Across modules:** `Events` bus only for truly global things (`match_started`, `round_finished`, `player_joined`, `chaos_announced`, `spell_cast`). Don't put everything on the bus.
- **Networking is a layer, not sprinkled everywhere.** Gameplay code calls `Match`/`SpellSystem` methods; `net/match_sync.gd` decides whether that is local or goes via RPC to the host. Gameplay scripts must not contain `@rpc` functions except in `net/`.

## 5. Data-driven registration
`Registry` scans at startup:
- `modes/*/mode.json` → available modes (id, display name key, script path, default rules, supported platform variants)
- `spells/spell_list.json`, `chaos/chaos_list.json`, `core/materials/materials.json`
- `maps/*.json`, `presets/*.json`, `campaign/*.json`
Adding content = adding a file + an entry. No `match` statements over mode/spell ids anywhere in gameplay code.

## 6. Scenes (top level)
`Main.tscn` (scene switcher) → `MainMenu`, `Lobby`, `MatchScene` (holds N `TowerView`s + HUD + mode node), `Results`, `Settings`, `CampaignSelect`, `MapEditor`.

## 7. Localization
All UI strings via Godot translation keys (`ui/strings.csv`), languages **sk** (default) and **en**.
