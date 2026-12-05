class_name PlayerInput
extends Node
## Turns InputMap actions (registered by Settings) into the shared command stream.
## RemoteInput / BotInput emit the same `command` signal later.

enum Cmd { MOVE_L_HALF, MOVE_R_HALF, MOVE_L_FULL, MOVE_R_FULL, ROTATE_CW, ROTATE_CCW,
		SOFT_DROP_ON, SOFT_DROP_OFF, HARD_DROP, CAST_LIGHT, CAST_DARK, SELECT_TARGET }

signal command(cmd: int, arg: int)  ## arg is used by SELECT_TARGET (1..6)

const TARGET_COUNT := 10

## Actions that auto-repeat while held.
const _REPEATING: Dictionary[String, Cmd] = {
	"move_left_half": Cmd.MOVE_L_HALF, "move_right_half": Cmd.MOVE_R_HALF,
}
## Actions that fire once per press.
const _SINGLE: Dictionary[String, Cmd] = {
	"move_left_full": Cmd.MOVE_L_FULL, "move_right_full": Cmd.MOVE_R_FULL,  # nudge: no auto-repeat
	"rotate_cw": Cmd.ROTATE_CW, "rotate_ccw": Cmd.ROTATE_CCW, "hard_drop": Cmd.HARD_DROP,
	"cast_light": Cmd.CAST_LIGHT, "cast_dark": Cmd.CAST_DARK,
}

var enabled: bool = true
var _das: Dictionary[String, DasTimer] = {}


func _ready() -> void:
	for action: String in _REPEATING:
		_das[action] = DasTimer.new(Settings.das_delay(), Settings.arr_interval())


func _unhandled_input(event: InputEvent) -> void:
	if not enabled or event is InputEventMouse:
		return
	for action: String in _REPEATING:
		if event.is_action_pressed(action, false):
			_das[action].delay = Settings.das_delay()  # per-player setting, may change mid-match
			_das[action].interval = Settings.arr_interval()
			_das[action].press()
			command.emit(_REPEATING[action], 0)
		elif event.is_action_released(action):
			_das[action].release()
	for action: String in _SINGLE:
		if event.is_action_pressed(action, false):
			command.emit(_SINGLE[action], 0)
	if event.is_action_pressed("soft_drop", false):
		command.emit(Cmd.SOFT_DROP_ON, 0)
	elif event.is_action_released("soft_drop"):
		command.emit(Cmd.SOFT_DROP_OFF, 0)
	for i in range(1, TARGET_COUNT + 1):
		if event.is_action_pressed("target_%d" % i, false):
			command.emit(Cmd.SELECT_TARGET, i)


func _process(delta: float) -> void:
	if not enabled:
		return
	for action: String in _das:
		for i in _das[action].step(delta):
			command.emit(_REPEATING[action], 0)
