class_name ErrorRing
extends Logger
## Custom Godot logger (OS.add_logger): keeps the last errors / warnings / printerr lines so the
## crash-log marker can carry them. Called from any thread -> mutex; never prints (recursion).

const MAX_ENTRIES := 40

var _lines: PackedStringArray = []
var _mutex := Mutex.new()
var _dirty: bool = false


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	var kind: String = ["ERROR", "WARNING", "SCRIPT ERROR", "SHADER ERROR"][clampi(error_type, 0, 3)]
	var msg: String = rationale if rationale != "" else code
	var text: String = "%s %s: %s (%s:%d %s)" % [_clock(), kind, msg, file, line, function]
	for bt: ScriptBacktrace in script_backtraces:
		if bt != null and not bt.is_empty():
			text += "\n" + bt.format(2)
	add(text)


func _log_message(message: String, error: bool) -> void:
	if error:
		add("%s STDERR: %s" % [_clock(), message.strip_edges()])


## Appends one line (thread-safe), dropping the oldest past MAX_ENTRIES.
func add(text: String) -> void:
	_mutex.lock()
	_lines.append(text)
	if _lines.size() > MAX_ENTRIES:
		_lines = _lines.slice(_lines.size() - MAX_ENTRIES)
	_dirty = true
	_mutex.unlock()


func lines() -> PackedStringArray:
	_mutex.lock()
	var out: PackedStringArray = _lines.duplicate()
	_mutex.unlock()
	return out


## True once after new lines arrived (the owner then rewrites the marker).
func take_dirty() -> bool:
	_mutex.lock()
	var d: bool = _dirty
	_dirty = false
	_mutex.unlock()
	return d


static func _clock() -> String:
	return Time.get_time_string_from_system()
