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
    Audio.gd           # play_sfx(id) / play_music(id) crossfade; files in assets/audio (synth.gd generates them)
    Paths.gd           # OS-specific paths (user data/maps folder on Windows vs macOS) — the only OS-aware code
    CrashLog.gd        # session header, breadcrumbs, unclean-exit marker -> crash_reports/ (+ crash_report_store.gd, error_ring.gd)
  core/
    grid.gd            # Grid.CELL, cell<->pixel helpers (static)
    piece_defs.gd      # tetromino cell layouts + rotations (pure data)
    piece_queue.gd     # seeded 7-bag + injected pieces (pure, RefCounted)
    rule_set.gd        # typed RuleSet resource (all tunables)
    piece/             # ControlledPiece (kinematic) + SettledPiece (RigidBody2D) scenes
    tower/             # Tower scene: platform, pieces, height tracking, drop detection
                       # TowerSpellState holds mirror/fall/wind flags and queued materials/variants
    platform/          # Platform builder from map cells (solid/crumble/pivot)
    input/             # PlayerInput: maps actions -> commands; local/remote/AI sources
    materials/         # materials.json + MaterialDB (builds PhysicsMaterial in code)
    modifiers/         # wind, gravity tilt (used by Hard + Chaos)
  modes/
    game_mode.gd       # base class (see §3)
    race/  survival/  puzzle/  coop/  sabotage/  battle_royale/  chaos/  campaign/  training/
  spells/
    spell.gd           # base class
    spell_context.gd   # effect dependencies and host-chosen parameters
    spell_runtime.gd   # timed effects on the tower owner's machine
    spell_orb.gd       # visual pickup + cell contact
    spell_catalog.gd   # validated data and seeded selection
    spell_system.gd    # host inventory, orbs, casting (harmful casts hit all opponents)
    orb_scheduler.gd   # host orb timing
    spell_rules.gd     # static helpers: victims (all opponents except teammates) / strength
    sabotage_caster.gd # host sabotage casts
    spell_list.json
    <spell_id>.gd       # one file per spell
  chaos/
    chaos_event.gd  chaos_scheduler.gd  chaos_list.json  events/
  net/
    lobby.gd  tower_sync.gd  snapshot.gd  match_sync.gd  match_sync_srv.gd  match_sync_cl.gd
  ai/
    bot_brain.gd  placement_search.gd  (profiles: config/bot_profiles.json)
  ui/
    main_menu/  lobby/  hud/  settings/  results/  campaign_select/  common/
  editor/              # map editor: map_doc.gd (EditorMap), command_stack.gd, map_library.gd, presets.gd/.json + UI: map_editor.tscn/.gd (MapEditor screen), editor_controller.gd (tool->edit, drag groups, guard, play-test cfg), editor_canvas.gd, left_panel.gd, right_panel.gd, editor_session.gd (parks the doc during play-test; Main menu button/F12 opens it)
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
| `SpellSystem` | spell inventory, orbs, casting (no target selection) | rule decisions |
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
signal piece_removed(piece_id: int)    # remove_piece() done; NOT piece_dropped
signal height_changed(height_cells: float)
func setup(player_id: int, map: Dictionary, rules: RuleSet, piece_seed: int = -1, slots: int = 1) -> void  # map = Registry dict until MapData exists; slots > 1 = co-op (below)
func handle_command(cmd: int, arg: int = 0, slot: int = 0) -> void   # PlayerInput/RemoteInput/BotInput commands
func handle_external_command(cmd: int, slot: int = 0) -> void        # modifiers / control swap (no Mirror mapping)
func next_pieces(n: int, slot: int = 0) -> Array[int]
func inject_next(kind: int, slot: int = -1) -> void     # dev panel / sabotage; -1 = every slot's queue
func current_piece(slot: int = 0) -> ControlledPiece
# Tower internals (no public API): TowerSlot (per-slot falling piece), TowerDrops (drop-line checks, removal, spawn top, slot enable, meteor), TowerSpawn, TowerForces, TowerModifiers, TowerChaos, TowerPlatform.
# Co-op slots (core/tower/tower_slot.gd = TowerSlot, one per slot: falling piece, queue seeded piece_seed+slot, soft-drop flag):
func slot_count() -> int
func slot_of(piece_id: int) -> int         # slot a piece id belongs to (ids unique across slots), -1 unknown
func set_slot_enabled(slot: int, on: bool) # false = player left: frees its falling piece, no more spawns for it
# Modes with mode.json "teams": true: MatchContext.teams (Array of Array[int]) + team_of(pid); MatchScene gives each team ONE Tower (slots = team size), ctx.towers[member] = team tower, MatchScene.slot_of_player[pid] = slot; BotInput.slot drives its slot.
# Slot i spawns at map spawn i; if the map has fewer spawns than slots, all slots are spread evenly over the grid width.
# Falling pieces of other slots are obstacles (FallingProxy bodies on layers 2+, mask-only for ControlledPiece.probe_mask); ghost
# beams see them too. A piece resting on a falling teammate piece locks after the normal lock delay (whichever lands first
# settles), then falls on as a rigid body. get_spawn_top_y() = highest spawn top over all slots.
func settled_count() -> int
func get_settled_pieces() -> Array[SettledPiece]   # live pieces; SettledPiece.top_cells() = top in cells above row 0 (same unit as get_top_height_cells)
var spawning_enabled: bool                 # false = no new piece spawns (set by a mode when a player's round is over)
var shift_cells: int                       # cells the tower was moved up by shift_up()
func shift_up(cells: int) -> void          # moves the whole Tower node up (platform, pieces, spawn); Puzzle drop penalty. Piece heights vs a shared line = top_cells() + shift_cells
signal platform_crumbled(x: int, y: int)   # a crumble cell left the collision (map cell)
func crumble_next() -> bool             # crumbles the next crumble cell (outermost first, alternating left/right; shakes Tuning.platform_crumble_warning s, then vanishes; pieces on it fall); false if none left
func crumble_cells_left() -> int        # crumble cells that have not started crumbling
func crumbling_cells() -> Array[Vector2i]  # map cells in their 1 s warning
func slot_target(slot) -> Vector2i / set_slot_target(slot, cols: Vector2i)  # co-op: columns a slot plans to use ((-1,-1) = none); falls back to meta bot_target_<slot>
func platform_angle() -> float          # see-saw angle in rad (0 without a `pivot` cell). Pivot map: solid cells = one kinematic AnimatableBody2D "Seesaw" turning about the pivot cell centre; its angle eases towards the load moment (piece mass x plank-frame offset) x `seesaw_deg_per_load`, clamped to `seesaw_max_deg` (tuning.json "platform"); at rest same coordinates as a static platform
func set_gravity_scale(f: float) -> void   # chaos: settled pieces' gravity_scale + falling piece's fall speed (1.0 reverts)
func set_material_all(id: String) -> void; func restore_materials() -> void   # chaos: all settled (and newly landing) pieces take material id until restore
func set_piece_scale(f: float) -> void  # chaos growth: scales settled pieces' collision + look about their centroid (1.0 reverts)
func spawn_meteor(x_cells: float) -> Meteor   # heavy round RigidBody2D (not a SettledPiece), frees itself below the drop line
# PieceDefs.Kind.WHEEL (round, 2x2 box, CircleShape2D when settled; never in the 7-bag, KIND_COUNT stays 7): only via inject_next(WHEEL); stone material; rotation no-op. Falling wheel is probed as its 2x2 square.
func remove_piece(id: int) -> void      # removes a settled piece, wakes the rest, emits piece_removed
var wind_visual: WindVisual             # null unless wind exists; background air streaks driven by wind signals (z_index -1)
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
# Ghost: GhostBeam (core/piece) draws a translucent column per silhouette column down to the landing spot (RuleSet.ghost).
# Both: start_now(dir, duration) to force an event (chaos/debug). Fall speed ramp: RuleSet.fall_speed_at(settled)
#       = min(fall_speed + fall_speed_ramp * landed pieces + fall_speed_per_height * tower height (cells), Tuning.modifiers_fall_speed_max) cells/s.

