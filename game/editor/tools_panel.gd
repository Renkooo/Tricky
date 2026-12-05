class_name EditorToolsPanel
extends VBoxContainer
## Paint tools (one is always selected) and the two quick actions Mirror / Clear.

const TIPS: Array[String] = [
	"Paint solid ground. Click or drag on the grid.",
	"Paint cells that crumble and fall (used by Battle royale).",
	"Remove cells. Dragging with the right mouse button erases with any tool.",
	"Click a row to place the finish line, click it again to remove it. Race-like modes end there.",
	"Place lasers (as many as you like). Horizontal: click a row. Vertical: click a column line. Click an existing laser to remove it. Puzzle cuts pieces above a horizontal laser and pieces crossing a vertical one.",
]

var ctrl: EditorController
var _tool_buttons: Array[Button] = []
var _axis_buttons: Dictionary = {}  ## axis -> Button


func _init(c: EditorController, on_clear: Callable) -> void:
	ctrl = c
	add_theme_constant_override("separation", 8)
	add_child(EditorUi.heading("Tools"))
	var group := ButtonGroup.new()
	for i: int in EditorController.TOOL_NAMES.size():
		var b: Button = EditorUi.button(EditorController.TOOL_NAMES[i], TIPS[i], c.set_tool.bind(i))
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == c.tool
		_tool_buttons.append(b)
		add_child(b)
	var axes := ButtonGroup.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for axis: String in [MapLasers.H, MapLasers.V]:
		var ab: Button = EditorUi.button("Horizontal" if axis == MapLasers.H else "Vertical",
				"Laser direction (key X switches). Horizontal: click a row. Vertical: click the line between two columns.",
				c.set_laser_axis.bind(axis))
		ab.toggle_mode = true
		ab.button_group = axes
		ab.button_pressed = axis == c.laser_axis
		ab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(ab)
		_axis_buttons[axis] = ab
	add_child(row)
	c.changed.connect(_sync_axis)
	add_child(HSeparator.new())
	add_child(EditorUi.button("Mirror left to right",
			"Copy the left half of the platform onto the right half to make it symmetric.",
			func() -> void: c.edit("Mirror", c.doc.mirror)))
	add_child(EditorUi.button("Clear map",
			"Remove the whole platform, the finish line and all lasers. You can undo it.", on_clear))


func _sync_axis() -> void:
	var b: Button = _axis_buttons.get(ctrl.laser_axis)
	if b != null and not b.button_pressed:
		b.set_pressed_no_signal(true)
