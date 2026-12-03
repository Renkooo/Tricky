class_name LevelCard
extends Button
## One level of the campaign grid: number, name, stars (or a padlock when locked).
## Locked cards stay focusable (the detail panel explains the lock) but look dimmed.

var info: Dictionary


func _init(level_info: Dictionary) -> void:
	info = level_info
	custom_minimum_size = Vector2(200, 150)
	focus_mode = Control.FOCUS_ALL
	toggle_mode = false
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)
	UiKit.fill(box)
	box.offset_left = 6
	box.offset_right = -6
	add_child(box)
	var num := UiKit.label(str(info.order), &"HeaderLabel")
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(num)
	var nm := UiKit.label(str(info.name))
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.clip_text = true
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.add_theme_font_size_override("font_size", 24)
	for l: Label in [num, nm]:  # dark theme text is unreadable on the wood card
		l.add_theme_color_override("font_color", Color(0.98, 0.93, 0.82))
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(nm)
	if info.unlocked:
		var row := StarRow.new(28.0)
		row.filled = int(info.stars)
		row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(row)
	else:
		var lock := LockIcon.new()
		lock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(lock)
		modulate = Color(1, 1, 1, 0.55)


## Small padlock drawn with primitives.
class LockIcon extends Control:
	func _init() -> void:
		custom_minimum_size = Vector2(24, 22)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Color(0.72, 0.74, 0.8)
		var cx: float = size.x * 0.5
		draw_arc(Vector2(cx, 8), 5.5, PI, TAU, 12, c, 2.5)
		draw_line(Vector2(cx - 5.5, 8), Vector2(cx - 5.5, 11), c, 2.5)
		draw_line(Vector2(cx + 5.5, 8), Vector2(cx + 5.5, 11), c, 2.5)
		draw_rect(Rect2(cx - 8, 11, 16, 11), c)
		draw_circle(Vector2(cx, 16.5), 2.0, Color(0.2, 0.2, 0.25))