# core/tower/tower_camera.gd  (Camera2D)
static func fit(bottom_y: float, top_y: float, viewport: Vector2, min_width := 0.0) -> Dictionary  # {zoom, center_y}
func frame_range(bottom_y: float, top_y: float, center_x: float, min_width := 0.0) -> void  # M3: call per frame with the UNION of towers
func track(tower: Tower, center_x: float, platform_width_px := 0.0) -> void  # single tower: derives the range itself

# core/map_validator.gd  (class_name MapValidator, pure)  static validate(map, modes = Registry.modes) -> Array[{level: "error"|"warning", msg}]
#   errors(items), has_errors(items). Registry skips maps with errors (push_warning), prints warnings. Same rules in the editor (docs/05 §1).
# editor/ (pure, no nodes): EditorMap (from_dict/to_dict/to_json, paint/erase/set_line/toggle_line/toggle_spawn/set_name/set_id/set_grid/
#   mirror/shift/clear, dirty), EditorCommandStack(doc) (edit(label, callable), begin_group/end_group, undo/redo), MapLibrary (list/load_map/save/
#   duplicate/delete + Registry.reload()), EditorPresets (names()/make(i)).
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
func get_round_result() -> Dictionary            # {player_id: {stat: value}} for the results screen (Race: time/reached/height/placed; Survival: used/lives/won/eliminated/time; Puzzle: score/laser_hit/height). HUD keys: Survival lives + pieces_left; Sabotage (extends Race): HUD points/selected_item/item_cost/last_received{from,item}/notice, result adds points_earned/points_spent; `SpellSystem.sabotage` (mode_id == "sabotage") disables orbs and routes cast kinds "sab_next" (J) / "sab_send" (K) to `SabotageMode.cycle_item/ready_item/spend`; Puzzle score + laser_row (shared laser in the player's tower coordinates, i.e. minus its shift) + done. `GameMode.stop_spawning(id)`; `TowerLines.mode` (set by MatchScene) moves the laser line from `laser_row`

