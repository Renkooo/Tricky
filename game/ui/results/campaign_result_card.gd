class_name CampaignResultCard
extends VBoxContainer
## Result of a campaign round: animated stars, each condition with check mark and reached value,
## "New best!" and the buttons Next level / Retry / Level select. `chosen("next_level" | "retry" | "level_select")`.

signal chosen(action: String)

const POP_S := 0.4

var res: Dictionary  ## CampaignRunner.finish_round() result
var stars_row: StarRow
var buttons: Dictionary[String, Button] = {}


func _init(finish_result: Dictionary) -> void:
	res = finish_result
	add_theme_constant_override("separation", 10)


func _ready() -> void:
	var lvl: Dictionary = CampaignRunner.level(res.level_id)
	var stars: int = res.stars
	var head := UiKit.label("%d. %s" % [int(lvl.get("order", 0)), lvl.get("name", res.level_id)], &"HeaderLabel")
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(head)
	var verdict := UiKit.label(tr("CAMP_COMPLETE") if stars > 0 else tr("CAMP_FAILED"))
	verdict.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(verdict)
	stars_row = StarRow.new(58.0)
	stars_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	add_child(stars_row)
	if res.improved and stars > 0:
		var nb := UiKit.label(tr("CAMP_NEW_BEST"), &"HeaderLabel")
		nb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nb.add_theme_color_override("font_color", StarRow.GOLD_TEXT)
		add_child(nb)
	add_child(HSeparator.new())
	for d: Dictionary in res.details:
		add_child(_condition_row(d))
	add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	add_child(row)
	var next_ok: bool = res.next_unlocked
	if next_ok:
		_add_button(row, "next_level", tr("CAMP_NEXT"), stars > 0)
	_add_button(row, "retry", tr("CAMP_RETRY") if stars > 0 else tr("CAMP_TRY_AGAIN"), stars == 0)
	_add_button(row, "level_select", tr("CAMP_LEVEL_SELECT"), false)
	(buttons["next_level"] if next_ok else buttons["retry"]).grab_focus()
	_animate(stars)


func _condition_row(d: Dictionary) -> Control:
	var text: String = "%s %s" % ["✓" if d.met else "✗", CampaignText.condition(d.key, d.value)]
	var got: String = CampaignText.reached(d.key, res.result)
	if got != "":
		text += "  (%s)" % got
	var l := UiKit.label(text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", Color(0.2, 0.55, 0.2) if d.met else Color(0.75, 0.2, 0.15))
	return l


func _add_button(parent: Control, action: String, text: String, primary: bool) -> void:
	var b := UiKit.button(text, func() -> void: chosen.emit(action), primary)
	b.custom_minimum_size.x = 200
	parent.add_child(b)
	buttons[action] = b


func _animate(stars: int) -> void:
	stars_row.filled = 0
	var t := create_tween()
	t.tween_interval(0.3)
	for i in stars:
		t.tween_callback(func() -> void:
			stars_row.popping = i
			stars_row.pop = 0.0
			stars_row.filled = i + 1
			Audio.play_sfx(&"orb_pickup"))
		t.tween_property(stars_row, "pop", 1.0, POP_S)
