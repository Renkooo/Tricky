extends GutTest
## Gamepad bindings: defaults per action, persistence, independence from key rebinding, event -> action.

var _saved_cfg: ConfigFile
var _saved_path: String


func before_each() -> void:
	_saved_cfg = Settings.config
	_saved_path = Settings.path
	Settings.config = ConfigFile.new()
	Settings.path = "user://test_pad_settings.cfg"
	Settings.apply_key_bindings()


func after_each() -> void:
	DirAccess.remove_absolute(Settings.path)
	Settings.config = _saved_cfg
	Settings.path = _saved_path
	Settings.apply_key_bindings()


func _pad_event_count(action: String) -> int:
	var n := 0
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			n += 1
	return n


func _button(index: int) -> InputEventJoypadButton:
	var b := InputEventJoypadButton.new()
	b.button_index = index as JoyButton
	b.pressed = true
	return b


func test_every_action_has_default_pad_binding() -> void:
	for action: String in Settings.DEFAULT_KEYS:
		assert_true(PadBinding.DEFAULTS.has(action), action)
		assert_gt(_pad_event_count(action), 0, action)


func test_pad_button_triggers_action() -> void:
	assert_true(InputMap.event_is_action(_button(JOY_BUTTON_A), "rotate_cw"))
	assert_true(InputMap.event_is_action(_button(JOY_BUTTON_LEFT_SHOULDER), "cast_light"))
	assert_true(InputMap.event_is_action(_button(JOY_BUTTON_START), "pause"))
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_LEFT_X
	stick.axis_value = -1.0
	assert_true(InputMap.event_is_action(stick, "move_left_half"))


func test_pad_persists_round_trip() -> void:
	Settings.set_pad("hard_drop", ["b5"])
	var cfg := ConfigFile.new()
	assert_eq(cfg.load(Settings.path), OK)
	assert_eq(cfg.get_value("input_pad", "hard_drop"), ["b5"])
	assert_true(InputMap.event_is_action(_button(5), "hard_drop"))
	assert_false(InputMap.event_is_action(_button(JOY_BUTTON_DPAD_UP), "hard_drop"))


func test_rebinding_keys_keeps_pad_and_vice_versa() -> void:
	var before := _pad_event_count("rotate_cw")
	Settings.set_keys("rotate_cw", [KEY_Q])
	assert_eq(_pad_event_count("rotate_cw"), before)
	Settings.set_pad("rotate_cw", ["b7"])
	assert_eq(Settings.keys_of("rotate_cw"), [KEY_Q])


func test_reset_all_pad_restores_defaults() -> void:
	Settings.set_pad("rotate_cw", ["b7"])
	Settings.reset_all_pad()
	assert_eq(Settings.pad_of("rotate_cw"), PadBinding.DEFAULTS["rotate_cw"])


func test_binding_string_round_trip() -> void:
	for code: String in ["b0", "b14", "a0-", "a5+"]:
		var ev := PadBinding.to_event(code)
		if ev is InputEventJoypadButton:
			(ev as InputEventJoypadButton).pressed = true
		assert_eq(PadBinding.from_event(ev), code)
	assert_null(PadBinding.to_event("zz"))
	assert_eq(PadBinding.label("b9"), "LB")


func test_controls_tab_captures_pad_slot() -> void:
	var t := ControlsTab.new()
	add_child_autofree(t)
	t.begin_capture("hard_drop", 0, true)
	t.capture_key(KEY_Q)  # ignored: waiting for a pad input
	assert_true(t.is_capturing())
	t.capture_pad("b4")
	assert_eq(Settings.pad_of("hard_drop")[0], "b4")
	assert_false(t.is_capturing())