# modes/match_context.gd  MatchContext (RefCounted), one per round, built by Match
var mode_id; rules: RuleSet; map: Dictionary; player_ids: Array[int]; towers: Dictionary   # id -> Tower | RemoteTowerProxy (host)
var mode_values: Dictionary   # mode.json defaults merged with map.mode_values[mode_id] (map wins)
var seed_value: int           # piece-queue seed of this round
func line(key) -> float       # map lines.finish / lines.laser as height in cells, INF if missing
func get_float(key) / get_int(key)

# modes/components/ (pure RefCounted, unit tested): LivesComponent, FinishLineWatcher, LaserWatcher,
# PieceCounter, RoundScorer (ranking -> points, default 3/2/1/0), TowerReader (settled piece tops)

# autoload Match (autoload/Match.gd)  phases LOBBY -> COUNTDOWN -> PLAYING -> ROUND_END -> COUNTDOWN ... -> MATCH_END
signal phase_changed(phase: int)
func configure(cfg: Dictionary) -> bool   # {mode_id, map_id ("random" ok), difficulty_id, rounds, player_ids, seed, rule_overrides, points, local_player_id}
func start_match(); func start_next_round()
func tick(delta)                          # countdown (called by _process; tests call it)
func report_round_finished(ranking, stats)  # MatchScene -> Match; adds points, goes to ROUND_END (or MATCH_END after the last round)
func get_standings() -> Array[Dictionary]   # [{player_id, score, rank}]
static func resolve_rules(preset, overrides) -> RuleSet   # preset + custom overrides (map modifiers are added by Tower)
var ctx: MatchContext; scores; round_results [{ranking, points, stats}]; rules; countdown_left
# Registry: modes (validated mode.json), maps_for_mode(mode_id) -> Array[String]

# spells/spell.gd (RefCounted): one instance per application
func can_cast(target: Object) -> bool
func prepare(target: Object, rng: RandomNumberGenerator) -> Dictionary  # host-chosen params
func host_prepare(target: Object, params: Dictionary) -> void          # remote proxy updates
func apply(ctx: SpellContext) -> void            # tower owner's machine only
func revert(ctx: SpellContext) -> void           # timed effects
# SpellSystem: host owns orb schedule/inventory/cast validation; MatchSync carries reliable events.
# SpellRuntime: tower owner applies effects; same timed effect reverts and refreshes its duration.

