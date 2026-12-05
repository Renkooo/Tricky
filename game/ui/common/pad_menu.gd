class_name PadMenu
extends RefCounted
## Gamepad navigation for menus. Makes sure the ui_* actions carry pad events (A accept, B cancel,
## D-pad / left stick move) on top of the keyboard defaults, and gives screens one "back" test.
## Steam Input presents the pad as XInput, so the standard Xbox indices apply there too.

const _BUTTONS: Dictionary[String, int] = {
	"ui_accept": JOY_BUTTON_A,
	"ui_cancel": JOY_BUTTON_B,
	"ui_up": JOY_BUTTON_DPAD_UP,
	"ui_down": JOY_BUTTON_DPAD_DOWN,
	"ui_left": JOY_BUTTON_DPAD_LEFT,
	"ui_right": JOY_BUTTON_DPAD_RIGHT,
}
const _STICK: Dictionary[String, Array] = {
	"ui_up": [JOY_AXIS_LEFT_Y, -1.0],
	"ui_down": [JOY_AXIS_LEFT_Y, 1.0],
	"ui_left": [JOY_AXIS_LEFT_X, -1.0],
	"ui_right": [JOY_AXIS_LEFT_X, 1.0],
}


## Adds the missing pad events to the ui_* actions; keyboard events stay untouched. Idempotent.
static func ensure_ui_events() -> void:
	for action: String in _BUTTONS:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		if not _has_button(action, _BUTTONS[action]):
			var b := InputEventJoypadButton.new()
			b.button_index = _BUTTONS[action] as JoyButton
			InputMap.action_add_event(action, b)
		if _STICK.has(action) and not _has_axis(action, _STICK[action][0], _STICK[action][1]):
			var m := InputEventJoypadMotion.new()
			m.axis = _STICK[action][0] as JoyAxis
			m.axis_value = _STICK[action][1]
			InputMap.action_add_event(action, m)
		InputMap.action_set_deadzone(action, PadBinding.AXIS_DEADZONE)


static func _has_button(action: String, index: int) -> bool:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == index:
			return true
	return false


static func _has_axis(action: String, axis: int, sign_v: float) -> bool:
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadMotion and (ev as InputEventJoypadMotion).axis == axis \
				and signf((ev as InputEventJoypadMotion).axis_value) == sign_v:
			return true
	return false


## True for Esc / B: the "go back" press every sub-screen reacts to.
static func is_back(event: InputEvent) -> bool:
	return event.is_action_pressed("ui_cancel")
