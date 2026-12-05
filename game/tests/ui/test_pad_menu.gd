extends GutTest
## Issue #24: menus work with a gamepad: A accepts, B goes back, every screen owns focus on open.


func _pad(index: int) -> InputEventJoypadButton:
	var b := InputEventJoypadButton.new()
	b.button_index = index as JoyButton
	b.pressed = true
	return b


func _shown(n: Node) -> Node:
	add_child_autofree(n)
	await wait_process_frames(2)
	return n


func _owns_focus(n: Node) -> bool:
	var f: Control = (n as Control).get_viewport().gui_get_focus_owner()
	return f != null and n.is_ancestor_of(f)


func test_ui_actions_have_pad_events_and_keep_keys() -> void:
	var want: Dictionary[String, int] = {"ui_accept": JOY_BUTTON_A, "ui_cancel": JOY_BUTTON_B,
		"ui_up": JOY_BUTTON_DPAD_UP, "ui_down": JOY_BUTTON_DPAD_DOWN,
		"ui_left": JOY_BUTTON_DPAD_LEFT, "ui_right": JOY_BUTTON_DPAD_RIGHT}
	for action: String in want:
		assert_true(InputMap.event_is_action(_pad(want[action]), action), action)
		var keys := 0
		for ev: InputEvent in InputMap.action_get_events(action):
			if ev is InputEventKey:
				keys += 1
		assert_gt(keys, 0, action + " keeps keyboard")
	PadMenu.ensure_ui_events()  # idempotent
	var buttons := 0
	for ev: InputEvent in InputMap.action_get_events("ui_accept"):
		if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_A:
			buttons += 1
	assert_eq(buttons, 1)


func test_a_accepts_and_b_is_back() -> void:
	assert_true(_pad(JOY_BUTTON_A).is_action_pressed("ui_accept"))
	assert_true(PadMenu.is_back(_pad(JOY_BUTTON_B)))
	assert_false(PadMenu.is_back(_pad(JOY_BUTTON_A)))


func test_main_menu_focus() -> void:
	var m: Node = await _shown((load("res://ui/main_menu/main_menu.tscn") as PackedScene).instantiate())
	assert_true(_owns_focus(m))


func test_solo_setup_focus_and_back() -> void:
	var s: SoloSetup = await _shown((load("res://ui/solo_setup/solo_setup.tscn") as PackedScene).instantiate())
	assert_true(_owns_focus(s))
	watch_signals(s)
	s._unhandled_input(_pad(JOY_BUTTON_B))
	assert_signal_emitted(s, "back_requested")


func test_campaign_focus_and_back() -> void:
	var s: CampaignSelect = await _shown(CampaignSelect.new())
	assert_true(_owns_focus(s))
	watch_signals(s)
	s._unhandled_input(_pad(JOY_BUTTON_B))
	assert_signal_emitted(s, "back_requested")


func test_online_focus_and_back() -> void:
	var o: OnlineMenu = await _shown(OnlineMenu.new())
	assert_true(_owns_focus(o))
	watch_signals(o)
	o._unhandled_input(_pad(JOY_BUTTON_B))
	assert_signal_emitted(o, "back_requested")


func test_settings_focus_and_back() -> void:
	var s: SettingsScreen = await _shown(SettingsScreen.new())
	assert_true(_owns_focus(s))
	watch_signals(s)
	s._unhandled_input(_pad(JOY_BUTTON_B))
	assert_signal_emitted(s, "back_requested")


func test_pause_overlay_b_resumes_only_when_visible() -> void:
	var p: PauseOverlay = await _shown(PauseOverlay.new())
	watch_signals(p)
	p._unhandled_input(_pad(JOY_BUTTON_B))
	assert_signal_not_emitted(p, "resume_requested")
	p.visible = true
	p._unhandled_input(_pad(JOY_BUTTON_B))
	assert_signal_emitted(p, "resume_requested")
