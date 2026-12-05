class_name EditorToolsPanel
extends VBoxContainer
## Paint tools (one is always selected) and the two quick actions Mirror / Clear.

const TIPS: Array[String] = [
	"Paint solid ground. Click or drag on the grid.",
	"Paint cells that crumble and fall (used by Battle royale).",
	"Remove cells. Dragging with the right mouse button erases with any tool.",
	"Click a row to place the finish line, click it again to remove it. Race-like modes end there.",
	"Click a row to place the laser line, click it again to remove it. Puzzle-like modes cut pieces above it.",
]

var ctrl: EditorController
var _tool_buttons: Array[Button] = []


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
	add_child(HSeparator.new())
	add_child(EditorUi.button("Mirror left to right",
			"Copy the left half of the platform onto the right half to make it symmetric.",
			func() -> void: c.edit("Mirror", c.doc.mirror)))
	add_child(EditorUi.button("Clear map",
			"Remove the whole platform and both lines. You can undo it.", on_clear))
