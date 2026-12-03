class_name Hud
extends Control
## In-match HUD (mounted by MatchScene into %HudLayer): countdown, per-mode info rows from
## `get_hud_state`, next-piece preview, wind / tilt warnings, pause overlay (Esc). Reads only;
## the one action it takes is leaving the match for "Main menu" (online: leaves the session too).

var scene: MatchScene  ## set by MatchScene before add_child

var _info: Label
var _count: Label
var _alert: Label
var _preview: PiecePreview
var _spells: Label
var _modehud: ModeHud
var _pause: Control
var _dev: PanelContainer
var _resume: Button
var _wind: Dictionary = {}  ## {dir, left, active} while a gust is announced / blowing
var _tilt: Dictionary = {}  ## {deg, left, active}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_info = _make_label(24, Control.PRESET_TOP_LEFT, Vector2(16, 16))
	_count = _make_label(160, Control.PRESET_CENTER, Vector2.ZERO)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alert = _make_label(40, Control.PRESET_CENTER_TOP, Vector2(-200, 24))
	_alert.add_theme_color_override("font_color", Color(1.0, 0.8, 0.2))
	_preview = PiecePreview.new()
	_preview.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_preview.position = Vector2(-120, 16)
	add_child(_preview)
	_spells = _make_label(18, Control.PRESET_TOP_RIGHT, Vector2(-250, 145))
	_modehud = ModeHud.new()
	add_child(_modehud)
	_build_pause()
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
	_modehud.update(state, delta)
	_info.text = tr("HUD_ROUND_INFO") % [Match.round_index, Match.rounds,
			"\n".join(HudFormat.rows(state) + HudFormat.royale_rows(state))]
	_preview.set_kinds(tower.next_pieces(maxi(1, tower.rules.preview_count)))
	if scene.spells != null:
		var bag: Dictionary = scene.spells.inventory_for(Match.local_player_id)
		var target: int = scene.spells.selected_target
		_spells.text = tr("HUD_SPELLS") % [
			_pretty(bag.light), _pretty(bag.dark), str(target + 1) if target >= 0 else tr("NONE")]
	else:
		_spells.text = ""
	_tick_alert(_wind, delta)
	_tick_alert(_tilt, delta)
	var parts: PackedStringArray = []
	if not _wind.is_empty():
		parts.append(tr("HUD_WIND") % ["→" if _wind["dir"] > 0 else "←", _wind["left"]])
	if not _tilt.is_empty():
		parts.append(tr("HUD_TILT") % ["→" if _tilt["deg"] > 0.0 else "←", absf(_tilt["deg"]), _tilt["left"]])
	_alert.text = "   ".join(parts)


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


func _on_phase(phase: int) -> void:
	if phase not in [Match.Phase.COUNTDOWN, Match.Phase.PLAYING] and _pause.visible:
		_set_paused(false)  # the round ended under the open overlay


func _set_paused(on: bool) -> void:
	_pause.visible = on
	scene.input_blocked = on  # online the tower keeps running: the overlay must not steer it
	get_tree().paused = on and not Net.is_online()  # online: overlay only, the match keeps running
	if on:
		_resume.grab_focus()


func _to_menu() -> void:
	get_tree().paused = false
	if Net.is_online():
		Net.leave()  # same as main.gd's leave path: no ghost player on the host, nothing queued
	Match.reset()


func _build_pause() -> void:
	_pause = Control.new()
	_pause.visible = false
	_pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_pause)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause.add_child(center)
	var box := VBoxContainer.new()
	box.name = "Box"
	center.add_child(box)
	var title := Label.new()
	title.text = tr("PAUSED")
	title.add_theme_font_size_override("font_size", 48)
	box.add_child(title)
	var resume := Button.new()
	resume.name = "Resume"
	_resume = resume
	resume.text = tr("RESUME")
	resume.pressed.connect(_set_paused.bind(false))
	box.add_child(resume)
	var settings := Button.new()
	settings.text = tr("MENU_SETTINGS")
	settings.pressed.connect(_open_settings)
	box.add_child(settings)
	var menu := Button.new()
	menu.text = tr("MAIN_MENU")
	menu.pressed.connect(_to_menu)
	box.add_child(menu)


func _open_settings() -> void:
	var s := SettingsScreen.new()
	s.back_requested.connect(func() -> void:
		s.queue_free()
		_resume.grab_focus())
	_pause.add_child(s)


func _make_label(size: int, preset: Control.LayoutPreset, pos: Vector2) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.set_anchors_preset(preset)
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _pretty(id: String) -> String:
	return id.replace("_", " ").capitalize() if not id.is_empty() else tr("EMPTY")


func _build_dev() -> void:
	_dev = PanelContainer.new()
	_dev.visible = false
	_dev.position = Vector2(16, 110)
	_dev.custom_minimum_size = Vector2(220, 0)
	add_child(_dev)
	var box := VBoxContainer.new()
	_dev.add_child(box)
	var title := Label.new()
	title.text = "Spells (F1)"
	box.add_child(title)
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
