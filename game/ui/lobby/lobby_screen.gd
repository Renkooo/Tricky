class_name LobbyScreen
extends Control
## Online lobby on one fixed screen (no scrolling, compact theme): players list (one row per player or
## bot, host adds / removes bots) on the left, match settings on the right, action bar at the bottom
## (Leave | Invite / Copy ID on Steam | Ready | Start for the host).
## Reads Net.lobby and sends changes through it; emits `leave_requested`.

signal leave_requested

const FONT_SIZE := 24
const BUTTON_H := 52.0
const SKILLS: Array[String] = ["easy", "medium", "hard"]

var _rows: Array[LobbySlotRow] = []  ## one per lobby slot, no empty placeholders
var _rows_box: VBoxContainer
var _players_title: Label
var _options: MatchOptions
var _ready_btn: Button
var _start: Button
var _invite: Button
var _hint: Label
var _add_bot: Button
var _bot_skill: OptionButton


func _ready() -> void:
	UiKit.fill(self)
	theme = LobbyTheme.compact(FONT_SIZE)
	var frame := ScreenFrame.new(tr("LOBBY_TITLE"), 1840.0, false, false, false)
	add_child(frame)
	_build_columns(frame.body)
	_build_action_bar(frame.footer)
	Net.lobby.lobby_changed.connect(_refresh)
	var host: bool = Net.is_host()
	_options.set_readonly(not host)
	_add_bot.visible = host
	_bot_skill.visible = host
	_start.visible = host
	if host and not Net.is_steam():
		var ips: Array[String] = LobbyFormat.sorted_ips(IP.get_local_addresses())
		_hint.text = tr("LOBBY_JOIN_HINT") % ", ".join(ips)
	elif Net.is_steam() and Net.get_steam_lobby_id() > 0:
		_hint.text = tr("LOBBY_STEAM_ID") % Net.get_steam_lobby_id()
	_refresh()
	(_options.first_focus() if host else _ready_btn).grab_focus()


func _build_columns(body: VBoxContainer) -> void:
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 24)
	body.add_child(cols)
	# Left group: players
	var left := _group(cols, 0.8)
	_players_title = UiKit.label("", &"")
	_players_title.add_theme_font_size_override("font_size", 30)
	left.add_child(_players_title)
	left.add_child(HSeparator.new())
	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 4)
	left.add_child(_rows_box)
	var bots := HBoxContainer.new()
	left.add_child(bots)
	_add_bot = _button(bots, tr("LOBBY_ADD_BOT"), func() -> void: _set_bot_count(_bot_count() + 1))
	_bot_skill = OptionButton.new()
	for label: String in [tr("DIFF_EASY"), tr("DIFF_MEDIUM"), tr("DIFF_HARD")]:
		_bot_skill.add_item(label)
	_bot_skill.select(1)
	_bot_skill.item_selected.connect(func(_i: int) -> void: _set_bot_count(_bot_count()))
	bots.add_child(_bot_skill)
	# Right group: match settings
	var right := _group(cols, 1.0)
	var title := UiKit.label(tr("LOBBY_SETTINGS"))
	title.add_theme_font_size_override("font_size", 30)
	right.add_child(title)
	right.add_child(HSeparator.new())
	_options = MatchOptions.new()
	_options.changed.connect(func() -> void: Net.lobby.set_settings(_options.settings()))
	right.add_child(_options)


func _build_action_bar(bar: HBoxContainer) -> void:
	_button(bar, tr("LEAVE"), leave_requested.emit)
	_hint = UiKit.label("")  # status / join hint, fills the space between Leave and the actions
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 20)
	bar.add_child(_hint)
	if Net.is_steam():
		_invite = _button(bar, tr("LOBBY_INVITE_STEAM"), _invite_steam_friends)
		_button(bar, tr("LOBBY_COPY_STEAM_ID"), _copy_steam_lobby_id)
	_ready_btn = _button(bar, tr("LOBBY_READY"), Callable())
	_ready_btn.toggle_mode = true
	_ready_btn.toggled.connect(func(on: bool) -> void:
		_show_ready(on)
		Net.lobby.set_ready(on))
	_start = _button(bar, tr("START"), Net.lobby.start, true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		leave_requested.emit()
		get_viewport().set_input_as_handled()


func _group(parent: Control, ratio: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = ratio
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	return box


func _button(parent: Control, text: String, cb: Callable, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0.0, BUTTON_H)
	if primary:
		b.theme_type_variation = &"PrimaryButton"
		b.add_theme_font_size_override("font_size", 30)
	if cb.is_valid():
		b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _invite_steam_friends() -> void:
	if not Net.can_invite_steam_friends():
		_hint.text = tr("LOBBY_INVITE_STEAM_OVERLAY")
		return
	var err := Net.invite_steam_friends()
	_hint.text = "" if err == OK else tr("LOBBY_INVITE_STEAM_FAILED") % error_string(err)


func _copy_steam_lobby_id() -> void:
	var lobby_id := Net.get_steam_lobby_id()
	if lobby_id > 0:
		DisplayServer.clipboard_set(str(lobby_id))
		_hint.text = tr("LOBBY_COPIED_STEAM_ID") % lobby_id


func _refresh() -> void:
	var st: LobbyState = Net.lobby.state
	_sync_rows(st.slots.size())
	var host: bool = Net.is_host()
	for i in _rows.size():
		_rows[i].show_slot(i, st.slots[i], Net.my_id(), host)
	_players_title.text = tr("LOBBY_PLAYERS") % [st.slots.size(), LobbyState.MAX_SLOTS]
	_options.show_settings(st.settings)
	var skill: String = "medium"
	for slot in st.slots:
		if slot.is_bot:
			skill = str(slot.get("bot_skill", "medium"))
	_bot_skill.select(maxi(SKILLS.find(skill), 0))
	_add_bot.disabled = st.is_full()
	_start.disabled = not Net.lobby.can_start()
	if _invite != null:
		_invite.disabled = not Net.can_invite_steam_friends()
	var me: int = Net.lobby.my_slot()
	if me >= 0:
		_ready_btn.set_pressed_no_signal(st.slots[me].ready)
	_show_ready(_ready_btn.button_pressed)


## Exactly `n` rows: add or free at the end.
func _sync_rows(n: int) -> void:
	while _rows.size() < n:
		var r := LobbySlotRow.new()
		r.remove_requested.connect(func() -> void: _set_bot_count(_bot_count() - 1))
		_rows_box.add_child(r)
		_rows.append(r)
	while _rows.size() > n:
		var r: LobbySlotRow = _rows.pop_back()
		_rows_box.remove_child(r)
		r.queue_free()


func _show_ready(on: bool) -> void:
	_ready_btn.text = tr("LOBBY_UNREADY") if on else tr("LOBBY_READY")


func _bot_count() -> int:
	var n: int = 0
	for slot in Net.lobby.state.slots:
		if slot.is_bot:
			n += 1
	return n


## Replaces the lobby's bots by `count` bots of the selected skill (Lobby clamps to free slots).
func _set_bot_count(count: int) -> void:
	Net.lobby.set_bots(maxi(count, 0), SKILLS[_bot_skill.selected])
