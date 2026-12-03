class_name NextPanel
extends PanelContainer
## The local player's upcoming pieces, stacked vertically (docs/06 §6). Placed by NextQueue.

const CELL_PX := 21

var _preview := PiecePreview.new()


func _init() -> void:
	theme_type_variation = &"HudPanelLocal"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview.vertical = true
	_preview.cell_px = CELL_PX
	add_child(_preview)


func set_kinds(k: Array[int]) -> void:
	_preview.set_kinds(k)
	visible = not k.is_empty()
	size = Vector2.ZERO  # re-shrink to the content
