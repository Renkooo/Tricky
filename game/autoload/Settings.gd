extends Node
## User settings + key bindings, stored in user://settings.cfg.

const PATH := "user://settings.cfg"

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
	"target_1": [KEY_1],
	"target_2": [KEY_2],
	"target_3": [KEY_3],
	"target_4": [KEY_4],
	"target_5": [KEY_5],
	"target_6": [KEY_6],
	"pause": [KEY_ESCAPE],
}

var config := ConfigFile.new()


func _ready() -> void:
	config.load(PATH)  # missing file is fine: defaults apply
	apply_key_bindings()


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


## Saves the current settings to disk.
func save() -> void:
	var err: Error = config.save(PATH)
	if err != OK:
		push_error("Settings: cannot save %s (error %d)" % [PATH, err])
