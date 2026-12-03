class_name ControlSwap
extends RefCounted
## Pure state of the chaos "control swap": player a's commands drive b's tower and vice versa.

var _map: Dictionary[int, int] = {}


func set_pair(a: int, b: int) -> void:
	_map.clear()
	if a >= 0 and b >= 0 and a != b:
		_map[a] = b
		_map[b] = a


func clear() -> void:
	_map.clear()


func active() -> bool:
	return not _map.is_empty()


## Tower that player `pid`'s commands drive (`pid` itself when not swapped).
func target(pid: int) -> int:
	return _map.get(pid, pid)


## Only movement / rotation / drop commands are swapped, never spell casting or targeting.
static func swappable(cmd: int) -> bool:
	return cmd <= PlayerInput.Cmd.HARD_DROP
