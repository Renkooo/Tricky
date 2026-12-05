class_name NextPanel
extends PanelContainer
## The local player's upcoming pieces: a "NEXT" caption over equal slots (docs/06 §6). Placed by NextQueue.

const CELL_PX := 20

var _preview := PiecePreview.new()


func _init() -> void:
	theme_type_variation = &"HudPanelLocal"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	add_child(box)
	var caption := UiKit.label(tr("HUD_NEXT"))
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 14)
	caption.modulate = Color(1.0, 0.85, 0.45)
	box.add_child(caption)
	_preview.vertical = true
	_preview.cell_px = CELL_PX
	box.add_child(_preview)


func set_kinds(k: Array[int]) -> void:
	_preview.set_kinds(k)
	visible = not k.is_empty()
	size = Vector2.ZERO  # re-shrink to the content
