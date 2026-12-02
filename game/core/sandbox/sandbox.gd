extends Node2D
## Dev sandbox: one tower on race_meadow_narrow. F1 = debug panel (material, difficulty...).

const PRESET_ID := "medium"

var _tower: Tower
var _label: Label
var _map_id: String = "race_meadow_narrow"
var _preset_id: String = PRESET_ID
var _material_id: String = "wood"
var _cam: TowerCamera
var _wind_on: bool = false
var _tilt_on: bool = false
var _notice: String = ""  # placeholder wind / tilt warning text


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
	panel.map_selected.connect(func(id: String) -> void:
		_map_id = id
		_restart())
	panel.action_requested.connect(_on_action)
	panel.wind_toggled.connect(func(on: bool) -> void:
		_wind_on = on
		_restart())
	panel.tilt_toggled.connect(func(on: bool) -> void:
		_tilt_on = on
		_restart())
	add_child(panel)
	_restart()


func _restart() -> void:
	if _tower != null:
		_tower.queue_free()
	var map: Dictionary = Registry.maps[_map_id]
	_tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child(_tower)
	_tower.material_id = _material_id
	var rules := RuleSet.from_dict(Registry.presets[_preset_id])
	rules.wind = 1.0 if _wind_on else rules.wind
	rules.gravity_tilt = 1.0 if _tilt_on else rules.gravity_tilt
	_tower.setup(0, map, rules)
	_notice = ""
	_connect_modifiers()
	_tower.height_changed.connect(func(_h: float) -> void: _refresh())
	_tower.piece_settled.connect(func(_id: int) -> void: _refresh())
	_tower.piece_dropped.connect(func(id: int) -> void: print("piece dropped: ", id))
	_cam.track(_tower, float(map["grid"]["w"]) * Grid.CELL * 0.5, _platform_width_px(map))
	_refresh()


func _on_action(action: String) -> void:
	match action:
		"crumble": _tower.crumble_next()
		"low_gravity": _tower.set_gravity_scale(0.3)
		"ice": _tower.set_material_all("ice")
		"grow": _tower.set_piece_scale(1.1)
		"meteor": _tower.spawn_meteor(randf_range(1.0, 8.0))
		"revert":
			_tower.set_gravity_scale(1.0)
			_tower.restore_materials()
			_tower.set_piece_scale(1.0)


func _connect_modifiers() -> void:
	if _tower.wind != null:
		_tower.wind.gust_warning.connect(func(d: int, t: float) -> void:
			_set_notice("WIND %s in %.1f s" % ["-->" if d > 0 else "<--", t]))
		_tower.wind.gust_started.connect(func(d: int, _t: float) -> void:
			_set_notice("WIND %s" % ["-->" if d > 0 else "<--"]))
		_tower.wind.gust_ended.connect(_set_notice.bind(""))
	if _tower.tilt != null:
		_tower.tilt.tilt_warning.connect(func(deg: float, t: float) -> void:
			_set_notice("TILT %.0f deg in %.1f s" % [deg, t]))
		_tower.tilt.tilt_started.connect(func(deg: float, _t: float) -> void:
			_set_notice("TILT %.0f deg" % deg))
		_tower.tilt.tilt_ended.connect(_set_notice.bind(""))


func _set_notice(text: String) -> void:
	_notice = text
	_refresh()


func _refresh() -> void:
	var names: PackedStringArray = []
	for k in _tower.next_pieces(maxi(1, _tower.rules.preview_count)):
		names.append(PieceDefs.Kind.keys()[k])
	_label.text = "Height: %.1f   Next: %s   (F1 = debug)   %s" % [
			_tower.get_top_height_cells(), " ".join(names), _notice]


func _platform_width_px(map: Dictionary) -> float:
	var lo: int = 1000000
	var hi: int = -1000000
	for c: Dictionary in map.get("platform", []):
		lo = mini(lo, int(c["x"]))
		hi = maxi(hi, int(c["x"]))
	return float(maxi(hi - lo + 1, 0)) * Grid.CELL