# chaos/chaos_event.gd  (extends RefCounted)
var id: String
func apply(ctx: ChaosContext) -> void
func revert(ctx: ChaosContext) -> void
func make_params(rng, player_ids) -> Dictionary   # host-side randomness, sent to all peers
func can_run(player_ids) -> bool
# ChaosContext: tower, runtime (SpellRuntime), player_id, params, config, strength, duration, primary, state
# ChaosScheduler (Node): setup(scene, ctx); tick(dt); get_hud_state() -> {next_event, countdown, active}; signal warning
# Host/offline picks; MatchSync: send_chaos_warning(id, in_s, params) / send_chaos_start(id, params) / send_chaos_end(id);
# every peer receives chaos_warning / chaos_started / chaos_ended and applies to ITS towers. Control swap calls
# Net.match_sync.set_control_swap(a, b) / clear_control_swap() on the host.
```

### Cosmetics API (M8-T1, visual only)
- `Cosmetics` (static, `game/assets/cosmetics.gd`): `characters()` / `skins()` -> [{id,name}] (c1..c6, s1..s6), `colors()` (8), `make_character(id, color) -> CharacterView`, `skin_material(id, color, material_id)`, `preview_skin(id, color)`, `of_player(Match.players, pid) -> {character, skin, color}` (keys from the lobby, else index defaults). Unknown ids fall back to c1 / s1.
- Pieces: `PieceSkin.apply(node, material_id)` reads meta `cosmetics` {skin, color} on the node's parent (set by `MatchCosmetics.set_skin` in TowerBuilder). `MatchCosmetics.add_character` stands the character beside the platform; `celebrate(frames, ranking)` plays win/lose. Casters play `cast` (and victims `react`) via `MatchSync.spell_applied` with `params.caster` (set by `SpellSystem`, which also emits `spell_cast(caster_id, spell_id)` on every peer); other players' dropped pieces make them `react` on host / offline only.

### Campaign API (M10-T1, `game/campaign/`)
- `CampaignProgress.new(path = "user://campaign.cfg")`: `load()`, `save()`, `stars(id)`, `total_stars()`, `record(id, stars) -> improved`, `is_unlocked(id)`, `levels() -> [{id, name, order, stars, unlocked, level}]` ordered.
- `CampaignRunner.begin(id) -> cfg` (sets `CampaignRunner.current_level_id`; give cfg to `main.start_match`), `is_campaign_round()`, `finish_round(progress) -> {level_id, stars, best, improved, details, next_level_id, next_unlocked, result}` (call at MATCH_END; records + saves), `next_level_id(id)`, `clear()`.
- `CampaignStars.evaluate(level, result) -> 0..3`, `details(level, result)`; pure. Dev tool: `res://campaign/dev/level_eval.tscn -- level=all skill=hard runs=4`.

### Net / Lobby API (M3-N1)
```gdscript
# autoload/Net.gd
signal connected; signal connection_failed(reason: String); signal peer_joined(id: int)
signal peer_left(id: int); signal server_lost(reason: String)
const PORT := 7777; const MAX_PLAYERS := 6; const HOST_ID := 1
var game_version: String; var player_name: String; var join_lock: String   # non-empty = reject new peers
var lobby: NetLobby                                                        # /root/Net/Lobby
var latency_ms: int; var loss_pct: float
func host(port: int = PORT) -> Error;  func join(ip: String, port: int = PORT) -> Error  # join is async
func leave() -> void; func is_host() -> bool; func is_online() -> bool; func my_id() -> int
func peers() -> Array[int]; func peer_name(id: int) -> String; func set_player_name(n: String) -> void
func set_sim(latency_ms: int, loss_pct: float) -> void
func send_unreliable(node: Node, method: StringName, to_peer: int, args: Array = []) -> void
var match_sync: MatchSync; var tower_sync: TowerSync   # /root/Net/Sync, /root/Net/TowerSync
func stats() -> Dictionary    # {tx_bps, rx_bps, tx_total, rx_total}: unreliable payload bytes (snapshots, HUD) for an F1 panel
func note_rx(bytes: int) -> void

# net/lobby.gd (class NetLobby) — state in LobbyState (pure): slots [{peer_id, name, ready, is_bot, character, skin, color(hex)}], settings
signal lobby_changed; signal match_starting(cfg: Dictionary)   # cfg: Match.configure keys + players, seed, online
var state: LobbyState
func set_ready(v: bool); func set_my_name(n: String); func my_slot() -> int
func set_settings(d: Dictionary) -> bool   # host only: mode_id, map_id, difficulty_id, rounds, spells_enabled, disabled_spells
func can_start() -> bool; func start() -> bool   # host only
```

