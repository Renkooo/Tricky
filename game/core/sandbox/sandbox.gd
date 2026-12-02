extends Node2D
## Dev sandbox: one tower on race_meadow_narrow with the medium preset.

const MAP_ID := "race_meadow_narrow"
const PRESET_ID := "medium"
const CAMERA_ZOOM := 1.5
const CAMERA_CELLS_UP := 9.0  # camera centre height above the platform

var _tower: Tower
var _label: Label


func _ready() -> void:
	var map: Dictionary = Registry.maps[MAP_ID]
	var rules: RuleSet = RuleSet.from_dict(Registry.presets[PRESET_ID])
	_tower = (load("res://core/tower/tower.tscn") as PackedScene).instantiate()
	add_child(_tower)
	_tower.setup(0, map, rules)
	var input := PlayerInput.new()
	add_child(input)
	input.command.connect(_tower.handle_command)
	_tower.height_changed.connect(func(_h: float) -> void: _refresh())
	_tower.piece_settled.connect(func(_id: int) -> void: _refresh())
	_tower.piece_dropped.connect(func(id: int) -> void: print("piece dropped: ", id))

	var cam := Camera2D.new()
	cam.position = Vector2(float(map["grid"]["w"]) * Grid.CELL * 0.5, -CAMERA_CELLS_UP * Grid.CELL)
	cam.zoom = Vector2.ONE * CAMERA_ZOOM
	add_child(cam)

	var layer := CanvasLayer.new()
	_label = Label.new()
	layer.add_child(_label)
	add_child(layer)
	_refresh()


func _refresh() -> void:
	var names: PackedStringArray = []
	for k in _tower.next_pieces(maxi(1, _tower.rules.preview_count)):
		names.append(PieceDefs.Kind.keys()[k])
	_label.text = "Height: %.1f   Next: %s" % [_tower.get_top_height_cells(), " ".join(names)]
