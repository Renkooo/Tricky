extends SceneTree
## Generates res://ui/theme/tricky_theme.tres (the project-wide theme, gui/theme/custom).
## Run: godot --headless --path game -s res://ui/theme/build_theme.gd   (re-run after editing).

const CREAM := Color("f7ecd2")
const PAPER := Color("efe0bd")
const WOOD := Color("8a5a35")
const WOOD_DARK := Color("5b3a22")
const INK := Color("3b2a1c")
const GREEN := Color("4f8a4b")
const GREEN_DARK := Color("356a38")
const GOLD := Color("f2c14e")
const NONE := Color(0, 0, 0, 0)
const OUT_PATH := "res://ui/theme/tricky_theme.tres"


func _init() -> void:
	var t := Theme.new()
	t.default_font_size = 32
	_labels(t)
	_buttons(t)
	_checks(t)
	_panels(t)
	_inputs(t)
	_tabs(t)
	_misc(t)
	print("theme save: ", ResourceSaver.save(t, OUT_PATH))
	quit()


func _box(bg: Color, radius: int = 16, border: Color = NONE, bw: int = 0, pad: Vector2 = Vector2(24, 12), shadow: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(bw)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	if shadow > 0:
		s.shadow_color = Color(0.1, 0.05, 0.0, 0.35)
		s.shadow_size = shadow
		s.shadow_offset = Vector2(0, shadow * 0.4)
	return s


func _variation(t: Theme, name: String, base: String) -> void:
	t.set_type_variation(name, base)


func _labels(t: Theme) -> void:
	t.set_color("font_color", "Label", INK)
	t.set_constant("line_spacing", "Label", 4)
	_variation(t, "TitleLabel", "Label")
	t.set_font_size("font_size", "TitleLabel", 88)
	t.set_color("font_color", "TitleLabel", CREAM)
	t.set_color("font_outline_color", "TitleLabel", WOOD_DARK)
	t.set_constant("outline_size", "TitleLabel", 16)
	_variation(t, "HeaderLabel", "Label")
	t.set_font_size("font_size", "HeaderLabel", 48)
	t.set_color("font_color", "HeaderLabel", WOOD_DARK)
	# Titles that sit directly on the backdrop (no card): same as TitleLabel but smaller.
	_variation(t, "ScreenTitle", "Label")
	t.set_font_size("font_size", "ScreenTitle", 72)
	t.set_color("font_color", "ScreenTitle", CREAM)
	t.set_color("font_outline_color", "ScreenTitle", WOOD_DARK)
	t.set_constant("outline_size", "ScreenTitle", 14)
	# In-game text: cream with a dark outline, readable over any background.
	_variation(t, "HudLabel", "Label")
	t.set_color("font_color", "HudLabel", CREAM)
	t.set_color("font_outline_color", "HudLabel", Color(0.12, 0.07, 0.03, 0.95))
	t.set_constant("outline_size", "HudLabel", 8)
	t.set_color("font_shadow_color", "HudLabel", Color(0, 0, 0, 0.4))
	t.set_constant("shadow_offset_y", "HudLabel", 2)
	t.set_font_size("font_size", "HudLabel", 30)
	_variation(t, "HudPanel", "PanelContainer")
	t.set_stylebox("panel", "HudPanel", _box(Color(0.19, 0.12, 0.07, 0.82), 18, Color(WOOD, 0.9), 3, Vector2(16, 6), 8))
	_variation(t, "HudPanelLocal", "PanelContainer")
	t.set_stylebox("panel", "HudPanelLocal", _box(Color(0.19, 0.12, 0.07, 0.88), 18, GOLD, 4, Vector2(16, 6), 8))
	_variation(t, "SlotPanel", "PanelContainer")
	t.set_stylebox("panel", "SlotPanel", _box(PAPER, 16, Color(WOOD, 0.5), 2, Vector2(14, 8)))
	_variation(t, "DimmerPanel", "Panel")
	t.set_stylebox("panel", "DimmerPanel", _box(Color(0.08, 0.05, 0.03, 0.72), 0))


func _buttons(t: Theme) -> void:
	for type: String in ["Button", "OptionButton", "MenuButton"]:
		t.set_stylebox("normal", type, _box(WOOD, 18, WOOD_DARK, 3, Vector2(28, 12), 6))
		t.set_stylebox("hover", type, _box(WOOD.lightened(0.15), 18, GOLD, 3, Vector2(28, 12), 6))
		t.set_stylebox("pressed", type, _box(WOOD_DARK, 18, GOLD, 3, Vector2(28, 14)))
		t.set_stylebox("focus", type, _box(NONE, 20, GOLD, 6, Vector2(28, 12)))
		t.set_stylebox("disabled", type, _box(Color(0.55, 0.5, 0.44, 0.6), 18, Color(0.4, 0.36, 0.3, 0.6), 3, Vector2(28, 12)))
		t.set_color("font_color", type, CREAM)
		t.set_color("font_hover_color", type, Color.WHITE)
		t.set_color("font_pressed_color", type, GOLD)
		t.set_color("font_focus_color", type, Color.WHITE)
		t.set_color("font_disabled_color", type, Color(0.85, 0.8, 0.7, 0.6))
		t.set_color("font_outline_color", type, WOOD_DARK)
		t.set_constant("outline_size", type, 4)
		t.set_constant("h_separation", type, 12)
		t.set_constant("align_to_largest_stylebox", type, 1)
	_variation(t, "PrimaryButton", "Button")
	t.set_stylebox("normal", "PrimaryButton", _box(GREEN, 18, GREEN_DARK, 3, Vector2(36, 14), 6))
	t.set_stylebox("hover", "PrimaryButton", _box(GREEN.lightened(0.15), 18, GOLD, 3, Vector2(36, 14), 6))
	t.set_stylebox("pressed", "PrimaryButton", _box(GREEN_DARK, 18, GOLD, 3, Vector2(36, 16)))
	t.set_font_size("font_size", "PrimaryButton", 36)


func _checks(t: Theme) -> void:
	for type: String in ["CheckBox", "CheckButton"]:
		t.set_color("font_color", type, INK)
		t.set_color("font_hover_color", type, GREEN_DARK)
		t.set_color("font_pressed_color", type, INK)
		t.set_color("font_focus_color", type, INK)
		t.set_color("font_hover_pressed_color", type, GREEN_DARK)
		t.set_constant("outline_size", type, 0)
		t.set_color("font_outline_color", type, NONE)
		t.set_stylebox("normal", type, _box(NONE, 12, NONE, 0, Vector2(10, 8)))
		t.set_stylebox("hover", type, _box(Color(1, 1, 1, 0.25), 12, NONE, 0, Vector2(10, 8)))
		t.set_stylebox("pressed", type, _box(NONE, 12, NONE, 0, Vector2(10, 8)))
		t.set_stylebox("hover_pressed", type, _box(Color(1, 1, 1, 0.25), 12, NONE, 0, Vector2(10, 8)))
		t.set_stylebox("focus", type, _box(NONE, 12, GREEN, 4, Vector2(10, 8)))
		t.set_constant("h_separation", type, 16)
		t.set_icon("checked", type, _check_icon(true))
		t.set_icon("unchecked", type, _check_icon(false))
		t.set_icon("checked_disabled", type, _check_icon(true))
		t.set_icon("unchecked_disabled", type, _check_icon(false))


func _check_icon(on: bool) -> ImageTexture:
	var n := 40
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var inner: float = Vector2(clampf(x, 9, n - 10), clampf(y, 9, n - 10)).distance_to(Vector2(x, y))
			if inner > 9.0:
				continue
			var edge: int = mini(mini(x, n - 1 - x), mini(y, n - 1 - y))
			img.set_pixel(x, y, WOOD_DARK if inner > 7.0 or edge < 3 else (GREEN if on else CREAM))
	if on:  # tick mark
		for i in 8:
			for w in 4:
				img.set_pixel(10 + i, 19 + i + w - 2, CREAM)
		for i in 14:
			for w in 4:
				img.set_pixel(17 + i, 27 - i + w - 2, CREAM)
	return ImageTexture.create_from_image(img)


func _panels(t: Theme) -> void:
	t.set_stylebox("panel", "PanelContainer", _box(CREAM, 24, WOOD, 4, Vector2(28, 22), 14))
	t.set_stylebox("panel", "Panel", _box(CREAM, 24, WOOD, 4, Vector2(28, 22), 14))
	t.set_stylebox("panel", "PopupPanel", _box(CREAM, 18, WOOD, 4, Vector2(12, 12), 14))
	t.set_stylebox("panel", "PopupMenu", _box(CREAM, 14, WOOD, 4, Vector2(10, 10), 10))
	t.set_stylebox("hover", "PopupMenu", _box(GREEN.lightened(0.45), 10, NONE, 0, Vector2(10, 6)))
	t.set_color("font_color", "PopupMenu", INK)
	t.set_color("font_hover_color", "PopupMenu", INK)
	t.set_constant("v_separation", "PopupMenu", 10)
	t.set_constant("separation", "VBoxContainer", 14)
	t.set_constant("separation", "HBoxContainer", 16)
	t.set_constant("h_separation", "GridContainer", 20)
	t.set_constant("v_separation", "GridContainer", 14)
	for side: String in ["left", "right"]:
		t.set_constant("margin_" + side, "MarginContainer", 24)
	for side: String in ["top", "bottom"]:
		t.set_constant("margin_" + side, "MarginContainer", 16)
	var scroll := _box(Color(0.5, 0.35, 0.2, 0.25), 8, NONE, 0, Vector2(8, 8))  # padding = bar width 16
	for type: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", type, scroll)
		t.set_stylebox("grabber", type, _box(WOOD, 8, NONE, 0, Vector2(8, 8)))
		t.set_stylebox("grabber_highlight", type, _box(GREEN, 8, NONE, 0, Vector2(8, 8)))
		t.set_stylebox("grabber_pressed", type, _box(GREEN_DARK, 8, NONE, 0, Vector2(8, 8)))


func _inputs(t: Theme) -> void:
	for type: String in ["LineEdit", "TextEdit"]:
		t.set_stylebox("normal", type, _box(Color("fff8e6"), 14, WOOD, 3, Vector2(18, 12)))
		t.set_stylebox("focus", type, _box(Color("fffdf2"), 14, GREEN, 4, Vector2(18, 12)))
		t.set_stylebox("read_only", type, _box(PAPER, 14, WOOD, 3, Vector2(18, 12)))
		t.set_color("font_color", type, INK)
		t.set_color("font_placeholder_color", type, Color(INK, 0.45))
		t.set_color("caret_color", type, GREEN_DARK)
		t.set_color("selection_color", type, Color(GREEN, 0.4))
	var line := _box(Color(0.5, 0.35, 0.2, 0.35), 8, NONE, 0, Vector2.ZERO)
	line.content_margin_top = 8
	line.content_margin_bottom = 8
	t.set_stylebox("slider", "HSlider", line)
	t.set_stylebox("grabber_area", "HSlider", _box(GREEN, 8, NONE, 0, Vector2(8, 8)))
	t.set_stylebox("grabber_area_highlight", "HSlider", _box(GREEN.lightened(0.15), 8, NONE, 0, Vector2.ZERO))
	t.set_icon("grabber", "HSlider", _knob(false))
	t.set_icon("grabber_highlight", "HSlider", _knob(true))
	t.set_icon("grabber_disabled", "HSlider", _knob(false))
	t.set_color("font_color", "SpinBox", INK)
	t.set_icon("updown", "SpinBox", _tri_icon(true, true))
	for type: String in ["OptionButton", "MenuButton"]:
		t.set_icon("arrow", type, _tri_icon(false, false))
		t.set_constant("arrow_margin", type, 16)


## Small filled triangle(s): `both` = up and down (spin box), else one pointing down (drop-downs).
func _tri_icon(both: bool, dark: bool) -> ImageTexture:
	var img := Image.create(28, 44 if both else 20, false, Image.FORMAT_RGBA8)
	var c: Color = WOOD_DARK if dark else CREAM
	for i in 9:
		for x in range(14 - i, 14 + i + 1):  # widening downward: an up-arrow at the top ...
			if both:
				img.set_pixel(x, 4 + i, c)
		for x in range(14 - (8 - i), 14 + (8 - i) + 1):  # ... narrowing downward: a down-arrow
			img.set_pixel(x, 32 + i if both else 4 + i, c)
	return ImageTexture.create_from_image(img)


func _knob(hot: bool) -> ImageTexture:
	var n := 44
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n, n) * 0.5
	for y in n:
		for x in n:
			var d := c.distance_to(Vector2(x + 0.5, y + 0.5))
			if d < 20.0:
				img.set_pixel(x, y, WOOD_DARK if d > 16.0 else (GOLD if hot else CREAM))
	return ImageTexture.create_from_image(img)


