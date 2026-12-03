class_name Hud
extends Control
## In-match HUD (mounted by MatchScene into %HudLayer): one top bar (round + global info), the local next-pieces
## queue (NextQueue), notices (ModeHud), countdown, pause overlay (Esc). Reads only;
## the one action it takes is leaving the match for "Main menu" (online: leaves the session too).

var scene: MatchScene  ## set by MatchScene before add_child

var _bar_label: Label
var _local_label: Label  ## spells / sabotage of the local player (second row of the top bar)
var _ticks: Label  ## spell milestone progress (piece-limit modes): filled = reached
var _count: Label
var _modehud: ModeHud
var _pause: PauseOverlay
var _dev: PanelContainer
var _wind: Dictionary = {}  ## {dir, left, active} while a gust is announced / blowing
var _tilt: Dictionary = {}  ## {deg, left, active}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UiKit.fill(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var next := NextQueue.new()
	next.scene = scene
	add_child(next)
	var bar := PanelContainer.new()
	bar.theme_type_variation = &"HudPanel"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 12)
	bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bar_label = UiKit.label("", &"HudLabel")
	_bar_label.add_theme_font_size_override("font_size", 34)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	bar.add_child(rows)
	rows.add_child(_bar_label)
	_local_label = UiKit.label("", &"HudLabel")  # local spells / target / sabotage points
	_local_label.add_theme_font_size_override("font_size", 26)
	_local_label.add_theme_color_override("font_color", Color("f2c14e"))
	_local_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_local_label)
	_ticks = UiKit.label("", &"HudLabel")
	_ticks.add_theme_font_size_override("font_size", 20)
	_ticks.add_theme_color_override("font_color", SpellLineOverlay.COLOR)
	_ticks.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_ticks)
	_count = UiKit.label("", &"HudLabel")
	_count.add_theme_font_size_override("font_size", 200)
	_count.add_theme_constant_override("outline_size", 24)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_count)
	UiKit.fill(_count)
	_modehud = ModeHud.new()
	add_child(_modehud)
	_pause = PauseOverlay.new()
	_pause.resume_requested.connect(_set_paused.bind(false))
	_pause.menu_requested.connect(_to_menu)
	add_child(_pause)
	_build_dev()
	scene.round_built.connect(_wire_modifiers)
	Match.phase_changed.connect(_on_phase)
	_wire_modifiers()


func _process(delta: float) -> void:
	var ph: int = Match.phase
	_count.text = str(ceili(Match.countdown_left)) if ph == Match.Phase.COUNTDOWN else ""
	var tower: Tower = scene.towers.get(Match.local_player_id)
	if scene.mode == null or tower == null:
		return
	var state: Dictionary = scene.mode.get_hud_state(Match.local_player_id)
	var parts: PackedStringArray = [tr("HUD_ROUND") % [Match.round_index, Match.rounds]]
	var rest: Dictionary = state.duplicate()  # goal_rows already shows pieces_left / score
	rest.erase("pieces_left")
	rest.erase("score")
	if not (state.has("finish") and state.has("height")):  # "Height x / goal" says it all
		parts.append_array(HudFormat.goal_rows(state))
	parts.append_array(HudFormat.tower_rows(rest))  # the local player's own numbers (placed N/M, team ...)
	parts.append_array(HudFormat.global_rows(state))
	parts.append_array(HudFormat.royale_rows(state))
	_bar_label.text = "   ·   ".join(parts)
	_local_label.text = _local_text(state)
	_local_label.visible = _local_label.text != ""
	_ticks.text = _tick_text()
	_ticks.visible = _ticks.text != ""
	_tick_alert(_wind, delta)
	_tick_alert(_tilt, delta)
	var alerts: PackedStringArray = []
	if not _wind.is_empty():
		alerts.append(tr("HUD_WIND") % ["→" if _wind["dir"] > 0 else "←", _wind["left"]])
	if not _tilt.is_empty():
		alerts.append(tr("HUD_TILT") % ["→" if _tilt["deg"] > 0.0 else "←", absf(_tilt["deg"]), _tilt["left"]])
	_modehud.update(state, delta, "   ".join(alerts))


