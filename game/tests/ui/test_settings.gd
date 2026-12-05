extends GutTest
## Settings logic: rebinding persistence, conflicts, reset, DAS/ARR hook, audio/video apply.

var _saved_cfg: ConfigFile
var _saved_path: String


func before_each() -> void:
	_saved_cfg = Settings.config
	_saved_path = Settings.path
	Settings.config = ConfigFile.new()
	Settings.path = "user://test_settings.cfg"


func after_each() -> void:
	DirAccess.remove_absolute(Settings.path)
	Settings.config = _saved_cfg
	Settings.path = _saved_path
	Settings.apply_key_bindings()
	Settings.apply_audio()
	Settings.apply_video()


func _has_key(action: String, keycode: int) -> bool:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == keycode:
			return true
	return false


func test_rebind_round_trip() -> void:
	Settings.set_keys("hard_drop", [KEY_X, KEY_C])
	assert_true(_has_key("hard_drop", KEY_X))
	assert_false(_has_key("hard_drop", KEY_W))
	Settings.config = ConfigFile.new()
	assert_eq(Settings.config.load(Settings.path), OK)
	Settings.apply_key_bindings()  # as on game start
	assert_true(_has_key("hard_drop", KEY_C))
	assert_eq(Settings.keys_of("hard_drop"), [KEY_X, KEY_C])


func test_fps_limit_persists_and_applies() -> void:
	var ticks: int = Engine.physics_ticks_per_second
	Settings.set_value("video", "max_fps", 144)
	assert_eq(Engine.max_fps, 144)
	assert_eq(Settings.config.get_value("video", "max_fps"), 144)
	Settings.set_value("video", "max_fps", 0)
	assert_eq(Engine.max_fps, 0)
	assert_eq(Engine.physics_ticks_per_second, ticks, "physics tick untouched")


func test_max_two_keys() -> void:
	Settings.set_keys("hard_drop", [KEY_X, KEY_C, KEY_V])
	assert_eq(Settings.keys_of("hard_drop").size(), 2)


func test_conflicts_and_reset() -> void:
	assert_true(Settings.conflicts().is_empty())
	Settings.set_keys("hard_drop", [KEY_S])  # soft_drop's key
	var c: Dictionary = Settings.conflicts()
	assert_eq(c.keys(), [KEY_S])
	assert_true("soft_drop" in c[KEY_S] and "hard_drop" in c[KEY_S])
	Settings.reset_action("hard_drop")
	assert_true(Settings.conflicts().is_empty())
	assert_true(_has_key("hard_drop", KEY_W))
	Settings.set_keys("rotate_ccw", [KEY_S])
	Settings.reset_all_keys()
	assert_true(Settings.conflicts().is_empty())
	assert_true(_has_key("rotate_ccw", KEY_N))


func test_controls_tab_capture() -> void:
	var t := ControlsTab.new()
	add_child_autofree(t)
	t.begin_capture("hard_drop", 1)
	t.capture_key(KEY_Q)
	assert_eq(Settings.keys_of("hard_drop"), [KEY_W, KEY_Q])
	t.begin_capture("hard_drop", 0)
	t.capture_key(KEY_ESCAPE)  # cancel
	assert_eq(Settings.keys_of("hard_drop"), [KEY_W, KEY_Q])
	t.begin_capture("hard_drop", 1)
	t.capture_key(KEY_BACKSPACE)  # clear slot
	assert_eq(Settings.keys_of("hard_drop"), [KEY_W])


func test_das_arr_override_reaches_input() -> void:
	assert_eq(Settings.das_delay(), Tuning.input_das_delay)
	Settings.set_value("input", "das", 0.3)
	Settings.set_value("input", "arr", 0.02)
	var pi := PlayerInput.new()
	add_child_autofree(pi)
	var ev := InputEventAction.new()
	ev.action = "move_left_half"
	ev.pressed = true
	pi._unhandled_input(ev)
	assert_eq(pi._das["move_left_half"].delay, 0.3)
	assert_eq(pi._das["move_left_half"].interval, 0.02)


func test_audio_applies_and_persists() -> void:
	var bus: int = AudioServer.get_bus_index("Music")
	assert_gt(bus, -1, "default_bus_layout.tres has a Music bus")
	assert_gt(AudioServer.get_bus_index("SFX"), -1)
	Settings.set_value("audio", "music", 0.5)
	assert_almost_eq(AudioServer.get_bus_volume_db(bus), linear_to_db(0.5), 0.01)
	Settings.set_value("audio", "mute", true)
	assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")))
	var c := ConfigFile.new()
	c.load(Settings.path)
	assert_eq(c.get_value("audio", "music"), 0.5)


func test_video_applies_and_persists() -> void:
	Settings.set_value("video", "ui_scale", 9.0)  # clamped on apply
	assert_eq(get_window().content_scale_factor, Settings.UI_SCALE_MAX)
	Settings.set_value("video", "screen_shake", false)
	var c := ConfigFile.new()
	c.load(Settings.path)
	assert_eq(c.get_value("video", "screen_shake"), false)


func test_screens_build() -> void:
	var s := SettingsScreen.new()
	add_child_autofree(s)
	assert_eq(s.tabs.get_tab_count(), 4)
	assert_not_null(s.find_child("ProfileCosmetics", true, false))
	var m: Control = (load("res://ui/main_menu/main_menu.tscn") as PackedScene).instantiate()
	add_child_autofree(m)
	assert_true(m.get_viewport().gui_get_focus_owner() == m.get_node("%SoloButton"))
	assert_false((m.get_node("%CampaignButton") as Button).disabled)