func _tabs(t: Theme) -> void:
	t.set_stylebox("tab_unselected", "TabContainer", _box(WOOD, 16, WOOD_DARK, 3, Vector2(30, 12)))
	t.set_stylebox("tab_hovered", "TabContainer", _box(WOOD.lightened(0.15), 16, GOLD, 3, Vector2(30, 12)))
	t.set_stylebox("tab_selected", "TabContainer", _box(CREAM, 16, WOOD, 4, Vector2(30, 12)))
	t.set_stylebox("tab_focus", "TabContainer", _box(NONE, 16, GOLD, 5, Vector2(30, 12)))
	t.set_stylebox("panel", "TabContainer", _box(CREAM, 20, WOOD, 4, Vector2(20, 16), 12))
	t.set_color("font_unselected_color", "TabContainer", CREAM)
	t.set_color("font_hovered_color", "TabContainer", Color.WHITE)
	t.set_color("font_selected_color", "TabContainer", INK)
	t.set_constant("h_separation", "TabContainer", 8)


func _misc(t: Theme) -> void:
	t.set_stylebox("separator", "HSeparator", _box(Color(WOOD, 0.5), 2, NONE, 0, Vector2.ZERO))
	t.set_constant("separation", "HSeparator", 16)
	t.set_color("font_color", "ItemList", INK)
	t.set_stylebox("panel", "ItemList", _box(Color("fff8e6"), 14, WOOD, 3, Vector2(12, 8)))
	t.set_stylebox("background", "ProgressBar", _box(Color(0.3, 0.2, 0.1, 0.4), 10))
	t.set_stylebox("fill", "ProgressBar", _box(GREEN, 10))
	t.set_color("default_color", "RichTextLabel", INK)
