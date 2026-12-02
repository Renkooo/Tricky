class_name MatchScene
extends Node2D
## Plays the rounds of Match (docs/03 §6): one Tower per player side by side, one shared camera
## framing the union of their ranges, the mode node, and the local player's input.
## The UI agent puts the real HUD into %HudLayer (it can read `mode`, `towers`, Match);
## DebugLabel is a placeholder.

const _TOWER: PackedScene = preload("res://core/tower/tower.tscn")
const TOWER_GAP_CELLS := 6  ## empty cells between neighbouring maps

var mode: GameMode
var towers: Dictionary[int, Tower] = {}

var _input: PlayerInput
var _cam: TowerCamera
var _stride_px: float = 0.0
var _platform_px: float = 0.0
var _over: bool = false

@onready var _label: Label = %DebugLabel


func _ready() -> void:
	_cam = TowerCamera.new()
	add_child(_cam)
	_input = PlayerInput.new()
	_input.enabled = false
	_input.command.connect(_on_command)
	add_child(_input)
	Match.phase_changed.connect(_on_phase)
	if Match.phase == Match.Phase.COUNTDOWN:
		_build_round()


func _process(delta: float) -> void:
	if mode == null:
		return
	if Match.phase == Match.Phase.PLAYING:
		mode.on_tick(delta)
	_frame_camera()
	_label.text = _debug_text()


func _on_phase(phase: int) -> void:
	if phase == Match.Phase.COUNTDOWN:
		_build_round()
	elif phase == Match.Phase.PLAYING:
		_set_towers_active(true)
		_input.enabled = true
		mode.on_round_start()


func _build_round() -> void:
	_clear()
	var ctx: MatchContext = Match.ctx
	var grid: Dictionary = ctx.map.get("grid", {})
	var width: float = float(grid.get("w", Tower.DEFAULT_GRID.x)) * Grid.CELL
	_stride_px = width + TOWER_GAP_CELLS * Grid.CELL
	_platform_px = _platform_width_px(ctx.map)
	for i in ctx.player_ids.size():
		var id: int = ctx.player_ids[i]
		var tower: Tower = _TOWER.instantiate()
		tower.position = Vector2(i * _stride_px, 0.0)
		add_child(tower)
		tower.setup(id, ctx.map, ctx.rules, ctx.seed_value)
		tower.process_mode = Node.PROCESS_MODE_DISABLED  # frozen during the countdown
		tower.piece_settled.connect(func(pid: int) -> void: _forward(id, pid, true))
		tower.piece_dropped.connect(func(pid: int) -> void: _forward(id, pid, false))
		towers[id] = tower
	ctx.towers = towers
	var script: GDScript = load(Registry.modes[ctx.mode_id]["script"])
	mode = script.new()
	add_child(mode)
	mode.setup(ctx)
	mode.round_finished.connect(_on_round_finished)
	mode.player_eliminated.connect(func(id: int) -> void: towers[id].process_mode = Node.PROCESS_MODE_DISABLED)
	_over = false
	_cam.position = Vector2.ZERO
	_frame_camera()


func _forward(player_id: int, piece_id: int, settled: bool) -> void:
	if Match.phase != Match.Phase.PLAYING or _over:
		return
	if settled:
		mode.on_piece_settled(player_id, piece_id)
	else:
		mode.on_piece_dropped(player_id, piece_id)


func _on_command(cmd: int, arg: int) -> void:
	if Match.phase == Match.Phase.PLAYING and towers.has(Match.local_player_id):
		towers[Match.local_player_id].handle_command(cmd, arg)


func _on_round_finished(ranking: Array[int]) -> void:
	_over = true
	_input.enabled = false
	_set_towers_active(false)
	Match.report_round_finished(ranking, mode.get_round_result())


func _set_towers_active(on: bool) -> void:
	var pm: Node.ProcessMode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	for id in towers:
		towers[id].process_mode = pm


func _clear() -> void:
	for id in towers:
		towers[id].queue_free()
	towers = {}
	if mode != null:
		mode.queue_free()
		mode = null


## Union of all towers' ranges: lowest base .. highest spawn, centred between the towers.
func _frame_camera() -> void:
	var bottom: float = -INF
	var top: float = INF
	for id in towers:
		var t: Tower = towers[id]
		bottom = maxf(bottom, t.position.y + t.get_base_y())
		top = minf(top, t.position.y + t.get_spawn_top_y() - Tuning.camera_headroom_cells * Grid.CELL)
	if towers.is_empty():
		return
	var grid_w: float = _stride_px - TOWER_GAP_CELLS * Grid.CELL
	var span: float = (towers.size() - 1) * _stride_px + _platform_px
	var center_x: float = ((towers.size() - 1) * _stride_px + grid_w) * 0.5
	_cam.frame_range(bottom, top, center_x, span + 2.0 * Tuning.camera_side_cells * Grid.CELL)


func _platform_width_px(map: Dictionary) -> float:
	var lo: int = 1000000
	var hi: int = -1000000
	for c: Dictionary in map.get("platform", []):
		lo = mini(lo, int(c["x"]))
		hi = maxi(hi, int(c["x"]))
	return float(maxi(hi - lo + 1, 0)) * Grid.CELL


func _debug_text() -> String:
	var lines: PackedStringArray = ["%s / %s   round %d/%d   phase %s" % [Match.mode_id, Match.map_id,
			Match.round_index, Match.rounds, Match.Phase.keys()[Match.phase]]]
	if Match.phase == Match.Phase.COUNTDOWN:
		lines.append("Start in %d" % ceili(Match.countdown_left))
	var hud: Dictionary = mode.get_hud_state(Match.local_player_id)
	for k: String in hud:
		lines.append("%s: %s" % [k, hud[k]])
	if _over:
		lines.append("Round over")
	return "\n".join(lines)
