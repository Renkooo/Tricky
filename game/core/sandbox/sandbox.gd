extends Node2D
## Dev sandbox: one tower on race_meadow_narrow. F1 = debug panel (material, difficulty...).

const MAP_ID := "race_meadow_narrow"
const PRESET_ID := "medium"

var _tower: Tower
var _label: Label
var _preset_id: String = PRESET_ID
var _material_id: String = "wood"
var _cam: TowerCamera


func _ready() -> void:
	_cam = TowerCamera.new()
	add_child(_cam)
	var input := PlayerInput.new()
	add_child(input)
	input.command.connect(func(cmd: int, arg: int = 0) -> void: _tower.handle_command(cmd, arg))
	var layer := CanvasLayer.new()
	_label = Label.new()
	layer.add_child(_label)
	add_child(layer)
	var panel := DebugPanel.new()
	panel.material_selected.connect(func(id: String) -> void:
		_material_id = id
		_tower.material_id = id)
	panel.difficulty_selected.connect(func(id: String) -> void:
		_preset_id = id
		_restart())
	panel.piece_requested.connect(func(k: int) -> void:
		_tower.inject_next(k)
		_refresh())
	panel.restart_requested.connect(_restart)
	add_child(panel)
	_restart()


func _restart() -> void:
	if _tower != null:
		_tower.queue_free()
	var map: Dictionary = Registry.maps[MAP_ID]
	_tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child(_tower)
	_tower.material_id = _material_id
	_tower.setup(0, map, RuleSet.from_dict(Registry.presets[_preset_id]))
	_tower.height_changed.connect(func(_h: float) -> void: _refresh())
	_tower.piece_settled.connect(func(_id: int) -> void: _refresh())
	_tower.piece_dropped.connect(func(id: int) -> void: print("piece dropped: ", id))
	_cam.track(_tower, float(map["grid"]["w"]) * Grid.CELL * 0.5, _platform_width_px(map))
	_refresh()


func _refresh() -> void:
	var names: PackedStringArray = []
	for k in _tower.next_pieces(maxi(1, _tower.rules.preview_count)):
		names.append(PieceDefs.Kind.keys()[k])
	_label.text = "Height: %.1f   Next: %s   (F1 = debug)" % [
			_tower.get_top_height_cells(), " ".join(names)]


func _platform_width_px(map: Dictionary) -> float:
	var lo: int = 1000000
	var hi: int = -1000000
	for c: Dictionary in map.get("platform", []):
		lo = mini(lo, int(c["x"]))
		hi = maxi(hi, int(c["x"]))
	return float(maxi(hi - lo + 1, 0)) * Grid.CELL