## Local spells + target + sabotage points ("" when the match has neither).
func _local_text(state: Dictionary) -> String:
	var lines: PackedStringArray = []
	if scene.spells != null:
		var bag: Dictionary = scene.spells.inventory_for(Match.local_player_id)
		var target: int = scene.spells.selected_target
		var k1: String = HudFormat.key_name("cast_light")
		var k2: String = HudFormat.key_name("cast_dark")
		if not state.has("points"):  # sabotage has its own points line
			lines.append(tr("HUD_SPELL_LINE") % [k1, _pretty(bag.light), k2, _pretty(bag.dark),
					HudFormat.name_of(target) if target >= 0 else tr("NONE")])
	var sab: String = HudFormat.sabotage_text(state, HudFormat.key_name("cast_light"), HudFormat.key_name("cast_dark"))
	if sab != "":
		lines.append(sab)
	return "  ·  ".join(lines)


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and event.keycode == KEY_F1:
		_dev.visible = not _dev.visible
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause") and Match.phase in [Match.Phase.COUNTDOWN, Match.Phase.PLAYING]:
		_set_paused(not _pause.visible)
		get_viewport().set_input_as_handled()


func _tick_alert(a: Dictionary, delta: float) -> void:
	if a.is_empty():
		return
	a["left"] -= delta
	if a["left"] <= 0.0 and not a["active"]:
		a["left"] = 0.0  # gust_started follows
	elif a["left"] <= 0.0:
		a.clear()


func _wire_modifiers() -> void:
	_wind = {}
	_tilt = {}
	if scene.spells != null and not scene.spells.line_claimed.is_connected(_on_spell_line):
		scene.spells.line_claimed.connect(_on_spell_line)
	var t: Tower = scene.towers.get(Match.local_player_id)
	if t == null:
		return
	if t.wind != null:
		t.wind.gust_warning.connect(func(d: int, s: float) -> void: _wind = {"dir": d, "left": s, "active": false})
		t.wind.gust_started.connect(func(d: int, s: float) -> void: _wind = {"dir": d, "left": s, "active": true})
		t.wind.gust_ended.connect(func() -> void: _wind = {})
	if t.tilt != null:
		t.tilt.tilt_warning.connect(func(g: float, s: float) -> void: _tilt = {"deg": g, "left": s, "active": false})
		t.tilt.tilt_started.connect(func(g: float, s: float) -> void: _tilt = {"deg": g, "left": s, "active": true})
		t.tilt.tilt_ended.connect(func() -> void: _tilt = {})


## "◆◇◇" purple ticks for pieces-based spell lines ("" otherwise).
func _tick_text() -> String:
	var m: SpellMilestones = scene.spells.milestones if scene.spells != null else null
	if m == null or not m.active() or m.by != "pieces":
		return ""
	var done: int = m.claimed(Match.local_player_id)
	return " ".join(PackedStringArray(range(m.rows.size()).map(func(i: int) -> String: return "◆" if i < done else "◇")))


func _on_spell_line(pid: int, _index: int, granted: Dictionary) -> void:
	if pid != Match.local_player_id or granted.is_empty():
		return
	var names: PackedStringArray = []
	for id: String in granted.values():
		names.append(_pretty(id))
	_modehud.show_spell(tr("HUD_SPELL_GRANT") % ", ".join(names))


func _on_phase(phase: int) -> void:
	if phase not in [Match.Phase.COUNTDOWN, Match.Phase.PLAYING] and _pause.visible:
		_set_paused(false)  # the round ended under the open overlay


func _set_paused(on: bool) -> void:
	_pause.visible = on
	scene.input_blocked = on  # online the tower keeps running: the overlay must not steer it
	get_tree().paused = on and not Net.is_online()  # online: overlay only, the match keeps running
	if on:
		_pause.resume_button.grab_focus()


func _to_menu() -> void:
	get_tree().paused = false
	if Net.is_online():
		Net.leave()  # same as main.gd's leave path: no ghost player on the host, nothing queued
	Match.reset()


func _pretty(id: String) -> String:
	return id.replace("_", " ").capitalize() if not id.is_empty() else "—"


func _build_dev() -> void:
	_dev = PanelContainer.new()
	_dev.visible = false
	_dev.position = Vector2(16, 110)
	add_child(_dev)
	var box := VBoxContainer.new()
	_dev.add_child(box)
	box.add_child(UiKit.label("Spells (F1)"))
	var ids: Array[String] = []
	ids = HudFormat.listed_spells(Registry.spells.keys())
	for id in ids:
		var button := Button.new()
		button.text = _pretty(id)
		button.disabled = not Match.is_authority()
		button.pressed.connect(func() -> void:
			if scene.spells != null:
				scene.spells.debug_apply(id))
		box.add_child(button)
