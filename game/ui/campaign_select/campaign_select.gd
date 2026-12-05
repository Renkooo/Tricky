class_name CampaignSelect
extends Control
## Campaign level map: a grid of level cards (stars / padlock) and a detail panel of the selected level.
## Emits `play_requested(level_id)` / `back_requested`. Starting the match is Main's job.

signal play_requested(level_id: String)
signal back_requested

const COLUMNS := 5

static var last_selected: String = ""  ## remembered between visits

var progress: CampaignProgress  ## set before adding to the tree to inject a temp save in tests
var levels: Array[Dictionary] = []
var selected: String = ""
var cards: Dictionary[String, LevelCard] = {}
var _detail: VBoxContainer
var _total: Label


func _ready() -> void:
	if progress == null:
		progress = CampaignProgress.new()
		progress.load()
	levels = progress.levels()
	UiKit.fill(self)
	var frame := ScreenFrame.new(tr("MENU_CAMPAIGN"), 1740.0, false, false, false)
	add_child(frame)
	_total = UiKit.label("", &"HeaderLabel")
	_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_total.add_theme_color_override("font_color", StarRow.GOLD_TEXT)
	frame.body.add_child(_total)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 24)
	frame.body.add_child(row)
	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(grid)
	for info in levels:
		var card := LevelCard.new(info)
		card.pressed.connect(_on_card_pressed.bind(info.id))
		card.focus_entered.connect(select.bind(info.id))
		card.mouse_entered.connect(card.grab_focus)
		grid.add_child(card)
		cards[info.id] = card
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_child(panel)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 8)
	panel.add_child(_detail)
	frame.footer.add_child(UiKit.button(tr("BACK"), back_requested.emit))
	_total.text = tr("CAMP_STARS_TOTAL") % [progress.total_stars(), levels.size() * 3]
	var start: String = last_selected if cards.has(last_selected) else _default_level()
	cards[start].grab_focus()
	select(start)


func _unhandled_input(event: InputEvent) -> void:
	if PadMenu.is_back(event):
		back_requested.emit()
		get_viewport().set_input_as_handled()


func _default_level() -> String:
	for info in levels:
		if info.unlocked and info.stars == 0:
			return info.id
	return levels[0].id if not levels.is_empty() else ""


func _info(id: String) -> Dictionary:
	for info in levels:
		if info.id == id:
			return info
	return {}


func select(id: String) -> void:
	if id == selected or not cards.has(id):
		return
	selected = id
	last_selected = id
	_build_detail(_info(id))


## Click / Enter on a card: selects it and moves focus to Play (second Enter starts).
func _on_card_pressed(id: String) -> void:
	select(id)
	var play: Node = _detail.find_child("PlayButton", true, false)
	if play is Button:
		(play as Button).grab_focus()


func _build_detail(info: Dictionary) -> void:
	for c in _detail.get_children():
		_detail.remove_child(c)
		c.queue_free()
	var lvl: Dictionary = info.level
	var title := UiKit.label("%d. %s" % [info.order, info.name], &"HeaderLabel")
	_detail.add_child(title)
	var mode_name: String = tr(str(Registry.modes.get(lvl.get("mode", ""), {}).get("name_key", lvl.get("mode", ""))))
	_detail.add_child(UiKit.label(tr("CAMP_MODE") % mode_name))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	_detail.add_child(top)
	var thumb := MapThumbnail.new()
	thumb.custom_minimum_size = Vector2(120, 168)
	thumb.show_map(Registry.maps.get(lvl.get("map", ""), {}))
	top.add_child(thumb)
	var intro := UiKit.label(tr(str(lvl.get("intro", ""))))
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(intro)
	for g in CampaignText.goals(lvl):
		var l := UiKit.label(CampaignText.goal_line(g))
		l.add_theme_color_override("font_color", StarRow.GOLD_TEXT if int(g.star) <= int(info.stars) else Color(0.35, 0.27, 0.2))
		_detail.add_child(l)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(spacer)
	if info.unlocked:
		var play := UiKit.button(tr("CAMP_PLAY"), func() -> void: play_requested.emit(info.id), true)
		play.name = &"PlayButton"
		play.custom_minimum_size.y = 76
		_detail.add_child(play)
	else:
		var lock := UiKit.label(tr("CAMP_LOCKED"))
		lock.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail.add_child(lock)
