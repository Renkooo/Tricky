class_name LevelIntro
extends Control
## Short card at the start of a campaign round: name, intro text and star goals.
## Does not block input; fades out after SHOW_S or on any key / click.

const SHOW_S := 4.0

var level_id: String
var _age: float = 0.0
var _closing: bool = false


func _init(id: String = "") -> void:
	level_id = id


func _ready() -> void:
	UiKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lvl: Dictionary = CampaignRunner.level(level_id)
	var center := CenterContainer.new()
	UiKit.fill(center)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var card := PanelContainer.new()
	card.custom_minimum_size.x = 640
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	card.add_child(box)
	var title := UiKit.label("%d. %s" % [int(lvl.get("order", 0)), lvl.get("name", level_id)], &"HeaderLabel")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var intro := UiKit.label(tr(str(lvl.get("intro", ""))))
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(intro)
	box.add_child(HSeparator.new())
	for g in CampaignText.goals(lvl):
		var l := UiKit.label(CampaignText.goal_line(g))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", StarRow.GOLD_TEXT)
		box.add_child(l)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


func _process(delta: float) -> void:
	_age += delta
	if _age >= SHOW_S:
		dismiss()


func _input(e: InputEvent) -> void:
	if _age > 0.3 and ((e is InputEventKey and e.pressed and not e.echo) or (e is InputEventMouseButton and e.pressed) \
			or (e is InputEventJoypadButton and e.pressed)):
		dismiss()


func dismiss() -> void:
	if _closing:
		return
	_closing = true
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.25)
	t.tween_callback(queue_free)
