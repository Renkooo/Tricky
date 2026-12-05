extends Node
## User settings + key bindings, stored in user://settings.cfg.

var path := "user://settings.cfg"  ## var so tests can redirect it

const FPS_CAPS: Array[int] = [30, 60, 120, 144, 240, 0]  ## video/max_fps choices; 0 = unlimited

## Default key per input action (docs/02_GAME_DESIGN.md §3). Action -> keycodes.
const DEFAULT_KEYS: Dictionary[String, Array] = {
	"move_left_half": [KEY_A],
	"move_right_half": [KEY_D],
	"move_left_full": [KEY_U],
	"move_right_full": [KEY_I],
	"soft_drop": [KEY_S],
	"hard_drop": [KEY_W],
	"rotate_cw": [KEY_SPACE, KEY_M],
	"rotate_ccw": [KEY_N],
	"cast_light": [KEY_J],
	"cast_dark": [KEY_K],
	"pause": [KEY_ESCAPE],
}

const MAX_KEYS_PER_ACTION := 2
const DEFAULT_CHARACTER := "c1"
const DEFAULT_SKIN := "s1"
const DEFAULT_COLOR := "e8665d"  ## first entry of the colour catalog (Cosmetics)
const UI_SCALE_MIN := 0.75
const UI_SCALE_MAX := 1.5

var config := ConfigFile.new()


func _ready() -> void:
	config.load(path)  # missing file is fine: defaults apply
	apply_key_bindings()
	apply_audio()
	apply_video()


## Value from the config with a default.
func get_value(section: String, key: String, default: Variant) -> Variant:
	return config.get_value(section, key, default)


## Sets a value, applies audio/video immediately and saves.
func set_value(section: String, key: String, value: Variant) -> void:
	config.set_value(section, key, value)
	if section == "audio":
		apply_audio()
	elif section == "video":
		apply_video()
	save()


## DAS (first repeat delay) / ARR (repeat interval) in seconds; per-player override of Tuning.
func das_delay() -> float:
	return float(config.get_value("input", "das", Tuning.input_das_delay))


func arr_interval() -> float:
	return float(config.get_value("input", "arr", Tuning.input_das_interval))


## Keycodes bound to an action (saved or default).
func keys_of(action: String) -> Array:
	return config.get_value("input", action, DEFAULT_KEYS.get(action, []))


## Pad binding strings of an action (see PadBinding), saved or default.
func pad_of(action: String) -> Array:
	return config.get_value("input_pad", action, PadBinding.DEFAULTS.get(action, []))


## Binds pad `codes` (max PadBinding.MAX_PER_ACTION) to an action; keys stay untouched.
func set_pad(action: String, codes: Array) -> void:
	config.set_value("input_pad", action, codes.slice(0, PadBinding.MAX_PER_ACTION))
	apply_key_bindings()
	save()


func reset_all_pad() -> void:
	if config.has_section("input_pad"):
		config.erase_section("input_pad")
	apply_key_bindings()
	save()


func _input(event: InputEvent) -> void:
	PadBinding.track(event)


## Binds `keys` (max MAX_KEYS_PER_ACTION) to an action, applies and saves.
func set_keys(action: String, keys: Array) -> void:
	config.set_value("input", action, keys.slice(0, MAX_KEYS_PER_ACTION))
	apply_key_bindings()
	save()


func reset_action(action: String) -> void:
	if config.has_section_key("input", action):
		config.erase_section_key("input", action)
	if config.has_section_key("input_pad", action):
		config.erase_section_key("input_pad", action)
	apply_key_bindings()
	save()


func reset_all_keys() -> void:
	for action: String in DEFAULT_KEYS:
		if config.has_section_key("input", action):
			config.erase_section_key("input", action)
	apply_key_bindings()
	save()


## keycode -> actions using it, only for keys shared by 2+ actions.
func conflicts() -> Dictionary:
	var users: Dictionary = {}
	for action: String in DEFAULT_KEYS:
		for k: int in keys_of(action):
			(users.get_or_add(k, []) as Array).append(action)
	for k: int in users.keys():
		if (users[k] as Array).size() < 2:
			users.erase(k)
	return users


## Master / Music / SFX volume (linear 0..1) and mute -> audio buses (missing buses are skipped).
func apply_audio() -> void:
	var mute: bool = config.get_value("audio", "mute", false)
	for pair: Array in [["Master", "master"], ["Music", "music"], ["SFX", "sfx"]]:
		var bus: int = AudioServer.get_bus_index(pair[0])
		if bus < 0:
			continue
		AudioServer.set_bus_volume_db(bus, linear_to_db(float(config.get_value("audio", pair[1], 1.0))))
		AudioServer.set_bus_mute(bus, mute if pair[0] == "Master" else false)


## Fullscreen, vsync, FPS limit (0 = unlimited; the physics tick is separate) and UI scale.
func apply_video() -> void:
	Engine.max_fps = maxi(int(config.get_value("video", "max_fps", 0)), 0)
	var fs: bool = config.get_value("video", "fullscreen", false)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fs else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if config.get_value("video", "vsync", true) \
			else DisplayServer.VSYNC_DISABLED)
	get_window().content_scale_factor = clampf(float(config.get_value("video", "ui_scale", 1.0)), UI_SCALE_MIN, UI_SCALE_MAX)


## Registers all input actions: defaults, overridden by [input] keys saved in settings.cfg.
func apply_key_bindings() -> void:
	for action: String in DEFAULT_KEYS:
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
		else:
			InputMap.add_action(action)
		var keys: Array = config.get_value("input", action, DEFAULT_KEYS[action])
		for keycode: int in keys:
			var ev := InputEventKey.new()
			ev.physical_keycode = keycode as Key
			InputMap.action_add_event(action, ev)
		for code: String in config.get_value("input_pad", action, PadBinding.DEFAULTS.get(action, [])):
			var pev := PadBinding.to_event(code)
			if pev != null:
				InputMap.action_add_event(action, pev)
		InputMap.action_set_deadzone(action, PadBinding.AXIS_DEADZONE)
	PadMenu.ensure_ui_events()  # menus: A accept, B back, D-pad / stick navigate


## Saves the current settings to disk.
func save() -> void:
	var err: Error = config.save(path)
	if err != OK:
		push_error("Settings: cannot save %s (error %d)" % [path, err])
