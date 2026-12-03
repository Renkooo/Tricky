class_name ScreenFrame
extends Control
## Standard menu screen: backdrop (or dimmed overlay), one rounded card with a title, a body and a
## footer row of buttons. Normal frames fill the screen height and scroll the body when it is taller;
## `compact` frames shrink to their content and centre (short screens: pause, results, online).

var body := VBoxContainer.new()
var footer := HBoxContainer.new()
var _scroll: ScrollContainer


func _init(title: String, width: float = 900.0, compact: bool = false, dim: bool = false, scrolling: bool = true) -> void:
	UiKit.fill(self)
	UiSounds.install(Engine.get_main_loop() as SceneTree)
	if dim:
		var d := Panel.new()
		d.theme_type_variation = &"DimmerPanel"
		UiKit.fill(d)
		add_child(d)
	else:
		add_child(MenuBackdrop.new())
	var margin := MarginContainer.new()
	UiKit.fill(margin)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	add_child(margin)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = width
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	card.size_flags_vertical = Control.SIZE_FILL if not compact and not scrolling else Control.SIZE_SHRINK_CENTER
	margin.add_child(card)
	var inner := VBoxContainer.new()
	card.add_child(inner)
	var t := UiKit.label(title, &"HeaderLabel")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inner.add_child(t)
	inner.add_child(HSeparator.new())
	if compact or not scrolling:
		body.size_flags_vertical = Control.SIZE_SHRINK_BEGIN if compact else Control.SIZE_EXPAND_FILL
		inner.add_child(body)
	else:
		var scroll := ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.follow_focus = true
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(body)
		inner.add_child(scroll)
		# The card hugs short content; taller content fills the screen and scrolls.
		_scroll = scroll
		body.minimum_size_changed.connect(_fit)
		resized.connect(_fit)
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	footer.add_theme_constant_override("separation", 24)
	inner.add_child(Control.new())  # breathing room above the buttons
	footer.visible = false
	footer.child_entered_tree.connect(func(_c: Node) -> void: footer.visible = true)
	inner.add_child(footer)


const CHROME_PX := 300.0  ## screen margins + title + footer + card padding around the scroll area


func _fit() -> void:
	_scroll.custom_minimum_size.y = clampf(body.get_combined_minimum_size().y, 0.0, maxf(size.y - CHROME_PX, 200.0))
