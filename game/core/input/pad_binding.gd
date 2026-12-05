class_name PadBinding
extends RefCounted
## Gamepad bindings as compact strings: "b0" = joypad button 0, "a0-" / "a1+" = axis direction.
## Layout follows Godot's Xbox-style indices (Steam Input maps other pads to it).

const AXIS_DEADZONE := 0.5
const MAX_PER_ACTION := 2

## Default pad layout. Action -> binding strings.
const DEFAULTS: Dictionary[String, Array] = {
	"move_left_half": ["b13", "a0-"],   # D-pad left, left stick left
	"move_right_half": ["b14", "a0+"],  # D-pad right, left stick right
	"move_left_full": ["a4+"],          # LT
	"move_right_full": ["a5+"],         # RT
	"soft_drop": ["b12", "a1+"],        # D-pad down, left stick down
	"hard_drop": ["b11", "b3"],         # D-pad up, Y
	"rotate_cw": ["b0"],                # A
	"rotate_ccw": ["b1", "b2"],         # B, X
	"cast_light": ["b9"],               # LB
	"cast_dark": ["b10"],               # RB
	"pause": ["b6"],                    # Start
}

const _BUTTON_NAMES: Dictionary[int, String] = {
	0: "A", 1: "B", 2: "X", 3: "Y", 4: "Back", 6: "Start", 7: "LS", 8: "RS",
	9: "LB", 10: "RB", 11: "D-Up", 12: "D-Down", 13: "D-Left", 14: "D-Right",
}
const _AXIS_NAMES: Dictionary[String, String] = {
	"a0-": "Stick Left", "a0+": "Stick Right", "a1-": "Stick Up", "a1+": "Stick Down",
	"a2-": "R-Stick Left", "a2+": "R-Stick Right", "a3-": "R-Stick Up", "a3+": "R-Stick Down",
	"a4+": "LT", "a5+": "RT",
}

## True once the last input came from a gamepad (HUD key hints show pad buttons).
static var gamepad_last: bool = false


## Event for a binding string; null when malformed.
static func to_event(code: String) -> InputEvent:
	if code.length() < 2:
		return null
	if code[0] == "b" and code.substr(1).is_valid_int():
		var b := InputEventJoypadButton.new()
		b.button_index = code.substr(1).to_int() as JoyButton
		return b
	if code[0] == "a" and code.length() >= 3 and (code.ends_with("+") or code.ends_with("-")):
		var num := code.substr(1, code.length() - 2)
		if num.is_valid_int():
			var m := InputEventJoypadMotion.new()
			m.axis = num.to_int() as JoyAxis
			m.axis_value = 1.0 if code.ends_with("+") else -1.0
			return m
	return null


## Binding string for a pressed joypad event; "" when it is not a (strong enough) press.
static func from_event(ev: InputEvent) -> String:
	if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).pressed:
		return "b%d" % (ev as InputEventJoypadButton).button_index
	if ev is InputEventJoypadMotion and absf((ev as InputEventJoypadMotion).axis_value) >= 0.7:
		var m := ev as InputEventJoypadMotion
		return "a%d%s" % [m.axis, "+" if m.axis_value > 0.0 else "-"]
	return ""


## Short readable name ("A", "LB", "Stick Left"); "-" when empty.
static func label(code: String) -> String:
	if code.is_empty():
		return "-"
	if code[0] == "b":
		return _BUTTON_NAMES.get(code.substr(1).to_int(), "Btn " + code.substr(1))
	return _AXIS_NAMES.get(code, "Axis " + code.substr(1))


## Remembers which device family produced the last input (keys/mouse vs gamepad).
static func track(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton or (ev is InputEventJoypadMotion and absf((ev as InputEventJoypadMotion).axis_value) > 0.5):
		gamepad_last = true
	elif ev is InputEventKey or ev is InputEventMouseButton:
		gamepad_last = false