### Networked match API (M3-N3)
```gdscript
# autoload/Match.gd additions
var online: bool; var players: Array[Dictionary]      # cfg keys `online`, `players` [{player_id, peer_id, name, is_bot}]
func is_authority() -> bool   # offline or host: runs rules / phases      func is_client() -> bool
func peer_of(player_id) -> int; func player_of_peer(peer_id) -> int
func reset(clear_lock := true)   # also Net.join_lock = "" on the host; Net.server_lost calls it
# start_next_round() is a no-op (logged) on a client; net_round_start / net_playing / net_round_result are the host's messages

# net/match_sync.gd (MatchSync) - the ONLY gameplay RPC hub. Offline / host: runs locally; client: RPC to host.
signal settled_reported(pid, piece_id, top_cells); dropped_reported(pid, piece_id); height_reported(pid, h)  # host + offline
signal hud_received(states); eliminated(pid); shift_up_received(pid, cells); remove_piece_received(pid, piece_id)
signal stop_spawning_received(pid); player_left(pid)
func report_settled(pid, piece_id, top_cells); report_dropped(pid, piece_id); report_height(pid, h)   # client -> host, reliable
func send_round_start(i); send_playing(); send_round_result(ranking, points, stats); send_eliminated(pid)
func send_shift_up(pid, cells); send_remove_piece(pid, piece_id); send_stop_spawning(pid); send_hud(states)  # host -> clients

# net/tower_sync.gd (TowerSync): start(tower, pid, members = []) / stop(); var views: Dictionary[int, RemoteTowerView]; build_snapshot(full)
# net/remote_tower_view.gd (RemoteTowerView, Node2D): setup(pid, map); push_snapshot(snap); get_base_y(); get_spawn_top_y();
#   latest_pieces(); remove_piece(id); finish_row / laser_row (cells, drawn as lines); origin_x
# net/snapshot_buffer.gd (SnapshotBuffer, pure): push(snap, now) / sample(now) (100 ms interpolation) / latest() / remove_piece(id)
# net/remote_tower_proxy.gd (RemoteTowerProxy, HOST ONLY) - what modes see instead of a Tower for a remote player:
#   get_top_height_cells(); get_settled_pieces() -> Array[RemotePieceInfo{id, top_cells()}]; shift_up(n); remove_piece(id);
#   spawning_enabled (setter forwards); shift_cells; signals piece_settled / piece_dropped / height_changed; crumble_next() -> bool; crumble_cells_left() -> int (M6)
# net/match_sync.gd M6: chaos_warning/started/ended (host: send_chaos_*), set_control_swap(a, b) / clear_control_swap(), route_command(src, cmd, arg) -> bool; see docs/04 §9
# net/hud_mirror_mode.gd (HudMirrorMode): client-side stand-in for the mode node; get_hud_state(pid) = host's last states
```
Modes may only use on `ctx.towers[id]`: `get_top_height_cells, get_settled_pieces (items with id + top_cells()), shift_up, remove_piece, spawning_enabled, shift_cells`. `GameMode.on_player_left(pid)` is called on the host when a client disconnects.
MatchScene online: `towers` = only the local real Tower, `views` = RemoteTowerView per remote player, one shared TowerCamera over all (`_frames`); `MatchNet` (modes/match_scene) wires MatchSync signals to towers / mode and relays HUD states.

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

`modes/match_scene/match_scene.tscn` (MatchScene) is driven by `Match`: on COUNTDOWN it builds one Tower per player (side by side, towers frozen), the mode node (from mode.json `script`) and a TowerCamera framing the union range; on PLAYING it unfreezes towers, enables the local `PlayerInput` and calls `mode.on_round_start()`; it forwards tower signals and `on_tick` to the mode and reports `round_finished` to `Match.report_round_finished`. `%HudLayer` (CanvasLayer) holds the HUD (`ui/hud/hud.gd`, mounted by MatchScene; it renders `get_hud_state` generically via `HudFormat`, next pieces, wind/tilt warnings, Esc pause); each Tower gets a `TowerLines` child (finish / laser / drop-zone lines). MatchScene emits `round_built` after every round build. `main.gd` switches screens on `Match.phase_changed`: MainMenu -> SoloSetup (`ui/solo_setup/`) -> `Main.start_match(cfg)` -> MatchScene (once per match; it rebuilds itself per round) -> ROUND_END and MATCH_END `Results` overlay (CanvasLayer, `Main.results`; #16: the frozen MatchScene stays visible, one compact `ResultsCard` per player on its column via `ColumnViews.rect_of(id)`, slim bottom action bar; campaign rounds keep the big `CampaignResultCard`); LOBBY returns to the menu (online: to the lobby).

Online screens (M3-N2, `ui/online/online_menu.gd`, `ui/lobby/lobby_screen.gd`, built in code): MainMenu "Play online" -> `OnlineMenu` (name, port, Host / Join IP, "Connecting..." + Cancel) -> `LobbyScreen` (6 slot rows via pure `LobbyFormat`, Ready, `MatchOptions` host panel (read-only for clients, live via `Net.lobby.lobby_changed`), Start, Leave, local IP hint). `Net.lobby.match_starting(cfg)` -> `Main.start_match(cfg)`; `Net.server_lost` -> menu + dialog. Online MATCH_END: "Back to lobby" / "Leave"; ROUND_END: "Next round" host only, clients see "Waiting for host...". Dev entry: `modes/match_scene/dev_match.tscn` (`-- mode=race|survival|puzzle difficulty=medium`).

## 7. Localization
All UI strings via Godot translation keys (`ui/strings.csv`), languages **sk** (default) and **en**.
