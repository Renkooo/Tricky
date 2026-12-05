class_name DebugPanel
extends CanvasLayer
## F1 dev panel (debug builds only): FPS, body count, material, difficulty, next piece, restart.

signal material_selected(id: String)
signal difficulty_selected(id: String)
signal piece_requested(kind: int)
signal restart_requested
signal wind_toggled(on: bool)  ## force wind at strength 1
signal tilt_toggled(on: bool)  ## force gravity tilt at strength 1
signal map_selected(id: String)
signal action_requested(name: String)  ## crumble / low_gravity / ice / grow / meteor / revert

var _info: Label
var _box: VBoxContainer


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	_box = VBoxContainer.new()
	_box.position = Vector2(8, 40)
	add_child(_box)
	_info = Label.new()
	_box.add_child(_info)
	_add_options("Material", MaterialDB.ids(), material_selected)
	var diffs: Array[String] = []
	for k: String in Registry.presets:
		diffs.append(k)
	_add_options("Difficulty", diffs, difficulty_selected, diffs.find("medium"))
	var maps: Array[String] = []
	for k: String in Registry.maps:
		maps.append(k)
	_add_options("Map", maps, map_selected, maps.find("race_meadow_narrow"))
	_add_pieces()
	var acts := HBoxContainer.new()
	for a: String in ["crumble", "low_gravity", "ice", "grow", "meteor", "revert"]:
		var b := Button.new()
		b.text = a
		b.pressed.connect(action_requested.emit.bind(a))
		acts.add_child(b)
	_box.add_child(acts)
	_add_toggle("Wind", wind_toggled)
	_add_toggle("Gravity tilt", tilt_toggled)
	var restart := Button.new()
	restart.text = "Restart"
	restart.pressed.connect(restart_requested.emit)
	_box.add_child(restart)
	_box.visible = false


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F1:
		_box.visible = not _box.visible


func _process(_delta: float) -> void:
	if _box.visible:
		_info.text = "FPS %d   bodies %d" % [Engine.get_frames_per_second(),
				int(Performance.get_monitor(Performance.PHYSICS_2D_ACTIVE_OBJECTS))]


func _add_options(title: String, items: Array[String], sig: Signal, selected: int = 0) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = title
	row.add_child(label)
	var opt := OptionButton.new()
	for it in items:
		opt.add_item(it)
	opt.select(maxi(selected, 0))
	opt.item_selected.connect(func(i: int) -> void: sig.emit(items[i]))
	row.add_child(opt)
	_box.add_child(row)


func _add_pieces() -> void:
	var row := HBoxContainer.new()
	for k: int in PieceDefs.Kind.values():
		var b := Button.new()
		b.text = PieceDefs.Kind.keys()[k]
		b.pressed.connect(piece_requested.emit.bind(k))
		row.add_child(b)
	_box.add_child(row)


func _add_toggle(title: String, sig: Signal) -> void:
	var cb := CheckBox.new()
	cb.text = title
	cb.toggled.connect(sig.emit)
	_box.add_child(cb)
